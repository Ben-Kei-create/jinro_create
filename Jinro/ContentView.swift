import SwiftUI

struct ContentView:View {
    @StateObject private var store=GameStore()
    @Environment(\.scenePhase) private var scenePhase
    @State private var gallery=false
    @State private var setup=false
    @State private var join=false
    @State private var onlineSetup=false
    @State private var code=""
    @State private var name=""
    var body:some View {
        ZStack{
            NightTheme.background.ignoresSafeArea()
            if let s=store.snapshot {GameScreen(s:s)}else{home}
            if scenePhase != .active {NightTheme.background.ignoresSafeArea().overlay{Image(systemName:"moon.stars").font(.largeTitle).foregroundStyle(NightTheme.gold)}}
        }.environmentObject(store).preferredColorScheme(.dark).tint(NightTheme.gold)
        .safeAreaInset(edge:.bottom){AdBar()}
        .sheet(isPresented:$setup){SetupView(remote:onlineSetup).environmentObject(store).preferredColorScheme(.dark)}
        .sheet(isPresented:$gallery){CardGallery().preferredColorScheme(.dark)}
        .sheet(isPresented:$join){NavigationStack{Form{Section("接続先"){TextField("https://…",text:$store.apiBase).textContentType(.URL);Text("全員が同じサーバーを指定します。").font(.caption)};Section("参加情報"){TextField("セッションコード",text:$code);TextField("名前",text:$name);Button("参加する"){store.joinRemote(code:code,name:name)}.disabled(store.busy||name.isEmpty||code.count != 8)};Section{Text("画面移動では退室しません。最後の通信から3時間で失効します。").font(.footnote)}}.navigationTitle("セッションに参加").toolbar{Button("閉じる"){join=false}}.safeAreaInset(edge:.bottom){AdBar()}.onChange(of:store.snapshot?.code){_,v in if v != nil{join=false}}}}
        .alert("確認してください",isPresented:Binding(get:{store.error != nil},set:{if !$0{store.error=nil}})){Button("閉じる"){store.error=nil}}message:{Text(store.error ?? "")}
        .onChange(of:scenePhase){_,phase in store.sceneActive(phase == .active)}
    }
    private var home:some View {
        NavigationStack{ScrollView{VStack(alignment:.leading,spacing:24){
            VStack(alignment:.leading,spacing:16){Text("人狼の夜会").font(.system(size:38,weight:.medium,design:.serif)).tracking(5);Text("会話に集中するための、人狼ツール。").font(.subheadline).foregroundStyle(.white.opacity(0.75))}.padding(.top,150).padding(.bottom,34)
            Panel{Label("1台で遊ぶ",systemImage:"iphone").font(.title3.bold());Text("オフラインで、端末を順番に渡す。").foregroundStyle(.secondary);Button{onlineSetup=false;setup=true}label:{Text("ゲームを準備").frame(maxWidth:.infinity)}.buttonStyle(.borderedProminent).controlSize(.large)}
            Panel{Label("それぞれの端末で遊ぶ",systemImage:"person.2").font(.title3.bold());Text("離れた場所でも、同じ場所でも。").foregroundStyle(.secondary);HStack{Button("作成する"){onlineSetup=true;setup=true}.buttonStyle(.borderedProminent);Button("参加する"){join=true}.buttonStyle(.bordered)}.controlSize(.large);Text("共通サーバーの準備が必要です。音声通話は含みません。").font(.caption).foregroundStyle(.secondary)}
            HStack{Button("役職カードを見る"){gallery=true};Spacer();Button("再接続"){store.reconnect()}}
        }.padding(24).frame(maxWidth:600)}.background{Image("NightVillage").resizable().scaledToFill().ignoresSafeArea()}.hideHomeNavigationBar()}
    }
}

