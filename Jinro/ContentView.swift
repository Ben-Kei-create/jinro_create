import SwiftUI

struct ContentView:View {
    @StateObject private var store=GameStore()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingGame=false
    @State private var launchFinished=false
    @State private var modeChooser=false
    @State private var gallery=false
    @State private var setup=false
    @State private var join=false
    @State private var preferences=false
    @State private var rules=false
    @State private var replaceSession=false
    @State private var onlineSetup=false
    @State private var code=""
    @State private var name=""
    var body:some View {
        ZStack{
            NightTheme.background.ignoresSafeArea()
            if showingGame,let s=store.snapshot {GameScreen(s:s,onHome:{showingGame=false})}else{home}
            if !launchFinished {LaunchScene{launchFinished=true}.zIndex(100)}
            if scenePhase != .active {NightTheme.background.ignoresSafeArea().zIndex(200)}
        }
        .preferredColorScheme(.dark).tint(NightTheme.gold)
        .safeAreaInset(edge:.bottom){AdBar()}
        .gameTimeAnnouncement().environmentObject(store)
        .sheet(isPresented:$setup){SetupView(remote:onlineSetup).environmentObject(store).preferredColorScheme(.dark)}
        .sheet(isPresented:$gallery){CardGallery().preferredColorScheme(.dark)}
        .sheet(isPresented:$preferences){AppPreferencesView().environmentObject(store).safeAreaInset(edge:.bottom){AdBar()}.gameTimeAnnouncement()}
        .sheet(isPresented:$rules){RulesReferenceView().safeAreaInset(edge:.bottom){AdBar()}.gameTimeAnnouncement()}
        .sheet(isPresented:$join){
            NavigationStack{
                Form{
                    Section("接続先"){TextField("https://…",text:$store.apiBase).textContentType(.URL)}
                    Section("参加情報"){
                        TextField("セッションコード",text:$code)
                        TextField("名前",text:$name)
                        Button("参加する"){store.joinRemote(code:code,name:name)}
                            .buttonStyle(NightActionButtonStyle()).disabled(store.busy||name.isEmpty||code.count != 8)
                    }
                }.navigationTitle("セッションに参加").toolbar{Button("閉じる"){join=false}}
                    .safeAreaInset(edge:.bottom){AdBar()}
                    .onChange(of:store.snapshot?.code){_,v in if v != nil{join=false;showingGame=true}}
            }.environmentObject(store).preferredColorScheme(.dark)
        }
        .alert("確認してください",isPresented:Binding(get:{store.error != nil},set:{if !$0{store.error=nil}})){Button("閉じる"){store.error=nil}}message:{Text(store.error ?? "")}
        .onChange(of:store.snapshot?.code){old,new in
            if new==nil {showingGame=false}
            else if old==nil {showingGame=true;modeChooser=false;setup=false}
        }
        .onChange(of:scenePhase){_,phase in store.sceneActive(phase == .active)}
        .confirmationDialog("進行中のゲームから退室しますか？",isPresented:$replaceSession,titleVisibility:.visible){
            Button("退室して新しく始める",role:.destructive){if store.online{store.send("leave")}else{store.clear()}}
            Button("キャンセル",role:.cancel){}
        }message:{Text(store.online ? "今の席から退室します。" : "1台モードの進行中ゲームを削除します。")}
        .environmentObject(store)
    }
    private var home:some View {
        NavigationStack{
            GeometryReader{geo in
                ScrollView{
                    // Title screen: one title block, one primary action, one uniform menu.
                    // All type is Mincho so the screen reads as a single voice.
                    VStack(spacing:0){
                        Spacer(minLength:geo.size.height*0.16)
                        VStack(spacing:18){
                            Text("人狼の夜会").font(NightType.display(42)).tracking(8).foregroundStyle(.white)
                            HomeOrnament()
                            Text("会話に集中するための、人狼の進行役").font(NightType.heading(.subheadline)).tracking(2).foregroundStyle(.white.opacity(0.7))
                        }.accessibilityElement(children:.ignore).accessibilityLabel("人狼の夜会。会話に集中するための、人狼の進行役").accessibilityAddTraits(.isHeader)
                        Spacer(minLength:48)
                        VStack(spacing:30){
                            if store.snapshot != nil {
                                Button("続きから"){showingGame=true}.buttonStyle(HomePrimaryButtonStyle())
                            }else{
                                Button("はじめる"){modeChooser=true}.buttonStyle(HomePrimaryButtonStyle())
                            }
                            VStack(spacing:0){
                                if store.snapshot != nil {homeMenuRow("新しく始める"){modeChooser=true};HomeMenuDivider()}
                                homeMenuRow("ルール"){rules=true}
                                HomeMenuDivider()
                                homeMenuRow("役職カード"){gallery=true}
                                HomeMenuDivider()
                                homeMenuRow("設定"){preferences=true}
                            }
                        }
                        Spacer(minLength:geo.size.height*0.08)
                    }.frame(maxWidth:400).padding(.horizontal,36).frame(maxWidth:.infinity).frame(minHeight:geo.size.height)
                }.scrollBounceBehavior(.basedOnSize)
            }.background{SceneBackground(kind:.hall,dim:0.48)}.hideHomeNavigationBar()
                .navigationDestination(isPresented:$modeChooser){
                    ScrollView{
                        VStack(alignment:.leading,spacing:24){
                            Text("端末の使い方").font(NightType.heading(.title)).padding(.top,24)
                            if store.snapshot != nil {
                                Text("進行中のゲームがあります").font(NightType.heading(.headline))
                                Button("ゲームに戻る"){showingGame=true}.buttonStyle(NightActionButtonStyle())
                                Button("退室して新しく始める"){replaceSession=true}.buttonStyle(NightActionButtonStyle(secondary:true))
                            }else{
                                modeButton(title:"1台を交代で使う",detail:"対面・オフライン",symbol:"iphone"){
                                    onlineSetup=false;setup=true
                                }
                                modeButton(title:"全員が自分の端末を使う",detail:"同じ場所でも、離れた場所でも",symbol:"person.3"){
                                    onlineSetup=true;setup=true
                                }
                                Button("招待コードで参加する"){join=true}.buttonStyle(NightActionButtonStyle(secondary:true))
                            }
                        }.padding(24).frame(maxWidth:650).frame(maxWidth:.infinity)
                    }.background{SceneBackground(kind:.hall,dim:0.64)}.navigationTitle("スタート")
                }
        }
    }
    private func homeMenuRow(_ title:String,action:@escaping ()->Void)->some View {
        Button(action:action){
            Text(title).font(NightType.heading(.body)).tracking(4).foregroundStyle(.white.opacity(0.88))
                .frame(maxWidth:.infinity,minHeight:54).contentShape(Rectangle())
        }.buttonStyle(HomeMenuButtonStyle())
    }
    private func modeButton(title:String,detail:String,symbol:String,action:@escaping ()->Void)->some View {
        Button(action:action){
            HStack(spacing:18){
                ThemedIcon(name:symbol,size:55)
                VStack(alignment:.leading,spacing:10){
                    Text(title).font(NightType.heading(.title3,strong:true)).foregroundStyle(.white)
                    Text(detail).font(.subheadline).foregroundStyle(NightTheme.gold)
                }.frame(maxWidth:.infinity,alignment:.leading)
                ThemedIcon(name:"chevron.right").foregroundStyle(NightTheme.gold)
            }.padding(22).frame(minHeight:128)
                .background(NightTheme.panel.opacity(0.92),in:RoundedRectangle(cornerRadius:18))
                .overlay(RoundedRectangle(cornerRadius:18).stroke(NightTheme.gold.opacity(0.65),lineWidth:1))
        }.buttonStyle(.plain)
    }
}

