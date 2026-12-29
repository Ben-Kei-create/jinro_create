import SwiftUI

struct LaunchScene:View {
    let finish:()->Void
    @AppStorage("launchAnimation") private var enabled=true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived=false
    @State private var howling=false
    @State private var titleVisible=false
    @State private var gait=false
    var body:some View {
        GeometryReader{geo in
            let sceneWidth=min(geo.size.width,geo.size.height*9/16)
            ZStack{
                Image("LaunchNight").resizable().scaledToFill().frame(width:sceneWidth,height:geo.size.height).clipped()
                Image(howling ? "LaunchWolfHowl" : "LaunchWolfRun").resizable().scaledToFit()
                    .frame(width:sceneWidth*0.42,height:geo.size.height*0.26,alignment:.bottom)
                    .position(x:arrived ? sceneWidth*0.67 : sceneWidth*1.35,y:geo.size.height*0.21)
                    .offset(y:!howling && gait ? -4 : 0)
                LinearGradient(colors:[.clear,NightTheme.ink.opacity(0.9)],startPoint:.center,endPoint:.bottom)
                VStack{
                    HStack{Spacer();Button("スキップ",action:finish).font(.subheadline).padding(16).foregroundStyle(.white)}
                    Spacer()
                    Text("人狼の夜会").font(NightType.display(38)).tracking(5).foregroundStyle(.white)
                        .opacity(titleVisible ? 1 : 0).padding(.bottom,160)
                }.padding(.top,50)
            }.frame(width:sceneWidth,height:geo.size.height).clipped().position(x:geo.size.width/2,y:geo.size.height/2).background(NightTheme.ink)
        }.ignoresSafeArea()
            .task {
                guard enabled else{finish();return}
                if reduceMotion {arrived=true;howling=true;titleVisible=true;try? await Task.sleep(for:.milliseconds(700));if !Task.isCancelled{finish()};return}
                withAnimation(.linear(duration:0.12).repeatForever(autoreverses:true)){gait=true}
                withAnimation(.linear(duration:1.15)){arrived=true}
                try? await Task.sleep(for:.milliseconds(1200));guard !Task.isCancelled else{return}
                withAnimation(.easeInOut(duration:0.3)){howling=true;titleVisible=true}
                try? await Task.sleep(for:.milliseconds(1500));if !Task.isCancelled{finish()}
            }
    }
}

struct AppPreferencesView:View {
    @EnvironmentObject var store:GameStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("launchAnimation") private var launchAnimation=true
    var body:some View {
        NavigationStack{
            Form{
                Section("表示と音"){
                    Toggle("起動アニメーション",isOn:$launchAnimation)
                    Toggle("襲撃の効果音",isOn:$store.attackSound)
                }
                Section("複数端末の接続先"){
                    TextField("https://…",text:$store.apiBase)
                    Text("全員で同じサーバーを使います。1台モードでは不要です。").font(.caption)
                }
                Section{Text("人数・配役・時間・ルールは、スタート後の準備画面で設定します。").font(.subheadline)}
            }.scrollContentBackground(.hidden).background{SceneBackground(kind:.hall,dim:0.7)}
                .navigationTitle("設定").toolbar{Button("閉じる"){dismiss()}}
        }.preferredColorScheme(.dark)
    }
}
struct RulesReferenceView:View {
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack{
            ScrollView{
                VStack(alignment:.leading,spacing:24){
                    PanelTitle(title:"基本の流れ",symbol:"hourglass")
                    Text("役職確認 → 夜の行動 → 朝 → 議論 → 投票。決着まで繰り返します。")
                    PanelTitle(title:"勝利条件",symbol:"flag.checkered")
                    Text("人狼が全滅すると村人陣営の勝利。生存している人狼が、人狼以外の人数以上になると人狼陣営の勝利です。")
                    PanelTitle(title:"基本の6役職",symbol:"square.stack.3d.up")
                    ForEach(Role.allCases){r in
                        HStack(alignment:.top,spacing:14){ThemedIcon(name:r.symbol,size:46);VStack(alignment:.leading,spacing:6){Text(r.title).font(NightType.heading(.headline)).foregroundStyle(r.color);Text(r.detail).font(.subheadline)}}
                    }
                    PanelTitle(title:"最初の設定",symbol:"gearshape")
                    Text("13人、人狼3人。初夜の襲撃なし・占いあり。騎士は自分を護衛できず、同じ人の連続護衛もできません。開始前に変更できます。")
                    PanelTitle(title:"同票のとき",symbol:"checkmark.seal.fill")
                    Text("候補者が1人5秒ずつ弁明し、候補者以外で決選投票。決選投票が2回とも同票なら、その日は処刑しません。")
                    PanelTitle(title:"役職を守る",symbol:"lock")
                    Text("1台モードでは名前の本人だけが確認画面を開き、必ず隠してから端末を渡してください。複数端末では本人の役職だけを配信します。")
                }.padding(24).frame(maxWidth:700).frame(maxWidth:.infinity)
            }.background{SceneBackground(kind:.hall,dim:0.7)}.navigationTitle("ルール").toolbar{Button("閉じる"){dismiss()}}
        }.preferredColorScheme(.dark)
    }
}
