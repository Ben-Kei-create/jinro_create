import SwiftUI

struct GameScreen:View {
    let s:Snapshot
    @EnvironmentObject var store:GameStore
    @State private var secret=false
    @State private var selectedPerson=""
    @State private var confirmation=""
    @State private var tab:GameTab = .board
    @State private var scenario=false
    /// Villager's night suspicion. Memory only; cleared whenever the day or phase changes.
    @State private var suspicion=""
    var body:some View{
        VStack(spacing:0){
            PhaseBanner(s:s)
            Group {
                switch tab {
                case .chat where store.online: NavigationStack{ChatView(s:s)}
                case .notes: NavigationStack{NotesView(s:s)}
                case .settings: NavigationStack{settings}
                default: NavigationStack{board}
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            GameTabBar(tabs:ScreenRules.tabs(online:store.online),selection:$tab)
        }
        .background{SceneBackground(phase:s.phase,dim:0.82)}
        .onChange(of:store.online,initial:true){_,online in if !ScreenRules.tabs(online:online).contains(tab){tab = .board}}
        .onChange(of:s.day){_,_ in suspicion=""}
        .onChange(of:s.phase){_,_ in suspicion=""}
        .sheet(isPresented:$secret){SecretView(personID:selectedPerson,suspicion:$suspicion).environmentObject(store).preferredColorScheme(.dark).safeAreaInset(edge:.bottom){AdBar()}}
        .sheet(isPresented:$scenario){ScenarioView(s:s).environmentObject(store).safeAreaInset(edge:.bottom){AdBar()}}
        .confirmationDialog("この操作を行いますか？",isPresented:Binding(get:{!confirmation.isEmpty},set:{if !$0{confirmation=""}}),titleVisibility:.visible){
            if confirmation=="force"{Button("未入力を棄権・行動なしとして進む",role:.destructive){store.control("force");confirmation=""}}
            if confirmation=="close"{Button("全員のセッションを終了",role:.destructive){store.control("close");confirmation=""}}
            if confirmation=="leave"{Button("退室する",role:.destructive){if store.online{store.send("leave")}else{store.clear()};confirmation=""}}
            if confirmation=="resume"{Button("不在者の席を残して再開"){store.control("resume");confirmation=""}}
            Button("キャンセル",role:.cancel){confirmation=""}
        }
        .overlay{if store.attackNotice {ZStack{NightTheme.background.ignoresSafeArea();LinearGradient(colors:[NightTheme.red.opacity(0.65),.clear],startPoint:.top,endPoint:.bottom).ignoresSafeArea();VStack(spacing:24){Image(systemName:"pawprint.fill").font(.system(size:80)).foregroundStyle(.red.opacity(0.7));Text("襲撃されました").font(.largeTitle.weight(.medium));Text("以後は会話や投票に参加せず、\nゲームを見守ってください。").multilineTextAlignment(.center).foregroundStyle(.secondary);Button("確認しました"){store.attackNotice=false}.buttonStyle(.borderedProminent)}}}}
    }
    private var board:some View{
        ScrollView{VStack(alignment:.leading,spacing:18){
            if s.paused{Panel{Label("一時停止",systemImage:"pause.circle").font(.title3.bold());Text(s.pauseReason);Text("席と役職は保持されています。復帰すると同じゲームを再開します。").font(.caption).foregroundStyle(.secondary);if s.isOwner || !store.online{Button("相談して継続する"){confirmation="resume"};Button("ゲームを終了",role:.destructive){confirmation="close"}}}}
            if store.online{HStack{Circle().fill(store.status=="接続中" ? .green : .orange).frame(width:7,height:7);Text(store.status).font(.caption).foregroundStyle(.secondary);Spacer();Text(s.code).font(.caption.monospaced()).textSelection(.enabled)}}
            if s.phase=="lobby" {
                Panel{Text("参加者 \(s.players.filter{!$0.gm && !$0.left}.count) / \(s.config.count)人").font(.title2.bold());Text(s.config.gm ? "専任GMあり" : "GMなし・自動進行").foregroundStyle(.secondary);if store.online{ShareLink(item:s.code){Label("コードを共有",systemImage:"square.and.arrow.up")}};if s.isOwner || !store.online{Button("役職を配って開始"){store.control("start")}.buttonStyle(.borderedProminent).controlSize(.large).disabled(s.players.filter{!$0.gm && !$0.left}.count != s.config.count);if !store.online && s.config.gm{Button("途中の状態から開始"){scenario=true}}}}
            }else if s.phase=="ended" {Panel{Text(s.winner.map{$0+"の勝利"} ?? "ゲーム終了").font(.title.bold());Text("全員の役職を公開しました。").foregroundStyle(.secondary)}}
            else {
                if store.online {Button{selectedPerson=s.meID;secret=true}label:{Label(s.me?.gm==true ? "GM情報を確認" : "役職・夜の行動",systemImage:"lock.shield").font(.headline).frame(maxWidth:.infinity).padding(.vertical,10)}.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)}
                else {Panel{PanelTitle(title:"端末を渡す",symbol:"hand.raised");Text("本人が名前を選び、周囲に見られない状態で確認してください。").font(.caption).foregroundStyle(.secondary);ForEach(s.players.filter{!$0.left}){p in Button{selectedPerson=p.id;secret=true}label:{HStack{Text(p.name);Spacer();Image(systemName:"lock").font(.caption).foregroundStyle(.secondary);Image(systemName:"chevron.right").font(.caption)}.padding(.vertical,7).contentShape(Rectangle())}.buttonStyle(.plain);if p.id != s.players.filter({!$0.left}).last?.id{Divider().opacity(0.4)}}}}
                if s.phase=="morning" {Panel{PanelTitle(title:"朝になりました",symbol:"sun.horizon.fill");Text(s.lastVictim.map{s.name($0)+"が襲撃されました。"} ?? "犠牲者はいません。").font(.system(.title3,design:.serif)).foregroundStyle(NightTheme.gold)}}
                // Same wording for every role: abilities and the villager's private pick both live behind the lock screen.
                if s.phase=="night" {Panel{PanelTitle(title:"夜の行動",symbol:"moon.stars");Text(store.online ? "「役職・夜の行動」を開き、画面を見せずに操作してください。入力がそろうと、残り時間の終了時に朝になります。" : "画面を見せずに行動を入力してください。入力がそろうと、残り時間の終了時に朝になります。").font(.subheadline).foregroundStyle(.secondary)
                    // Time is up but required night inputs are missing. The rule (wait for input) is unchanged;
                    // the message names no role and no count so it cannot reveal who holds an ability.
                    if timeUp{Label{Text(store.online ? "時間になりました。夜の入力がそろうまで朝へ進みません。全員、「役職・夜の行動」を開いて未確定がないか確認してください。" : "時間になりました。夜の入力がそろうまで朝へ進みません。全員が順に自分の名前を開き、未確定がないか確認してください。").font(.subheadline)}icon:{Image(systemName:"hourglass.bottomhalf.filled").foregroundStyle(NightTheme.gold)}.padding(12).frame(maxWidth:.infinity,alignment:.leading).background(NightTheme.gold.opacity(0.1),in:RoundedRectangle(cornerRadius:12))}
                }}
                if s.phase=="vote" {VotePanel(s:s)}
                if s.phase=="defense"{Panel{Label("最終弁明",systemImage:"mic").font(.headline);if !s.candidates.isEmpty{Text("弁明中：\(s.name(s.candidates[defenseIndex]))").font(.title3.bold()).foregroundStyle(NightTheme.gold)};ForEach(Array(s.candidates.enumerated()),id:\.element){i,id in HStack{Text("\(i+1)");Text(s.name(id));Spacer();Text("\(s.config.defenseSeconds)秒").foregroundStyle(.secondary)}};Text("表示順に弁明し、終了後に候補者以外が一斉投票します。").font(.caption).foregroundStyle(.secondary)}}
                if s.phase=="day" && s.config.speakOrder{Panel{Label("発言順",systemImage:"person.wave.2").font(.headline);if let first=s.speakers.first{Text("次は \(s.name(first))").font(.title3.bold());Text(s.speakers.map{s.name($0)}.joined(separator:" → ")).font(.caption).foregroundStyle(.secondary);if s.isOwner || s.meID==first || !store.online{Button("発言を終える"){store.controlOrSendSpoken(s)}}}else{Text("全員の発言が終わりました。")}}}
                if s.config.voteOrder{Panel{Label("投票順",systemImage:"list.number").font(.headline);if let id=s.nextVoter{Text("次は \(s.name(id))").font(.title3.bold())};Text(s.order.filter{id in s.players.contains{$0.id==id && $0.alive}}.map{s.name($0)}.joined(separator:" → "));Text("順番の表示です。投票操作は同時にできます。決選投票では候補者は投票しません。").font(.caption).foregroundStyle(.secondary)}}
                if (s.isOwner || !store.online) && !s.paused{Panel{Label("進行操作",systemImage:"play.circle").font(.headline);HStack{Button("一時停止"){store.control("pause")};Spacer();Button(nextLabel){store.control("advance")}.buttonStyle(.borderedProminent)};if ["night","vote"].contains(s.phase){Button("未入力のまま締め切る",role:.destructive){confirmation="force"}.font(.caption)}}}
            }
            Panel{Text("参加者").font(.headline);ForEach(s.players){p in HStack{Circle().fill(p.left ? .gray : p.alive ? NightTheme.gold : .gray).frame(width:6,height:6);Text(p.name);if p.gm{Text("GM").font(.caption).foregroundStyle(.secondary)};Spacer();if s.phase=="ended",let r=p.role.flatMap(Role.init(rawValue:)){Text(r.title).foregroundStyle(r.color)}else{Text(p.left ? "退室" : !p.alive ? "脱落" : store.online && !p.connected ? "接続待ち" : "").font(.caption).foregroundStyle(.secondary)};if s.phase=="lobby"&&s.isOwner&&p.id != s.meID{Button("退出",role:.destructive){store.send("kick",target:p.id)}.font(.caption)}}}}
            if !s.log.isEmpty{Panel{Text("進行記録").font(.headline);ForEach(s.log.suffix(30).reversed()){e in Text(e.text).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled)}}}
        }.padding(18).frame(maxWidth:760)}.frame(maxWidth:.infinity).scrollContentBackground(.hidden).background{SceneBackground(phase:s.phase,dim:0.66)}.navigationTitle("進行").navigationBarTitleDisplayModeCompat()
    }
    /// The phase timer reached zero while the phase is still waiting for required input.
    private var timeUp:Bool {
        guard !s.paused,let deadline=s.deadline else{return false}
        return deadline/1000 <= store.now.timeIntervalSince1970+store.clockOffset
    }
    private var defenseIndex:Int {
        let remaining=s.paused ? (s.remaining ?? 0)/1000 : max(0,(s.deadline ?? 0)/1000-store.now.timeIntervalSince1970-store.clockOffset)
        return max(0,min(s.candidates.count-1,Int((Double(s.candidates.count*s.config.defenseSeconds)-remaining)/Double(s.config.defenseSeconds))))
    }
    private var nextLabel:String{switch s.phase{case "morning":"議論を始める";case "day":"投票へ";case "vote":"集計する";case "defense":"決選投票へ";default:"朝へ"}}
    private var settings:some View{Form{
        Section{
            LabeledContent{Text(store.online ? "複数端末" : "1台・オフライン")}label:{Label("接続",systemImage:store.online ? "antenna.radiowaves.left.and.right" : "iphone")}
            LabeledContent{Text(s.config.gm ? "専任GMあり" : "GMなし")}label:{Label("進行役",systemImage:"person.badge.shield.checkmark")}
            LabeledContent{Text("\(s.config.count)人")}label:{Label("参加者",systemImage:"person.3")}
        }header:{Text("このゲーム")}
        Section("配役"){ForEach(Role.allCases){r in LabeledContent{Text("\(s.config.roles[r.rawValue] ?? 0)人").monospacedDigit()}label:{Label{Text(r.title)}icon:{Image(systemName:r.symbol).foregroundStyle(r.color)}}}}
        Section{
            LabeledContent{Text("\(s.config.daySeconds/60)分")}label:{Label("初日の議論",systemImage:"sun.max")}
            LabeledContent{Text("\(s.config.nightSeconds/60)分")}label:{Label("夜",systemImage:"moon")}
            LabeledContent{Text(s.config.firstAttack ? "あり" : "なし")}label:{Label("初夜の襲撃",systemImage:"pawprint")}
            LabeledContent{Text(s.config.firstSeer ? "あり" : "なし")}label:{Label("初夜の占い",systemImage:"eye")}
            LabeledContent{Text(s.config.repeatGuard ? "あり" : "なし")}label:{Label("連続護衛",systemImage:"shield.lefthalf.filled")}
        }header:{Text("ルール")}footer:{Text("狂人は占い・霊媒とも人間です。自分への能力使用と投票はできません。決選投票が2回同票なら処刑なし。")}
        Section{Toggle(isOn:$store.attackSound){Label("襲撃の効果音",systemImage:"speaker.wave.2")}}header:{Text("表示と音")}footer:{Text("初期状態はオフです。マナーモードとシステム音量に従います。")}
        Section{if store.online{Button{store.reconnect()}label:{Label("再接続",systemImage:"arrow.clockwise")}}}header:{Text("セッションの保持")}footer:{Text(store.online ? "最後に誰かが通信してから3時間で失効。30秒以上通信がない人がいると一時停止し、復帰で再開します。画面移動では退室しません。全員が明示的に退室すると削除します。" : "状態はこの端末に保存します。アプリを閉じても復帰できます。端末を共有するため、他人が役職画面を開かないようにしてください。")}
        Section{if s.isOwner || !store.online{Button(role:.destructive){confirmation="close"}label:{Label("全員のセッションを終了",systemImage:"xmark.octagon")}};Button(role:.destructive){confirmation="leave"}label:{Label(store.online ? "退室する" : "この端末のゲームを削除",systemImage:store.online ? "rectangle.portrait.and.arrow.right" : "trash")}}
    }.scrollContentBackground(.hidden).background{SceneBackground(phase:s.phase,dim:0.78)}.navigationTitle("設定").navigationBarTitleDisplayModeCompat()}
}