/// Home-only primary button: same gold frame artwork as the in-game primary action, Mincho label.
struct HomePrimaryButtonStyle:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label
            .font(NightType.heading(.title3,strong:true)).tracking(6).foregroundStyle(.white)
            .frame(maxWidth:.infinity,minHeight:62)
            .background{
                GeometryReader{geo in
                    Image("NightButtonFrame").resizable()
                        .frame(width:geo.size.width,height:geo.size.height*1.72)
                        .position(x:geo.size.width/2,y:geo.size.height/2)
                }.clipped()
            }
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration:0.12),value:configuration.isPressed)
    }
}
/// Home menu rows: text only, highlighted with a faint gold wash while pressed.
struct HomeMenuButtonStyle:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label
            .background(NightTheme.gold.opacity(configuration.isPressed ? 0.12 : 0))
            .animation(.easeOut(duration:0.12),value:configuration.isPressed)
    }
}
/// Hairline between menu rows, fading out at both ends.
struct HomeMenuDivider:View {
    var body:some View {
        Rectangle().fill(LinearGradient(colors:[.clear,NightTheme.gold.opacity(0.35),.clear],startPoint:.leading,endPoint:.trailing)).frame(height:1).accessibilityHidden(true)
    }
}
/// Small crescent between two gold rules, under the title.
struct HomeOrnament:View {
    var body:some View {
        HStack(spacing:12){
            Rectangle().fill(LinearGradient(colors:[.clear,NightTheme.gold.opacity(0.7)],startPoint:.leading,endPoint:.trailing)).frame(width:64,height:1)
            Image(systemName:"moon.fill").font(.system(size:11)).foregroundStyle(NightTheme.gold)
            Rectangle().fill(LinearGradient(colors:[NightTheme.gold.opacity(0.7),.clear],startPoint:.leading,endPoint:.trailing)).frame(width:64,height:1)
        }.accessibilityHidden(true)
    }
}

