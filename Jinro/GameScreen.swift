import SwiftUI

struct GameScreen:View {
    let s:Snapshot
    var onHome:()->Void = {}
    @EnvironmentObject var store:GameStore
    @State private var secret=false
    @State private var selectedPerson=""
    @State private var confirmation=""
    @State private var tab:GameTab = .board
    @State private var scenario=false
    @State private var waitingRoom=false
    @State private var returnToWaiting=false
    @State private var phaseGuide=true
    @State private var guidedRound=false
    @State private var visited:Set<String>=[]
    /// Villager's night suspicion. Memory only; cleared whenever the day or phase changes.
    @State private var suspicion=""
    var body:some View{
        VStack(spacing:0){
            PhaseBanner(s:s,onHome:onHome)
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
        .onChange(of:s.day){_,_ in suspicion="";visited=[];phaseGuide=true;secret=false;tab = .board}
        .onChange(of:s.phase){_,_ in suspicion="";visited=[];phaseGuide=true;secret=false;scenario=false;waitingRoom=false;returnToWaiting=false;tab = .board}
        .onChange(of:s.runoff){_,_ in visited=[];phaseGuide=true;secret=false;tab = .board}
        .onChange(of:timeUp){_,up in if up && s.phase=="night" {phaseGuide=true;tab = .board}}
        .sheet(isPresented:$secret,onDismiss:{if guidedRound{phaseGuide=true;guidedRound=false};if returnToWaiting{returnToWaiting=false;waitingRoom=true}}){SecretView(personID:selectedPerson,onFinish:{visited.insert(selectedPerson);if store.online{returnToWaiting=true}},onChat:{guidedRound=false;phaseGuide=false;tab = .chat},suspicion:$suspicion).environmentObject(store).preferredColorScheme(.dark).safeAreaInset(edge:.bottom){AdBar()}.gameTimeAnnouncement()}
        .sheet(isPresented:$waitingRoom){SessionWaitingRoom(s:s).environmentObject(store).safeAreaInset(edge:.bottom){AdBar()}.gameTimeAnnouncement()}
        .sheet(isPresented:$scenario){ScenarioView(s:s).environmentObject(store).safeAreaInset(edge:.bottom){AdBar()}.gameTimeAnnouncement()}
        .overlay {
            if phaseGuide && s.phase != "lobby" && !s.paused {
                PhaseInstructionScreen(s:s,online:store.online,next:nextTurn,roundComplete:nextTurn==nil,open:{
                    phaseGuide=false
                    if !store.online,let p=nextTurn {selectedPerson=p.id;guidedRound=true;secret=true}
                    else if s.phase=="night" {selectedPerson=s.meID;secret=true}
                    else {tab = .board}
                },close:{phaseGuide=false;tab = .board})
            }
        }
        .gameTimeAnnouncement()
        .confirmationDialog("この操作を行いますか？",isPresented:Binding(get:{!confirmation.isEmpty},set:{if !$0{confirmation=""}}),titleVisibility:.visible){
            if confirmation=="force"{Button("未入力を棄権・行動なしとして進む",role:.destructive){store.control("force");confirmation=""}}
            if confirmation=="close"{Button("全員のセッションを終了",role:.destructive){store.control("close");confirmation=""}}
            if confirmation=="leave"{Button("退室する",role:.destructive){if store.online{store.send("leave")}else{store.clear()};confirmation=""}}
            if confirmation=="resume"{Button("不在者の席を残して再開"){store.control("resume");confirmation=""}}
            Button("キャンセル",role:.cancel){confirmation=""}
        }
        .overlay{if store.attackNotice {ZStack{NightTheme.background.ignoresSafeArea();LinearGradient(colors:[NightTheme.red.opacity(0.65),.clear],startPoint:.top,endPoint:.bottom).ignoresSafeArea();VStack(spacing:24){ThemedIcon(name:"pawprint.fill").font(.system(size:80)).foregroundStyle(.red.opacity(0.7));Text("襲撃されました").font(NightType.display(34)).tracking(3);Text("以後は会話や投票に参加せず、\nゲームを見守ってください。").multilineTextAlignment(.center).foregroundStyle(.secondary);Button("確認しました"){store.attackNotice=false}.buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule)}}}}
    }
    private var nextTurn:Player? {
        s.players.first{!$0.gm && !$0.left && $0.alive && !visited.contains($0.id) && (s.phase != "vote" || !s.candidates.contains($0.id))}
    }
    private var nightInputGuide:some View {
        Button{visited=[];phaseGuide=true}label:{
            HStack(spacing:12){
                ThemedIcon(name:"moon.stars",size:36)
                VStack(alignment:.leading,spacing:5){
                    Text(timeUp ? "夜の入力を確認する" : "夜の画面へ").font(NightType.heading(.headline))
                    Text(store.online ? "自分の操作を開く" : "端末を順番に渡す").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                ThemedIcon(name:"chevron.right")
            }.padding(18).background(NightTheme.panel,in:RoundedRectangle(cornerRadius:18))
        }.buttonStyle(.plain)
    }

    private var board:some View{
        ScrollView{VStack(alignment:.leading,spacing:16){
            if s.paused{
                Panel(accent:.orange){
                    PanelTitle(title:"一時停止中",symbol:"pause.circle.fill",tint:.orange)
                    Text(s.pauseReason).font(.subheadline)
                    Text("席と役職は保持されています。復帰すると同じゲームを再開します。").font(.caption).foregroundStyle(.secondary)
                    if s.isOwner || !store.online{
                        HStack(spacing:10){
                            Button("相談して継続する"){confirmation="resume"}.buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule)
                            Button("ゲームを終了",role:.destructive){confirmation="close"}.buttonStyle(NightActionButtonStyle(secondary:true)).buttonBorderShape(.capsule)
                        }
                    }
                }
            }
            if store.online{
                HStack(spacing:8){
                    HStack(spacing:6){
                        Circle().fill(store.status=="接続中" ? .green : .orange).frame(width:7,height:7)
                        Text(store.status).font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal,10).padding(.vertical,5)
                    .background(NightTheme.panel.opacity(0.72),in:Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.08),lineWidth:0.8))
                    Spacer()
                    Text(s.code).font(.caption.monospaced().weight(.medium)).tracking(1.5).textSelection(.enabled)
                        .padding(.horizontal,10).padding(.vertical,5)
                        .background(NightTheme.gold.opacity(0.12),in:Capsule())
                        .overlay(Capsule().stroke(NightTheme.gold.opacity(0.28),lineWidth:0.8))
                        .foregroundStyle(NightTheme.gold)
                }
            }
            if s.phase=="lobby" {
                let joined=s.players.filter{!$0.gm && !$0.left}.count
                Panel{
                    PanelTitle(title:"参加者の待機",symbol:"person.3.fill")
                    HStack(alignment:.firstTextBaseline){
                        Text("\(joined)").font(.system(size:36,weight:.light,design:.serif)).foregroundStyle(NightTheme.gold).monospacedDigit()
                        Text("/ \(s.config.count)人").font(.headline).foregroundStyle(.secondary)
                        Spacer()
                        Text(s.config.gm ? "専任GMあり" : "GMなし・自動進行")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal,10).padding(.vertical,4)
                            .background(.white.opacity(0.06),in:Capsule())
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value:Double(min(joined,s.config.count)),total:Double(max(1,s.config.count)))
                        .tint(NightTheme.gold)
                    if store.online{
                        ShareLink(item:s.code){
                            NightLabel("コード \(s.code) を共有",systemImage:"square.and.arrow.up")
                                .frame(maxWidth:.infinity)
                        }
                        .buttonStyle(NightActionButtonStyle(secondary:true))
                        .buttonBorderShape(.capsule)
                    }
                    if s.isOwner || !store.online{
                        Button{store.control("start")}label:{
                            NightLabel("役職を配って開始",systemImage:"sparkles").font(.headline).frame(maxWidth:.infinity).padding(.vertical,4)
                        }
                        .buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule).controlSize(.large)
                        .disabled(joined != s.config.count)
                        if !store.online && s.config.gm{
                            Button{scenario=true}label:{
                                NightLabel("途中の状態から開始",systemImage:"clock.arrow.trianglehead.counterclockwise.rotate.90").frame(maxWidth:.infinity)
                            }.buttonStyle(NightActionButtonStyle(secondary:true)).buttonBorderShape(.capsule)
                        }
                    }
                }
            }else if s.phase=="ended" {
                Panel{
                    PanelTitle(title:"決着",symbol:"flag.checkered")
                    Text(s.winner.map{$0+"の勝利"} ?? "ゲーム終了")
                        .font(NightType.display(30))
                        .tracking(2)
                        .foregroundStyle(s.winner == "人狼陣営" ? NightTheme.red : NightTheme.gold)
                    Text("全員の役職を公開しました。参加者一覧から確認できます。").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            else {
                if s.phase=="night" && !s.paused{nightInputGuide}
                if store.online {
                    Button{waitingRoom=true}label:{NightLabel("待機室・みんなの完了状況",systemImage:"person.3").frame(maxWidth:.infinity)}.buttonStyle(NightActionButtonStyle(secondary:true))
                    Button{selectedPerson=s.meID;secret=true}label:{
                        HStack(spacing:10){
                            ThemedIcon(name:"lock.shield.fill")
                            Text(s.me?.gm==true ? "GM情報を確認" : "役職・夜の行動")
                            Spacer()
                            ThemedIcon(name:"chevron.right").font(.caption.weight(.semibold)).opacity(0.75)
                        }
                        .font(.headline)
                        .padding(.horizontal,18).padding(.vertical,14)
                    }
                    .buttonStyle(NightActionButtonStyle())
                    .buttonBorderShape(.capsule)
                    .shadow(color:NightTheme.gold.opacity(0.22),radius:12,x:0,y:4)
                }
                else {
                    Panel{
                        PanelTitle(title:"端末を渡す",symbol:"hand.raised.fill")
                        Text("本人が名前を選び、周囲に見られない状態で確認してください。").font(.caption).foregroundStyle(.secondary)
                        let visiblePlayers=s.players.filter{!$0.left}
                        VStack(spacing:0){
                            ForEach(visiblePlayers){p in
                                Button{selectedPerson=p.id;secret=true}label:{
                                    HStack(spacing:12){
                                        ThemedIcon(name:"player.avatar",size:30)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(NightTheme.gold)
                                            .frame(width:32,height:32)
                                            .background(NightTheme.gold.opacity(0.12),in:Circle())
                                        Text(p.name).font(.body)
                                        if p.gm{Text("GM").font(.caption2.weight(.medium)).padding(.horizontal,6).padding(.vertical,2).background(.white.opacity(0.08),in:Capsule()).foregroundStyle(.secondary)}
                                        Spacer()
                                        ThemedIcon(name:"lock").font(.caption).foregroundStyle(.secondary)
                                        ThemedIcon(name:"chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                                    }.padding(.vertical,9).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                if p.id != visiblePlayers.last?.id{Divider().opacity(0.28)}
                            }
                        }
                    }
                }
                if s.phase=="morning" {
                    Panel{
                        PanelTitle(title:"朝になりました",symbol:"sun.horizon.fill")
                        Text(s.lastVictim.map{s.name($0)+"が襲撃されました。"} ?? "犠牲者はいません。")
                            .font(NightType.heading(.title3))
                            .foregroundStyle(s.lastVictim != nil ? NightTheme.red : NightTheme.gold)
                    }
                }
                if s.phase=="vote" {VotePanel(s:s,timeUp:timeUp)}
                if s.phase=="defense"{
                    Panel{
                        PanelTitle(title:"最終弁明",symbol:"mic.fill")
                        if !s.candidates.isEmpty{
                            HStack(spacing:8){
                                Text("弁明中").font(.caption.weight(.medium)).padding(.horizontal,8).padding(.vertical,3).background(NightTheme.gold.opacity(0.18),in:Capsule()).foregroundStyle(NightTheme.gold)
                                Text(s.name(s.candidates[defenseIndex])).font(NightType.heading(.title3,strong:true)).foregroundStyle(NightTheme.gold)
                            }
                        }
                        VStack(spacing:0){
                            ForEach(Array(s.candidates.enumerated()),id:\.element){i,id in
                                let active=i == defenseIndex
                                HStack(spacing:12){
                                    Text("\(i+1)").font(.caption.monospacedDigit().weight(.bold))
                                        .frame(width:24,height:24)
                                        .background(active ? NightTheme.gold.opacity(0.24) : .white.opacity(0.06),in:Circle())
                                        .foregroundStyle(active ? NightTheme.gold : .secondary)
                                    Text(s.name(id)).font(active ? .body.weight(.semibold) : .body)
                                    Spacer()
                                    Text("\(s.config.defenseSeconds)秒").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                }.padding(.vertical,7)
                                if i < s.candidates.count-1{Divider().opacity(0.25)}
                            }
                        }
                        Text("表示順に弁明し、終了後に候補者以外が一斉投票します。").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if s.phase=="day" && s.config.speakOrder{
                    Panel{
                        PanelTitle(title:"発言順",symbol:"person.wave.2.fill")
                        if let first=s.speakers.first{
                            Text("次は \(s.name(first))").font(NightType.heading(.title3,strong:true)).foregroundStyle(NightTheme.gold)
                            Text(s.speakers.map{s.name($0)}.joined(separator:" → ")).font(.caption).foregroundStyle(.secondary)
                            if s.isOwner || s.meID==first || !store.online{
                                Button("発言を終える"){store.controlOrSendSpoken(s)}.buttonStyle(NightActionButtonStyle(secondary:true)).buttonBorderShape(.capsule)
                            }
                        }else{
                            Text("全員の発言が終わりました。").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                if s.config.voteOrder{
                    Panel{
                        PanelTitle(title:"投票順",symbol:"list.number")
                        if let id=s.nextVoter{Text("次は \(s.name(id))").font(NightType.heading(.title3,strong:true)).foregroundStyle(NightTheme.gold)}
                        Text(s.order.filter{id in s.players.contains{$0.id==id && $0.alive}}.map{s.name($0)}.joined(separator:" → ")).font(.subheadline)
                        Text("順番の表示です。投票操作は同時にできます。決選投票では候補者は投票しません。").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if (s.isOwner || !store.online) && !s.paused{
                    let canForce=["night","vote"].contains(s.phase)
                    Panel{
                        PanelTitle(title:"進行操作",symbol:"play.circle.fill")
                        HStack(spacing:10){
                            Button{store.control("pause")}label:{
                                NightLabel("一時停止",systemImage:"pause.fill").frame(maxWidth:.infinity)
                            }.buttonStyle(NightActionButtonStyle(secondary:true)).buttonBorderShape(.capsule)
                            Button{store.control("advance")}label:{
                                NightLabel(nextLabel,systemImage:"forward.fill").frame(maxWidth:.infinity)
                            }.buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule)
                                .disabled(s.phase=="night" && s.nightReady==false || s.phase=="vote" && s.submittedVotes<s.neededVotes)
                        }
                        if canForce{
                            if timeUp{
                                Button(role:.destructive){confirmation="force"}label:{
                                    NightLabel("未入力のまま締め切る",systemImage:"exclamationmark.circle.fill").frame(maxWidth:.infinity)
                                }.buttonStyle(NightActionButtonStyle(secondary:true)).buttonBorderShape(.capsule).tint(NightTheme.red)
                            }else{
                                Button("未入力のまま締め切る",role:.destructive){confirmation="force"}.font(.caption)
                            }
                        }
                    }
                }
            }
            Panel{
                HStack{
                    PanelTitle(title:"参加者",symbol:"person.2.fill")
                    Spacer()
                    let aliveCount=s.players.filter{!$0.gm && $0.alive && !$0.left}.count
                    Text("生存 \(aliveCount)").font(.caption.monospacedDigit()).foregroundStyle(NightTheme.gold)
                        .padding(.horizontal,8).padding(.vertical,3)
                        .background(NightTheme.gold.opacity(0.12),in:Capsule())
                }
                VStack(spacing:0){
                    ForEach(s.players){p in
                        HStack(spacing:10){
                            Circle()
                                .fill(p.left ? .gray.opacity(0.5) : p.alive ? (store.online && !p.connected ? .orange : NightTheme.gold) : .gray.opacity(0.4))
                                .frame(width:7,height:7)
                            Text(p.name).foregroundStyle(p.left || !p.alive ? .secondary : .primary)
                            if p.gm{
                                Text("GM").font(.caption2.weight(.semibold))
                                    .padding(.horizontal,6).padding(.vertical,2)
                                    .background(NightTheme.gold.opacity(0.14),in:Capsule())
                                    .foregroundStyle(NightTheme.gold)
                            }
                            Spacer()
                            if s.phase=="ended",let r=p.role.flatMap(Role.init(rawValue:)){
                                NightLabel(r.title,systemImage:r.symbol).font(.caption.weight(.medium)).foregroundStyle(r.color)
                            }else{
                                Text(p.left ? "退室" : !p.alive ? "脱落" : store.online && !p.connected ? "接続待ち" : "")
                                    .font(.caption).foregroundStyle(store.online && !p.connected && p.alive && !p.left ? .orange : .secondary)
                            }
                            if s.phase=="lobby"&&s.isOwner&&p.id != s.meID{
                                Button("退出",role:.destructive){store.send("kick",target:p.id)}.font(.caption)
                            }
                        }.padding(.vertical,7)
                        if p.id != s.players.last?.id{Divider().opacity(0.22)}
                    }
                }
            }
            if !s.log.isEmpty{
                Panel{
                    PanelTitle(title:"進行記録",symbol:"scroll.fill")
                    let recent=Array(s.log.suffix(30).reversed())
                    VStack(alignment:.leading,spacing:0){
                        ForEach(Array(recent.enumerated()),id:\.element.id){i,e in
                            HStack(alignment:.top,spacing:10){
                                Circle().fill(i==0 ? NightTheme.gold : .white.opacity(0.22)).frame(width:6,height:6).padding(.top,6)
                                Text(e.text).font(.subheadline).foregroundStyle(i==0 ? .primary : .secondary).textSelection(.enabled)
                            }.padding(.vertical,5)
                            if i < recent.count-1{Divider().opacity(0.16)}
                        }
                    }
                }
            }
        }.padding(.horizontal,16).padding(.vertical,14).frame(maxWidth:760)}.frame(maxWidth:.infinity).scrollContentBackground(.hidden).background{SceneBackground(phase:s.phase,kind:.scene,dim:0.64)}.navigationTitle("進行").navigationBarTitleDisplayModeCompat()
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
    private var settings:some View{
        Form{
            Section{
                LabeledContent{Text(store.online ? "複数端末" : "1台・オフライン")}label:{NightLabel("接続",systemImage:store.online ? "antenna.radiowaves.left.and.right" : "iphone")}
                LabeledContent{Text(s.config.gm ? "専任GMあり" : "GMなし")}label:{NightLabel("進行役",systemImage:"person.badge.shield.checkmark")}
                LabeledContent{Text("\(s.config.count)人").monospacedDigit()}label:{NightLabel("参加者",systemImage:"person.3")}
            }header:{NightLabel("このゲーム",systemImage:"sparkles").foregroundStyle(NightTheme.gold)}
            .listRowBackground(NightTheme.panel.opacity(0.74))
            Section{
                ForEach(Role.allCases){r in
                    LabeledContent{Text("\(s.config.roles[r.rawValue] ?? 0)人").monospacedDigit()}label:{Label{Text(r.title)}icon:{ThemedIcon(name:r.symbol).foregroundStyle(r.color)}}
                }
            }header:{NightLabel("配役",systemImage:"square.stack.3d.up").foregroundStyle(NightTheme.gold)}
            .listRowBackground(NightTheme.panel.opacity(0.74))
            Section{
                LabeledContent{Text("\(s.config.daySeconds/60)分").monospacedDigit()}label:{NightLabel("初日の議論",systemImage:"sun.max")}
                LabeledContent{Text("\(s.config.nightSeconds/60)分").monospacedDigit()}label:{NightLabel("夜",systemImage:"moon")}
                LabeledContent{Text(s.config.firstAttack ? "あり" : "なし")}label:{NightLabel("初夜の襲撃",systemImage:"pawprint")}
                LabeledContent{Text(s.config.firstSeer ? "あり" : "なし")}label:{NightLabel("初夜の占い",systemImage:"eye")}
                LabeledContent{Text(s.config.repeatGuard ? "あり" : "なし")}label:{NightLabel("連続護衛",systemImage:"shield.lefthalf.filled")}
            }header:{NightLabel("ルール",systemImage:"book.closed").foregroundStyle(NightTheme.gold)}
            footer:{Text("狂人は占い・霊媒とも人間です。自分への能力使用と投票はできません。決選投票が2回同票なら処刑なし。")}
            .listRowBackground(NightTheme.panel.opacity(0.74))
            Section{
                Toggle(isOn:$store.attackSound){NightLabel("襲撃の効果音",systemImage:"speaker.wave.2")}
            }header:{NightLabel("表示と音",systemImage:"speaker.wave.2").foregroundStyle(NightTheme.gold)}
            footer:{Text("初期状態はオフです。マナーモードとシステム音量に従います。")}
            .listRowBackground(NightTheme.panel.opacity(0.74))
            Section{
                if store.online{Button{store.reconnect()}label:{NightLabel("再接続",systemImage:"arrow.clockwise")}}
            }header:{NightLabel("セッションの保持",systemImage:"lock.shield").foregroundStyle(NightTheme.gold)}
            footer:{Text(store.online ? "最後に誰かが通信してから3時間で失効。30秒以上通信がない人がいると一時停止し、復帰で再開します。画面移動では退室しません。全員が明示的に退室すると削除します。" : "状態はこの端末に保存します。アプリを閉じても復帰できます。端末を共有するため、他人が役職画面を開かないようにしてください。")}
            .listRowBackground(NightTheme.panel.opacity(0.74))
            Section{
                if s.isOwner || !store.online{Button(role:.destructive){confirmation="close"}label:{NightLabel("全員のセッションを終了",systemImage:"xmark.octagon")}}
                Button(role:.destructive){confirmation="leave"}label:{NightLabel(store.online ? "退室する" : "この端末のゲームを削除",systemImage:store.online ? "rectangle.portrait.and.arrow.right" : "trash")}
            }
            .listRowBackground(NightTheme.panel.opacity(0.74))
        }.scrollContentBackground(.hidden).background{SceneBackground(phase:s.phase,kind:.hall,dim:0.74)}.navigationTitle("設定").navigationBarTitleDisplayModeCompat()
    }
}

struct TimeUpNotice:View {
    let text:String
    var body:some View {
        HStack(alignment:.top,spacing:10){
            ThemedIcon(name:"hourglass.bottomhalf.filled").foregroundStyle(NightTheme.gold).padding(.top,2)
            Text(text).font(.subheadline)
        }
        .padding(12)
        .frame(maxWidth:.infinity,alignment:.leading)
        .background(NightTheme.gold.opacity(0.12),in:RoundedRectangle(cornerRadius:12))
        .overlay(RoundedRectangle(cornerRadius:12).stroke(NightTheme.gold.opacity(0.32),lineWidth:0.8))
    }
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
    var timeUp:Bool=false
    @EnvironmentObject var store:GameStore
    @State private var target=""
    @State private var confirm=false
    var body:some View{
        Panel{
            HStack{
                PanelTitle(title:"投票",symbol:"checkmark.seal.fill")
                Spacer()
                Text("\(s.submittedVotes) / \(s.neededVotes)人").font(.caption.monospacedDigit()).foregroundStyle(NightTheme.gold)
                    .padding(.horizontal,8).padding(.vertical,3)
                    .background(NightTheme.gold.opacity(0.12),in:Capsule())
            }
            ProgressView(value:Double(min(s.submittedVotes,s.neededVotes)),total:Double(max(1,s.neededVotes))).tint(NightTheme.gold)
            if timeUp{
                TimeUpNotice(text:"時間になりました。未投票の人がいます。全員の投票がそろうか、進行役が締め切るまで集計に進みません。")
            }
            if store.online&&s.canVote{
                if s.voted{
                    NightLabel("投票を受け付けました。",systemImage:"checkmark.circle.fill").foregroundStyle(NightTheme.gold)
                }else{
                    Picker("投票先",selection:$target){Text("選んでください").tag("");ForEach(s.players.filter{s.targets.contains($0.id)}){Text($0.name).tag($0.id)}}
                    if !target.isEmpty{Text("投票先：\(s.name(target))").font(NightType.heading(.headline)).foregroundStyle(NightTheme.gold)}
                    Button{confirm=true}label:{Text("投票を確定").frame(maxWidth:.infinity)}.buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule).disabled(target.isEmpty)
                }
            }else if !store.online{
                Text("各自の名前から秘密画面を開き、投票してください。").font(.caption).foregroundStyle(.secondary)
            }else{
                Text("候補者・脱落者・GMは投票しません。").font(.caption).foregroundStyle(.secondary)
            }
        }
        .confirmationDialog("\(s.name(target))に投票しますか？",isPresented:$confirm,titleVisibility:.visible){
            Button("投票を確定"){store.send("vote",target:target);target=""}
            Button("キャンセル",role:.cancel){}
        }
    }
}