struct SetupView:View {
    let remote:Bool
    @EnvironmentObject var store:GameStore
    @Environment(\.dismiss) private var dismiss
    @State private var c=GameConfig()
    @State private var names=(1...20).map { "参加者\($0)" }
    @State private var name=""
    @State private var advanced=false
    var body:some View {
        NavigationStack{Form{
            Section{Picker("進行役",selection:$c.gm){Text("GMなし").tag(false);Text("専任GMあり").tag(true)};Text(c.gm ? "GMは参加人数に含みません。全員の役職を確認できます。" : "作成者も参加します。役職は本人にだけ表示します。").font(.caption).foregroundStyle(.secondary)}
            Section("人数と配役"){
                HStack{Button("13人の標準構成"){c.preset(13)};Spacer();Button("9人の標準構成"){c.preset(9)}}
                Stepper("参加者 \(c.count)人",value:$c.count,in:5...20)
                ForEach(Role.allCases){role in Stepper(value:Binding(get:{c.roles[role.rawValue] ?? 0},set:{c.roles[role.rawValue]=$0}),in:0...20){Label("\(role.title)  \(c.roles[role.rawValue] ?? 0)人",systemImage:role.symbol)}}
                Text("合計 \(c.total) / \(c.count)人").foregroundStyle(c.total == c.count ? NightTheme.gold : .red)
                let v=store.validation(c)
                ForEach(v.errors,id:\.self){Text($0).font(.caption).foregroundStyle(.red)}
                ForEach(v.warnings,id:\.self){Label($0,systemImage:"info.circle").font(.caption).foregroundStyle(.orange)}
                Text("13人：村人6・人狼3・能力者各1・狂人1。9人：村人3・人狼2・能力者各1・狂人1。配役は勝ちやすさに影響します。").font(.caption).foregroundStyle(.secondary)
            }
            Section("時間"){
                Stepper("初日の議論 \(c.daySeconds / 60)分",value:$c.daySeconds,in:60...1800,step:60)
                Toggle("議論を1日ごとに1分短縮",isOn:$c.shortenDay)
                if c.shortenDay{Stepper("最短 \(c.minDaySeconds/60)分",value:$c.minDaySeconds,in:60...c.daySeconds,step:60)}
                Stepper("夜 \(c.nightSeconds/60)分",value:$c.nightSeconds,in:60...1800,step:60)
                Stepper("投票 \(c.voteSeconds)秒",value:$c.voteSeconds,in:15...300,step:15)
                Stepper("最終弁明 1人\(c.defenseSeconds)秒",value:$c.defenseSeconds,in:5...60,step:5)
            }
            Section{DisclosureGroup("ルールと進行オプション",isExpanded:$advanced){Toggle("初夜に襲撃する",isOn:$c.firstAttack);Toggle("初夜に占う",isOn:$c.firstSeer);Toggle("連続護衛を認める",isOn:$c.repeatGuard);Toggle("投票順を表示",isOn:$c.voteOrder);Toggle("発言順を表示",isOn:$c.speakOrder);Text("自分への占い・護衛・投票は不可。占いと霊媒は人狼／人間だけを判定します。狂人は人間。人狼が全滅すると村人陣営、人狼が生存者の半数以上になると人狼陣営の勝利です。").font(.caption);Text("同票 → 候補者が順番に最終弁明 → 候補者以外で決選投票。決選投票が2回とも同票なら処刑なし。人狼の襲撃先が同票なら襲撃なし。").font(.caption)}}
            if remote {Section("接続と名前"){TextField("https://…",text:$store.apiBase);TextField(c.gm ? "GMの名前" : "あなたの名前",text:$name);Text("未公開サーバーのURLを入力します。登録・デプロイは別途必要です。").font(.caption)}}
            else {Section("参加者の名前"){ForEach(0..<c.count,id:\.self){i in TextField("参加者\(i+1)",text:$names[i])};Text("1台モードでは、端末を持つ本人を毎回選びます。周囲から画面を隠して操作してください。").font(.caption)}}
            Section{Button(remote ? "セッションを作成" : "待機画面へ"){
                if remote{store.createRemote(config:c,name:name)}else{store.createLocal(config:c,names:Array(names.prefix(c.count)))}
            }.disabled(!store.validation(c).errors.isEmpty||store.busy||(remote&&name.trimmingCharacters(in:.whitespaces).isEmpty))}
        }.safeAreaInset(edge:.bottom,spacing:0){AdBar()}.navigationTitle("ゲームの準備").toolbar{Button("閉じる"){dismiss()}}
        .onChange(of:c.daySeconds){_,v in c.minDaySeconds=min(c.minDaySeconds,v)}
        .onChange(of:store.snapshot?.code){_,v in if v != nil{dismiss()}}
    }
}

}
