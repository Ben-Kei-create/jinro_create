import SwiftUI
import Combine
import JavaScriptCore
import Security
import AVFoundation

@MainActor final class GameStore: ObservableObject {
    @Published var snapshot: Snapshot?
    @Published var error: String?
    @Published var busy=false
    @Published var online=false
    @Published var status=""
    @Published var attackNotice=false
    @Published var now=Date()
    @Published var timeNotice:TimeNotice?
    private var clockCues=ClockCueTracker()
    @Published var localActor=""
    @AppStorage("apiBase") var apiBase=""
    @AppStorage("attackSound") var attackSound=false
    private var connection: Connection?
    private let js=JSContext()!
    private var timer: Timer?
    private var polling=false
    private var active=true
    private var sound: AVAudioPlayer?
    private var lastVictim: String?
    var clockOffset: Double = 0
    private let service:String
    private let checkpointOverrideURL:URL?
    private let saveSessions:Bool
    private var key: String { "current" }

    init(engineURL:URL?=nil,checkpointURL:URL?=nil,sessionService:String="com.fumiakimogi.JinroNoYakai.session",loadSaved:Bool=true,saveSessions:Bool=true) {
        self.service=sessionService;self.checkpointOverrideURL=checkpointURL;self.saveSessions=saveSessions
        if let url=engineURL ?? Bundle.main.url(forResource:"engine",withExtension:"js"),let text=try? String(contentsOf:url,encoding:.utf8) { js.evaluateScript(text) }
        if loadSaved{restore()}
        let t=Timer(timeInterval:1,repeats:true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        RunLoop.main.add(t,forMode:.common)
        timer=t
    }
    func json(_ value: Any) -> String { guard let d=try? JSONSerialization.data(withJSONObject:value,options:[.fragmentsAllowed]), let s=String(data:d,encoding:.utf8) else{return "null"};return s }
    func dict<T: Encodable>(_ value: T) -> [String:Any] { guard let d=try? JSONEncoder().encode(value),let x=try? JSONSerialization.jsonObject(with:d) as? [String:Any] else{return [:]};return x }
    func evaluate(_ code: String) throws -> JSValue {
        js.exception=nil
        let value=js.evaluateScript(code)
        if let e=js.exception { throw NSError(domain:"Rules",code:1,userInfo:[NSLocalizedDescriptionKey:e.toString() ?? "処理に失敗しました。"]) }
        guard let value else { throw NSError(domain:"Rules",code:2,userInfo:[NSLocalizedDescriptionKey:"ルールを読み込めません。"])}
        return value
    }
    func validation(_ c: GameConfig) -> (errors:[String],warnings:[String]) {
        let result=try? evaluate("JinroEngine.check(\(json(dict(c))))").toDictionary()
        return (result?["errors"] as? [String] ?? ["設定を確認できません。"],result?["warnings"] as? [String] ?? [])
    }
    func createLocal(config: GameConfig,names: [String]) {
        do {
            online=false;connection=nil
            let q:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:key];if saveSessions{SecItemDelete(q as CFDictionary)}
            let clean=names.map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}
            guard clean.count==config.count,clean.allSatisfy({!$0.isEmpty&&$0.count<=20}),Set(clean).count==clean.count,(!config.gm || !clean.contains("GM")) else { throw appError("名前は重複しない1〜20文字で入力してください。") }
            let host=config.gm ? "gm" : "p0"
            let hostName=config.gm ? "GM" : clean[0]
            _ = try evaluate("var room=JinroEngine.create(\(json("LOCAL-"+UUID().uuidString.prefix(8))),\(json(host)),\(json(hostName)),\(json(dict(config))),Date.now());")
            for (i,n) in clean.enumerated() where config.gm || i>0 { _ = try evaluate("JinroEngine.join(room,'p\(i)',\(json(n)),Date.now())") }
            localActor=host
            try refreshLocal();persist()
        }catch{self.error=error.localizedDescription}
    }
    func createRemote(config: GameConfig,name: String) { run { let result=try await self.request(path:"/rooms",method:"POST",body:["config":self.dict(config),"name":name],authenticated:false);try self.acceptConnection(result) } }
    func joinRemote(code: String,name: String) { run {let result=try await self.request(path:"/rooms/\(code.trimmingCharacters(in:.whitespacesAndNewlines).uppercased())/join",method:"POST",body:["name":name],authenticated:false);try self.acceptConnection(result)} }
    private func acceptConnection(_ e: APIEnvelope) throws {
        guard let code=e.code,let token=e.token,let s=e.snapshot else{throw appError("参加情報を受け取れませんでした。")}
        if saveSessions{try? FileManager.default.removeItem(at:checkpointURL)}
        connection=Connection(base:apiBase,code:code,token:token);online=true;update(s);persist();status="接続中"
    }
    func send(_ type: String,target: String?=nil,text: String?=nil,channel: String?=nil,as actor: String?=nil) {
        var cmd:[String:Any]=["type":type];if ["ready","unready"].contains(type),let s=snapshot{cmd["phaseKey"]="\(s.day).\(s.phase).\(s.runoff)"};cmd["target"]=target;cmd["text"]=text;cmd["channel"]=channel
        if online {run {let e=try await self.request(path:"/rooms/\(self.connection?.code ?? "")/actions",method:"POST",body:cmd);if e.closed==true{self.clear()}else if let s=e.snapshot{self.update(s)}}}
        else { do { let id=actor ?? localActor;_ = try evaluate("JinroEngine.act(room,\(json(id)),\(json(cmd)),Date.now())"); if (try? evaluate("room.closed").toBool())==true{clear();return};try refreshLocal();persist() } catch{self.error=error.localizedDescription} }
    }
    func startScenario(day:Int,phase:String,players:[[String:Any]]) {
        guard !online,let owner=snapshot?.ownerID else{return}
        do{_ = try evaluate("JinroEngine.act(room,\(json(owner)),\(json(["type":"scenario","day":day,"phase":phase,"players":players])),Date.now())");try refreshLocal();persist()}catch{self.error=error.localizedDescription}
    }
    func localView(for id: String) -> Snapshot? {
        guard !online else{return nil}
        do{let raw=try evaluate("JSON.stringify(JinroEngine.snapshot(room,\(json(id))))").toString()!;return try JSONDecoder().decode(Snapshot.self,from:Data(raw.utf8))}catch{return nil}
    }
    func setLocalActor(_ id: String){localActor=id;try? refreshLocal()}
    func control(_ type: String){send(type,as:online ? nil : snapshot?.ownerID)}
    private func refreshLocal() throws {
        let raw=try evaluate("JSON.stringify(JinroEngine.snapshot(room,\(json(localActor))))").toString()!
        let s=try JSONDecoder().decode(Snapshot.self,from:Data(raw.utf8));update(s)
    }
    private func update(_ s: Snapshot){
        if let current=snapshot,current.code==s.code,s.revision<current.revision{return}
        let wasAlive=snapshot?.me?.alive ?? false
        if online && wasAlive && s.me?.alive==false && s.lastVictim==s.meID && lastVictim != s.lastVictim {attackNotice=true;playAttack()}
        clockOffset=online ? s.serverNow/1000-Date().timeIntervalSince1970 : 0
        lastVictim=s.lastVictim;snapshot=s;status="接続中"
        updateClockCue()
    }
    private func updateClockCue(){
        if let notice=timeNotice,notice.expiresAt<=now{timeNotice=nil}
        guard active,let s=snapshot,let deadline=s.deadline,["day","night","vote","defense"].contains(s.phase) else{return}
        let seconds=max(0,Int(ceil(deadline/1000-now.timeIntervalSince1970-clockOffset)))
        if let minutes=clockCues.cue(key:s.code+".\(s.day)."+s.phase+".\(s.runoff)",seconds:seconds,paused:s.paused){
            timeNotice=TimeNotice(minutes:minutes,expiresAt:now.addingTimeInterval(3))
        }
    }
    private func tick(){
        now=Date();updateClockCue();guard snapshot != nil,active else{return}
        if online {if !polling && !busy {polling=true;Task {defer{self.polling=false};do {let e=try await self.request(path:"/rooms/\(self.connection?.code ?? "")",method:"GET");if let s=e.snapshot{self.update(s)}}catch{self.status="再接続中 — 席と役職は保持されます"}}}}
        else {do{let oldPhase=snapshot?.phase;let oldCount=snapshot?.log.count;_ = try evaluate("JinroEngine.tick(room,Date.now(),false)");try refreshLocal();if oldPhase != snapshot?.phase || oldCount != snapshot?.log.count {persist()}}catch{self.error=error.localizedDescription}}
    }
    func sceneActive(_ value: Bool){active=value;if value{tick()}}
    private func run(_ work:@escaping @MainActor () async throws -> Void){guard !busy else{return};busy=true;Task{defer{self.busy=false};do{try await work()}catch is CancellationError {}catch{self.error=error.localizedDescription}}}
    private func request(path:String,method:String,body:[String:Any]?=nil,authenticated:Bool=true) async throws -> APIEnvelope {
        let base=authenticated ? connection?.base ?? apiBase : apiBase
        guard var u=URLComponents(string:base.trimmingCharacters(in:.whitespacesAndNewlines)),let host=u.host,u.scheme=="https" || (u.scheme=="http" && ["localhost","127.0.0.1","::1"].contains(host)),u.user==nil,u.password==nil,u.query==nil,u.fragment==nil else {throw appError("接続先は https:// で入力してください。HTTPはローカル検証のみ使えます。")}
        u.path=u.path.trimmingCharacters(in:CharacterSet(charactersIn:"/"));u.path=(u.path.isEmpty ? "" : "/"+u.path)+path
        guard let url=u.url else{throw appError("接続先URLが不正です。")}
        var req=URLRequest(url:url);req.httpMethod=method;req.timeoutInterval=15;req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        if authenticated,let token=connection?.token{req.setValue("Bearer \(token)",forHTTPHeaderField:"Authorization")}
        if let body{req.httpBody=try JSONSerialization.data(withJSONObject:body)}
        let requestToken=connection?.token
        let (data,response)=try await URLSession.shared.data(for:req)
        if authenticated && connection?.token != requestToken {throw CancellationError()}
        let e=try JSONDecoder().decode(APIEnvelope.self,from:data)
        if authenticated,let http=response as? HTTPURLResponse,[401,404].contains(http.statusCode){clear();self.error=e.error ?? "セッションは終了しました。";throw CancellationError()}
        guard let http=response as? HTTPURLResponse,(200...299).contains(http.statusCode) else{throw appError(e.error ?? "接続できませんでした。")}
        return e
    }
    func appError(_ text:String)->NSError{NSError(domain:"Jinro",code:1,userInfo:[NSLocalizedDescriptionKey:text])}
    private var checkpointURL:URL {
        if let checkpointOverrideURL{return checkpointOverrideURL}
        return FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Jinro",isDirectory:true).appendingPathComponent("offline-session.json")
    }
    private func persist(){
        guard saveSessions else{return}
        if !online {
            guard snapshot != nil,let raw=try? evaluate("JSON.stringify(room)").toString() else{return}
            do {
                let data=try JSONSerialization.data(withJSONObject:["room":raw,"actor":localActor])
                try FileManager.default.createDirectory(at:checkpointURL.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
                #if os(iOS)
                try data.write(to:checkpointURL,options:[.atomic,.completeFileProtection])
                #else
                try data.write(to:checkpointURL,options:.atomic)
                #endif
                try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:checkpointURL.path)
            }catch{self.error="ゲームを保存できません。端末の空き容量を確認してください。"}
            return
        }
        guard let c=connection,let data=try? JSONSerialization.data(withJSONObject:["online":true,"connection":dict(c)]) else{return}
        let q:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:key]
        var result=SecItemUpdate(q as CFDictionary,[kSecValueData as String:data] as CFDictionary)
        if result==errSecItemNotFound {var add=q;add[kSecValueData as String]=data;add[kSecAttrAccessible as String]=kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;result=SecItemAdd(add as CFDictionary,nil)}
        if result != errSecSuccess {self.error="参加情報をKeychainに保存できません（\(result)）。署名設定を確認してください。再起動後の自動復帰は使えません。"}
    }
    private func restore(){
        if let data=try? Data(contentsOf:checkpointURL),let v=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],let raw=v["room"] as? String {
            online=false
            do{_ = try evaluate("var room=\(raw)");localActor=v["actor"] as? String ?? "p0";try refreshLocal();return}catch{self.error="保存したゲームを読み込めません。"}
        }
        let q:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:key,kSecReturnData as String:true,kSecMatchLimit as String:kSecMatchLimitOne]
        var result:CFTypeRef?;guard SecItemCopyMatching(q as CFDictionary,&result)==errSecSuccess,let d=result as? Data,let v=(try? JSONSerialization.jsonObject(with:d)) as? [String:Any] else{return}
        online=v["online"] as? Bool ?? false
        if online,let c=v["connection"],let data=try? JSONSerialization.data(withJSONObject:c),let decoded=try? JSONDecoder().decode(Connection.self,from:data){connection=decoded;apiBase=decoded.base;polling=true;Task{defer{self.polling=false};do{let e=try await self.request(path:"/rooms/\(decoded.code)",method:"GET");if let s=e.snapshot{self.update(s)}}catch{self.error="前回のゲームに接続できません。接続先を確認して「再接続」を押してください。"}}}
        else if let raw=v["room"] as? String{_ = try? evaluate("var room=\(raw)");localActor=v["actor"] as? String ?? "p0";try? refreshLocal()}
    }
    func reconnect(){guard connection != nil else{return};run{let e=try await self.request(path:"/rooms/\(self.connection!.code)",method:"GET");if let s=e.snapshot{self.update(s)}}}
    func clear(){if saveSessions{try? FileManager.default.removeItem(at:checkpointURL)};snapshot=nil;timeNotice=nil;clockCues=ClockCueTracker();connection=nil;online=false;localActor="";let q:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:key];if saveSessions{SecItemDelete(q as CFDictionary)}}
    private func playAttack(){guard attackSound,let url=Bundle.main.url(forResource:"attack",withExtension:"wav") else{return}
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        sound=try? AVAudioPlayer(contentsOf:url);sound?.volume=0.35;sound?.play()
    }
}
