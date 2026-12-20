import SwiftUI

enum NightTheme {
    static let background=Color(red:0.055,green:0.068,blue:0.085)
    static let panel=Color(red:0.10,green:0.12,blue:0.15)
    static let gold=Color(red:0.79,green:0.71,blue:0.53)
    static let red=Color(red:0.65,green:0.18,blue:0.23)
    static let ink=Color(red:0.035,green:0.045,blue:0.06)
}
enum BackdropKind {
    case scene, notes, hall, gallery
}
/// Screen backdrop built from the generated `NightVillage` illustration.
/// Each `kind` shifts framing, lighting, and atmosphere tint while preserving legibility.
struct SceneBackground:View {
    var phase:String="night"
    var kind:BackdropKind = .scene
    var dim:Double=0.72
    private var isLightPhase:Bool { ["morning","day","vote","defense"].contains(phase) }
    var body:some View {
        GeometryReader{geo in
            let w=geo.size.width
            let h=geo.size.height
            ZStack{
                NightTheme.ink
                Image("NightVillage")
                    .resizable()
                    .scaledToFill()
                    .frame(width:w,height:h,alignment:kind == .notes ? .bottom : kind == .hall ? .top : .center)
                    .scaleEffect(kind == .notes ? 1.18 : kind == .hall ? 1.10 : 1.02)
                    .saturation(kind == .notes ? 0.52 : isLightPhase && kind == .scene ? 0.88 : 0.96)
                    .contrast(kind == .notes ? 0.90 : 1.04)
                    .clipped()
                NightTheme.ink.opacity(dim)
                // Atmospheric tint tailored to screen purpose and game phase.
                switch kind {
                case .notes:
                    LinearGradient(
                        colors:[Color(red:0.20,green:0.15,blue:0.10).opacity(0.28),Color.clear,Color(red:0.12,green:0.09,blue:0.06).opacity(0.45)],
                        startPoint:.topLeading,
                        endPoint:.bottomTrailing
                    )
                case .hall:
                    RadialGradient(
                        colors:[NightTheme.gold.opacity(0.08),Color.clear,NightTheme.ink.opacity(0.55)],
                        center:.top,
                        startRadius:20,
                        endRadius:max(w,h)*0.95
                    )
                case .gallery:
                    RadialGradient(
                        colors:[NightTheme.gold.opacity(0.10),Color.clear,NightTheme.ink.opacity(0.65)],
                        center:.center,
                        startRadius:40,
                        endRadius:max(w,h)*0.85
                    )
                case .scene:
                    LinearGradient(
                        colors:[(isLightPhase ? NightTheme.gold.opacity(0.14) : Color(red:0.10,green:0.16,blue:0.28).opacity(0.14)),.clear,NightTheme.ink.opacity(0.62)],
                        startPoint:.top,
                        endPoint:.bottom
                    )
                }
                // Soft edge vignette so cards and typography stay crisp at center.
                RadialGradient(
                    colors:[.clear,NightTheme.ink.opacity(0.48)],
                    center:.center,
                    startRadius:min(w,h)*0.32,
                    endRadius:max(w,h)*0.82
                )
            }
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}
struct Panel<Content:View>: View {
    var accent:Color = NightTheme.gold
    @ViewBuilder var content:Content
    var body:some View {
        VStack(alignment:.leading,spacing:14){content}
            .frame(maxWidth:.infinity,alignment:.leading)
            .padding(18)
            .background{
                RoundedRectangle(cornerRadius:20)
                    .fill(NightTheme.panel.opacity(0.76))
                    .background(.ultraThinMaterial.opacity(0.45),in:RoundedRectangle(cornerRadius:20))
            }
            .overlay(
                RoundedRectangle(cornerRadius:20)
                    .stroke(LinearGradient(colors:[accent.opacity(0.30),.white.opacity(0.05),accent.opacity(0.08)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
            )
            .shadow(color:.black.opacity(0.28),radius:14,x:0,y:6)
    }
}
/// Section heading used inside panels: small gold symbol badge + title.
struct PanelTitle:View {
    let title:String
    let symbol:String
    var tint:Color = NightTheme.gold
    var body:some View {
        HStack(spacing:10){
            Image(systemName:symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width:28,height:28)
                .background(tint.opacity(0.14),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(tint.opacity(0.28),lineWidth:0.8))
            Text(title)
                .font(.system(.headline,design:.serif))
                .tracking(0.6)
        }
    }
}
/// Bottom navigation. Symbols switch to their filled variant when selected.
struct GameTabBar:View {
    let tabs:[GameTab]
    @Binding var selection:GameTab
    var body:some View {
        HStack(spacing:4){
            ForEach(tabs){t in
                let on=selection==t
                Button{selection=t}label:{
                    VStack(spacing:3){
                        Image(systemName:on ? t.selectedSymbol : t.symbol)
                            .font(.system(size:18,weight:on ? .semibold : .regular))
                            .frame(height:22)
                        Text(t.title)
                            .font(.caption2.weight(on ? .semibold : .regular))
                            .tracking(0.4)
                    }
                    .frame(maxWidth:.infinity).frame(minHeight:48)
                    .foregroundStyle(on ? NightTheme.gold : .white.opacity(0.58))
                    .background{
                        if on {
                            Capsule()
                                .fill(NightTheme.gold.opacity(0.18))
                                .overlay(Capsule().stroke(NightTheme.gold.opacity(0.32),lineWidth:0.8))
                        }
                    }
                    .contentShape(Capsule())
                }.buttonStyle(.plain).accessibilityLabel(t.title).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .animation(.snappy(duration:0.22),value:selection)
        .padding(5)
        .glassEffect(.regular.tint(NightTheme.ink.opacity(0.55)),in:Capsule())
        .overlay(Capsule().stroke(LinearGradient(colors:[NightTheme.gold.opacity(0.22),.white.opacity(0.06)],startPoint:.top,endPoint:.bottom),lineWidth:0.8))
        .shadow(color:.black.opacity(0.35),radius:16,x:0,y:8)
        .padding(.horizontal,16)
        .padding(.top,6)
        .padding(.bottom,8)
    }
}
struct AdBar:View {
    var body:some View {
        HStack(spacing:8){Text("広告").font(.caption2).padding(.horizontal,6).padding(.vertical,3).overlay(RoundedRectangle(cornerRadius:3).stroke(.secondary.opacity(0.4)));Text("バナー配信は未設定").font(.caption).foregroundStyle(.secondary);Spacer();Image(systemName:"rectangle.bottomthird.inset.filled").foregroundStyle(.secondary)}
            .padding(.horizontal,20).frame(height:50).background(Color(red:0.075,green:0.085,blue:0.10)).overlay(alignment:.top){Divider()}.accessibilityElement(children:.combine)
    }
}
// IDs are public application identifiers, never credentials. No SDK or live ad requests yet.
enum AdConfiguration {
    static let applicationID="ca-app-pub-4859622277330192~2595898113"
    static let productionBannerID="ca-app-pub-4859622277330192/1989906805"
    static let googleTestBannerID="ca-app-pub-3940256099942544/2934735716"
    static let sdkIntegrated=false
    static let useTestAds=true
}
struct RoleCard:View {
    let role:Role
    var preview=false
    var body:some View {
        VStack(spacing:24){
            HStack{Text(preview ? "デザイン見本" : "あなたの役職").font(.caption).tracking(3);Spacer();Image(systemName:"moonphase.waning.crescent")}.foregroundStyle(NightTheme.gold)
            Spacer(minLength:16)
            ZStack{Circle().stroke(role.color.opacity(0.35),lineWidth:1).frame(width:154,height:154);Circle().stroke(role.color.opacity(0.2),lineWidth:1).frame(width:174,height:174);Image(systemName:role.symbol).font(.system(size:65,weight:.ultraLight)).foregroundStyle(role.color).shadow(color:role.color.opacity(0.3),radius:20)}
            VStack(spacing:12){Text(role.title).font(.system(size:38,weight:.medium,design:.serif)).tracking(7);Text(role.team).font(.caption).tracking(3).foregroundStyle(role.color)}
            Rectangle().fill(role.color.opacity(0.4)).frame(width:42,height:1)
            Text(role.detail).font(.body).multilineTextAlignment(.center).lineSpacing(6).foregroundStyle(.white.opacity(0.8))
            Spacer(minLength:16)
            Text(preview ? "人狼の夜会" : "周囲に画面を見せないでください").font(.caption2).foregroundStyle(.secondary)
        }.padding(28).frame(maxWidth:360).frame(height:470).background{Image("NightVillage").resizable().scaledToFill().overlay(.black.opacity(0.35))}.clipShape(RoundedRectangle(cornerRadius:24)).overlay(RoundedRectangle(cornerRadius:24).stroke(role.color.opacity(0.65),lineWidth:1)).padding(4)
    }
}
struct CardGallery:View {
    @Environment(\.dismiss) private var dismiss
    var body:some View{
        NavigationStack{
            ScrollView{
                VStack(spacing:28){
                    VStack(spacing:6){
                        Text("6つの役職").font(.system(size:32,weight:.medium,design:.serif)).tracking(4)
                        Text("すべて利用できます").font(.subheadline).foregroundStyle(.secondary)
                    }.padding(.top,8)
                    ForEach(Role.allCases){RoleCard(role:$0,preview:true)}
                }.padding()
            }
            .scrollContentBackground(.hidden)
            .background{SceneBackground(kind:.gallery,dim:0.74)}
            .navigationTitle("役職カード")
            .toolbar{Button("閉じる"){dismiss()}}
            .safeAreaInset(edge:.bottom){AdBar()}
        }
    }
}
struct PhaseBanner:View {
    @EnvironmentObject var store:GameStore
    let s:Snapshot
    var seconds:Int { if s.paused{return max(0,Int((s.remaining ?? 0)/1000))};return max(0,Int(((s.deadline ?? (store.now.timeIntervalSince1970+store.clockOffset)*1000)-(store.now.timeIntervalSince1970+store.clockOffset)*1000)/1000)) }
    private var waitingForInput:Bool { !s.paused && seconds==0 && ["night","vote"].contains(s.phase) }
    private var symbol:String {switch s.phase{case "night":"moon.stars.fill";case "morning":"sun.horizon.fill";case "vote":"checkmark.seal.fill";case "defense":"mic.fill";case "lobby":"person.3.fill";case "ended":"flag.checkered";default:"sun.max.fill"}}
    var body:some View{
        HStack(spacing:14){
            Image(systemName:waitingForInput ? "hourglass.bottomhalf.filled" : symbol)
                .font(.title3)
                .foregroundStyle(NightTheme.gold)
                .frame(width:42,height:42)
                .background(NightTheme.gold.opacity(waitingForInput ? 0.22 : 0.12),in:Circle())
                .overlay(Circle().stroke(NightTheme.gold.opacity(waitingForInput ? 0.65 : 0.35),lineWidth:1))
            VStack(alignment:.leading,spacing:3){
                Text(s.phaseTitle).font(.system(.headline,design:.serif)).tracking(1)
                Text(s.paused ? "一時停止" : waitingForInput ? "未入力を待っています" : s.phase=="lobby" ? "コード \(s.code)" : "残り時間")
                    .font(.caption)
                    .foregroundStyle(waitingForInput ? NightTheme.gold : .secondary)
            }
            Spacer()
            if s.deadline != nil || s.paused{
                Text(String(format:"%02d:%02d",seconds/60,seconds%60))
                    .font(.system(.title,design:.monospaced).weight(.light))
                    .monospacedDigit()
                    .foregroundStyle(s.paused ? .secondary : waitingForInput ? NightTheme.gold : s.phase=="morning" ? NightTheme.gold : seconds<=10 && seconds>0 ? NightTheme.red : .white)
                    .contentTransition(.numericText(countsDown:true))
            }
        }
        .padding(.horizontal,20).padding(.vertical,10)
        .background{ZStack{NightTheme.ink.opacity(0.62);if s.phase=="morning" || waitingForInput{NightTheme.gold.opacity(0.10)}}.ignoresSafeArea(edges:.top)}
        .overlay(alignment:.bottom){Rectangle().fill(LinearGradient(colors:[.clear,NightTheme.gold.opacity(waitingForInput ? 0.55 : 0.32),.clear],startPoint:.leading,endPoint:.trailing)).frame(height:1)}
        .accessibilityElement(children:.combine)
    }
}