struct SetupView:View {
    let remote:Bool
    @EnvironmentObject var store:GameStore
    @Environment(\.dismiss) private var dismiss
    @State private var c=GameConfig()
    @State private var names=Array(repeating:"",count:20)
    @State private var name=""
    @State private var advanced=false
    private var validNames:Bool {
        let entered=names.prefix(c.count).map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}
        return entered.allSatisfy{!$0.isEmpty && $0.count<=20} && Set(entered).count==c.count
    }
    var body:some View {
        NavigationStack{Form{
            Section{Picker("進行役",selection:$c.gm){Text("GMなし").tag(false);Text("専任GMあり").tag(true)};Text(c.gm ? "GMは参加人数に含みません。全員の役職を確認できます。" : "作成者も参加します。役職は本人にだけ表示します。").font(.caption).foregroundStyle(.secondary)}
            Section("人数と配役"){
                HStack{Button("13人の標準構成"){c.preset(13)};Spacer();Button("9人の標準構成"){c.preset(9)}}
                Stepper("参加者 \(c.count)人",value:$c.count,in:5...20)
                ForEach(Role.allCases){role in Stepper(value:Binding(get:{c.roles[role.rawValue] ?? 0},set:{c.roles[role.rawValue]=$0}),in:0...20){NightLabel("\(role.title)  \(c.roles[role.rawValue] ?? 0)人",systemImage:role.symbol)}}
                Text("合計 \(c.total) / \(c.count)人").foregroundStyle(c.total == c.count ? NightTheme.gold : .red)
                let v=store.validation(c)
                ForEach(v.errors,id:\.self){Text($0).font(.caption).foregroundStyle(.red)}
                ForEach(v.warnings,id:\.self){NightLabel($0,systemImage:"info.circle").font(.caption).foregroundStyle(.orange)}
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
            }.disabled(!store.validation(c).errors.isEmpty||store.busy||(remote&&name.trimmingCharacters(in:.whitespaces).isEmpty)||(!remote && !validNames))}
        }.safeAreaInset(edge:.bottom,spacing:0){AdBar()}.navigationTitle("ゲームの準備").toolbar{Button("閉じる"){dismiss()}}
        .onChange(of:c.daySeconds){_,v in c.minDaySeconds=min(c.minDaySeconds,v)}
        .onChange(of:store.snapshot?.code){_,v in if v != nil{dismiss()}}
    }
}
}
