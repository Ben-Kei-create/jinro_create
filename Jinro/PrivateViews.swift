import SwiftUI

struct SecretView:View {
    let personID:String
    /// Villager's on-screen suspicion. Held in memory by GameScreen only.
    @Binding var suspicion:String
    @EnvironmentObject var store:GameStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var revealed=false
    @State private var target=""
    @State private var confirm=false
    var s:Snapshot? {store.online ? store.snapshot : store.localView(for:personID)}
    var body:some View{
        NavigationStack{ScrollView{VStack(spacing:22){if let s {
            Text(s.name(personID)).font(.title2.bold())
            if revealed && scenePhase == .active {
                if s.me?.gm==true{Panel{Label("GM専用",systemImage:"lock.shield").font(.headline);ForEach(s.players.filter{!$0.gm}){p in HStack{Text(p.name);Spacer();Text(p.role.flatMap(Role.init(rawValue:))?.title ?? "未配布").foregroundStyle(NightTheme.gold)}}}}
                else if let role=s.myRole.flatMap(Role.init(rawValue:)){RoleCard(role:role);if !s.wolfNames.isEmpty{Panel{Text("人狼の仲間").font(.headline);Text(s.wolfNames.joined(separator:"・"))}}}
                else{Text("役職はまだ配られていません。").foregroundStyle(.secondary)}
                if !s.infos.isEmpty{Panel{Label("あなたへの結果",systemImage:"eye").font(.headline);ForEach(Array(s.infos.enumerated()),id:\.offset){_,info in Text(info).foregroundStyle(NightTheme.gold)}}}
                if s.canAct && !s.paused {
                    Panel{Text(actionTitle(s)).font(.headline);if s.acted{Text("行動を受け付けました。").foregroundStyle(NightTheme.gold)}else{
                        NightTargetList(players:s.players.filter{s.targets.contains($0.id)},selection:$target)
                        if !target.isEmpty{Text("対象：\(s.name(target))").font(.title3.bold()).accessibilityAddTraits(.updatesFrequently)}
                        Button("この相手に決定"){confirm=true}.buttonStyle(.borderedProminent).disabled(target.isEmpty)
                    }}
                }
                if ScreenRules.showsNightSuspicion(online:store.online,phase:s.phase,role:s.myRole,alive:s.me?.alive==true,gm:s.me?.gm==true,paused:s.paused){NightSuspicionView(s:s,chosen:$suspicion)}
                if !store.online && s.canVote{VotePanelLocal(s:s)}
                Button("隠して端末を渡す"){revealed=false;dismiss()}.buttonStyle(.borderedProminent).controlSize(.large)
            }else{Panel{Image(systemName:"lock.shield").font(.system(size:48,weight:.ultraLight)).foregroundStyle(NightTheme.gold).frame(maxWidth:.infinity);Text("\(s.name(personID))さん本人ですか？").font(.headline).frame(maxWidth:.infinity);Text("周囲に画面を見せずに開いてください。").font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity);Button("本人の情報を表示"){revealed=true}.buttonStyle(.borderedProminent).frame(maxWidth:.infinity)}}
        }}.padding(20).frame(maxWidth:600)}.frame(maxWidth:.infinity).background(NightTheme.background).navigationTitle("秘密の情報").navigationBarTitleDisplayModeCompat().toolbar{Button("閉じる"){revealed=false;dismiss()}}}
        .confirmationDialog(s.map{"\($0.name(target))を対象にしますか？"} ?? "確認",isPresented:$confirm,titleVisibility:.visible){Button("確定する"){store.send("night",target:target,as:store.online ? nil : personID);target=""};Button("キャンセル",role:.cancel){}}
        .onChange(of:scenePhase){_,p in if p != .active{revealed=false;confirm=false}}
        .onChange(of:store.snapshot?.phase){_,_ in target="";confirm=false}
    }
    private func actionTitle(_ s:Snapshot)->String {switch s.myRole{case "seer":"占う相手を選ぶ";case "knight":"護衛する相手を選ぶ";default:"襲撃する相手を選ぶ"}}
}
struct VotePanelLocal:View {
    let s:Snapshot
    @EnvironmentObject var store:GameStore
    @State private var target=""
    @State private var confirm=false
    var body:some View{Panel{Text("投票").font(.headline);if s.voted{Text("投票済みです。")}else{Picker("投票先",selection:$target){Text("選んでください").tag("");ForEach(s.players.filter{s.targets.contains($0.id)}){Text($0.name).tag($0.id)}};if !target.isEmpty{Text("投票先：\(s.name(target))").font(.headline)};Button("投票を確定"){confirm=true}.disabled(target.isEmpty)}}.confirmationDialog("\(s.name(target))に投票しますか？",isPresented:$confirm,titleVisibility:.visible){Button("確定"){store.send("vote",target:target,as:s.meID);target=""};Button("キャンセル",role:.cancel){}}}
}
struct ChatView:View {
    let s:Snapshot
    @EnvironmentObject var store:GameStore
    @State private var channel="public"
    @State private var target=""
    @State private var drafts:[String:String]=[:]
    @State private var pendingDraftKey:String?
    private let quickReplies=["誰を襲撃しますか？","この方針に賛成です","別の候補を考えたいです","占い師を名乗ります","霊媒師を名乗ります","潜伏します"]
    private var draftKey:String {channel+"."+(channel=="gm" ? target : "")}
    private var text:String {drafts[draftKey] ?? ""}
    private var draftBinding:Binding<String>{Binding(get:{drafts[draftKey] ?? ""},set:{drafts[draftKey]=$0})}
    private var canSend:Bool {
        if channel=="wolves"{return s.myRole=="wolf" && s.me?.alive==true && s.phase=="night"}
        if channel=="gm"{return s.config.gm}
        return s.phase=="lobby" || s.phase=="ended" || (s.me?.alive==true && s.phase != "night")
    }
    var body:some View{
        VStack(spacing:0){if store.online{
            Picker("送信先",selection:$channel){Text("全体").tag("public");if s.myRole=="wolf"{Text("人狼会議").tag("wolves")};if s.config.gm{Text("GM個別").tag("gm")}}.pickerStyle(.segmented).padding()
            if channel=="gm"&&s.me?.gm==true{Picker("相手",selection:$target){Text("選んでください").tag("");ForEach(s.players.filter{!$0.gm && !$0.left}){Text($0.name).tag($0.id)}}.padding(.horizontal)}
            ScrollViewReader{proxy in ScrollView{LazyVStack(alignment:.leading,spacing:12){
                let visible=s.messages.filter{$0.channel==channel && (channel != "gm" || s.me?.gm != true || $0.sender==target || $0.to==target)}
                if visible.isEmpty{VStack(spacing:10){Image(systemName:"bubble.left.and.text.bubble.right").font(.system(size:34,weight:.ultraLight)).foregroundStyle(NightTheme.gold.opacity(0.7));Text("まだメッセージはありません").font(.subheadline).foregroundStyle(.secondary)}.frame(maxWidth:.infinity).padding(.top,60)}
                ForEach(visible){m in ChatBubble(message:m,mine:m.sender==s.meID,channel:channel).id(m.id)}
            }.padding(18)}.scrollContentBackground(.hidden).onChange(of:s.messages.count){_,_ in if let id=s.messages.last?.id{proxy.scrollTo(id,anchor:.bottom)}}}
            if !canSend{Text(channel=="wolves" ? (s.me?.alive==false ? "脱落後は閲覧のみです。" : "人狼会議への送信は夜のみです。") : "夜・脱落後は全体に送信できません。").font(.caption).foregroundStyle(.secondary).padding(8)}
            if channel=="wolves" {
                VStack(alignment:.leading,spacing:6){Text("定型文").font(.caption).foregroundStyle(.secondary);ScrollView(.horizontal,showsIndicators:false){HStack{ForEach(quickReplies,id:\.self){phrase in Button(phrase){store.error=nil;store.send("chat",text:phrase,channel:"wolves")}.buttonStyle(.bordered).controlSize(.large).disabled(!canSend||store.busy)}}}}.padding(.horizontal,16).padding(.vertical,8)
            }
            HStack(alignment:.bottom,spacing:10){TextField(canSend ? "メッセージ" : "閲覧のみ",text:draftBinding,axis:.vertical).lineLimit(1...4).padding(.horizontal,14).padding(.vertical,10).background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:20)).overlay(RoundedRectangle(cornerRadius:20).stroke(.white.opacity(0.1))).disabled(!canSend||store.busy);Button{store.error=nil;pendingDraftKey=draftKey;store.send("chat",target:target.isEmpty ? nil : target,text:text,channel:channel)}label:{Image(systemName:"arrow.up.circle.fill").font(.system(size:34)).accessibilityLabel("送信")}.disabled(!canSend||text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty||text.count>1000||store.busy||(channel=="gm"&&s.me?.gm==true&&target.isEmpty))}.padding(.horizontal,16).padding(.vertical,10).background(NightTheme.ink.opacity(0.6))
        }else{
            // Shared single-device mode never shows chat; GameScreen hides the tab. Kept as a safe fallback.
            ContentUnavailableView("1台モードではチャットを使いません",systemImage:"bubble.left",description:Text("会話は対面で行ってください。"))
        }}.background{SceneBackground(phase:s.phase,dim:0.8)}.navigationTitle("チャット").navigationBarTitleDisplayModeCompat().onAppear{channel=ChatRoute.defaultChannel(phase:s.phase,role:s.myRole)}
        .onChange(of:s.phase){_,_ in channel=ChatRoute.defaultChannel(phase:s.phase,role:s.myRole)}
        .onChange(of:s.myRole){_,_ in channel=ChatRoute.defaultChannel(phase:s.phase,role:s.myRole)}
        .onChange(of:store.busy){_,v in if !v,let key=pendingDraftKey {if store.error==nil{drafts[key]=""};pendingDraftKey=nil}}
    }
}
/// One chat message. Styling is identical for every channel so a glance does not reveal a wolf meeting.
struct ChatBubble:View {
    let message:Message
    let mine:Bool
    let channel:String
    var body:some View {
        HStack{
            if mine{Spacer(minLength:40)}
            VStack(alignment:mine ? .trailing : .leading,spacing:4){
                HStack(spacing:6){Text(message.senderName).font(.caption.bold()).foregroundStyle(NightTheme.gold);Text(Date(timeIntervalSince1970:message.time/1000),style:.time).font(.caption2).foregroundStyle(.secondary)}
                Text(message.text).textSelection(.enabled).padding(.horizontal,14).padding(.vertical,10)
                    .background(mine ? NightTheme.gold.opacity(0.2) : NightTheme.panel.opacity(0.9),in:RoundedRectangle(cornerRadius:16))
                    .overlay(RoundedRectangle(cornerRadius:16).stroke(mine ? NightTheme.gold.opacity(0.35) : .white.opacity(0.08)))
            }
            if !mine{Spacer(minLength:40)}
        }.accessibilityElement(children:.combine)
    }
}
struct NotesView:View {
    let s:Snapshot
    @AppStorage private var text:String
    @AppStorage private var rowsData:Data
    @State private var rows:[String:NoteEntry]=[:]
    init(s:Snapshot){self.s=s;let suffix=s.code+"."+(s.code.hasPrefix("LOCAL-") ? "shared" : s.meID);_text=AppStorage(wrappedValue:"","notes."+suffix);_rowsData=AppStorage(wrappedValue:Data(),"rows."+suffix)}
    var body:some View{Form{
        Section{Label(s.code.hasPrefix("LOCAL-") ? "この端末を使う全員に見えるメモです" : "この端末だけのメモです。送信・共有されません。",systemImage:"lock").font(.caption).foregroundStyle(.secondary)}.listRowBackground(Color.clear)
        Section{TextEditor(text:$text).scrollContentBackground(.hidden).font(.system(.body,design:.serif)).lineSpacing(5).frame(minHeight:170).overlay(alignment:.topLeading){if text.isEmpty{Text("発言・占い結果・気になる点…").font(.system(.body,design:.serif)).foregroundStyle(.tertiary).padding(.top,8).padding(.leading,5).allowsHitTesting(false)}}}header:{Label("自由メモ",systemImage:"pencil.line")}.listRowBackground(NightTheme.panel.opacity(0.7))
        Section{ForEach(s.players.filter{!$0.gm}){p in DisclosureGroup{Picker("役職CO",selection:binding(p.id,\.claim)){Text("未設定").tag("未設定");ForEach(Role.allCases){Text($0.title).tag($0.title)}};Picker("印象",selection:binding(p.id,\.suspicion)){ForEach(["未設定","人間寄り","保留","人狼寄り"],id:\.self){Text($0)}};TextField("根拠・発言",text:binding(p.id,\.reason),axis:.vertical).lineLimit(2...6)}label:{HStack(spacing:10){Circle().fill(impressionColor(rows[p.id]?.suspicion)).frame(width:8,height:8);Text(p.name).foregroundStyle(p.alive ? .primary : .secondary);if !p.alive{Text("脱落").font(.caption2).foregroundStyle(.secondary)};Spacer();Text(rows[p.id]?.claim ?? "未設定").font(.caption).foregroundStyle(.secondary)}}}}header:{Label("参加者ごとの整理",systemImage:"person.text.rectangle")}footer:{Text("印象の色：金＝人間寄り、赤＝人狼寄り、灰＝保留・未設定")}.listRowBackground(NightTheme.panel.opacity(0.7))
    }.scrollContentBackground(.hidden).background{SceneBackground(phase:"night",dim:0.62)}.navigationTitle("メモ").navigationBarTitleDisplayModeCompat().onAppear{rows=(try? JSONDecoder().decode([String:NoteEntry].self,from:rowsData)) ?? [:]}}
    private func impressionColor(_ v:String?)->Color {switch v{case "人間寄り":NightTheme.gold;case "人狼寄り":NightTheme.red;default:.gray.opacity(0.5)}}
    private func binding(_ id:String,_ keyPath:WritableKeyPath<NoteEntry,String>)->Binding<String>{Binding(get:{(rows[id] ?? NoteEntry())[keyPath:keyPath]},set:{value in var n=rows[id] ?? NoteEntry();n[keyPath:keyPath]=value;rows[id]=n;rowsData=(try? JSONEncoder().encode(rows)) ?? Data()})}
}