extension GameStore {
    func controlOrSendSpoken(_ s:Snapshot){if online{send("spoken")}else{control("spoken")}}
}
extension View {
    @ViewBuilder func hideHomeNavigationBar()->some View {
        #if os(iOS)
        self.toolbar(.hidden,for:.navigationBar)
        #else
        self
        #endif
    }
    @ViewBuilder func navigationBarTitleDisplayModeCompat()->some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}
struct VotePanel:View {
    let s:Snapshot
    @EnvironmentObject var store:GameStore
    @State private var target=""
    @State private var confirm=false
    var body:some View{Panel{Label("投票",systemImage:"checkmark.seal").font(.headline);Text("\(s.submittedVotes) / \(s.neededVotes)人が投票済み").foregroundStyle(.secondary);if store.online&&s.canVote{if s.voted{Text("投票を受け付けました。").foregroundStyle(NightTheme.gold)}else{Picker("投票先",selection:$target){Text("選んでください").tag("");ForEach(s.players.filter{s.targets.contains($0.id)}){Text($0.name).tag($0.id)}};if !target.isEmpty{Text("投票先：\(s.name(target))").font(.headline)};Button("投票を確定"){confirm=true}.buttonStyle(.borderedProminent).disabled(target.isEmpty)}}else if !store.online{Text("各自の名前から秘密画面を開き、投票してください。").font(.caption)}else{Text("候補者・脱落者・GMは投票しません。").font(.caption)}}.confirmationDialog("\(s.name(target))に投票しますか？",isPresented:$confirm,titleVisibility:.visible){Button("投票を確定"){store.send("vote",target:target);target=""};Button("キャンセル",role:.cancel){}}}
}
