import SwiftUI

private struct GameTimeAnnouncement:ViewModifier {
    @EnvironmentObject var store:GameStore
    @Environment(\.scenePhase) private var phase
    func body(content:Content)->some View {
        content.overlay {
            if phase == .active,let cue=store.timeNotice,cue.expiresAt>store.now {
                ZStack{
                    NightTheme.background.ignoresSafeArea()
                    VStack(spacing:22){
                        ThemedIcon(name:"hourglass",size:78)
                        Text("残り").font(NightType.heading(.title2))
                        Text("\(cue.minutes)分").font(NightType.display(84)).foregroundStyle(NightTheme.gold)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                }
                .accessibilityElement(children:.combine).accessibilityAddTraits(.updatesFrequently)
                .transition(.opacity).zIndex(1000)
            }
        }
    }
}
extension View {
    func gameTimeAnnouncement()->some View {modifier(GameTimeAnnouncement())}
}

/// A dedicated phase screen. Public information only, identical for every role.
struct PhaseInstructionScreen:View {
    let s:Snapshot
    let online:Bool
    let next:Player?
    let roundComplete:Bool
    let open:()->Void
    let close:()->Void
    private var title:String {
        switch s.phase {
        case "night":s.day==0 ? "最初の夜" : "第\(s.day)夜"
        case "morning":"\(s.day)日目・朝"
        case "day":"\(s.day)日目・議論"
        case "vote":s.runoff>0 ? "決選投票" : "投票"
        case "defense":"最後の弁明"
        default:"ゲーム終了"
        }
    }
    private var instruction:String {
        switch s.phase {
        case "night": online ? "自分の夜の画面を開く" : roundComplete ? "全員の確認が終わりました" : "この方に端末を渡す"
        case "morning":s.lastVictim.map{s.name($0)+"が襲撃されました"} ?? "犠牲者はいません"
        case "day":"全員で話し合う"
        case "vote": online ? "投票先を選ぶ" : roundComplete ? "投票の集計を待つ" : "この方に端末を渡す"
        case "defense":"候補者が順番に弁明する"
        default:s.winner.map{$0+"の勝利"} ?? "ゲームが終了しました"
        }
    }
    private var takesTurn:Bool {s.phase=="night" || s.phase=="vote"}
    var body:some View {
        ZStack{
            SceneBackground(phase:s.phase,kind:.hall,dim:0.66).ignoresSafeArea()
            ScrollView{
                VStack(spacing:28){
                    ThemedIcon(name:s.phase=="night" ? "moon.stars" : s.phase=="vote" ? "checkmark.seal.fill" : "sun.horizon",size:76)
                    Text(title).font(NightType.display(36)).tracking(2)
                    Text(instruction).font(NightType.heading(.title3)).multilineTextAlignment(.center)
                    if takesTurn && !online,let next,!roundComplete {
                        Text(next.name).font(NightType.heading(.largeTitle,strong:true)).foregroundStyle(NightTheme.gold)
                        Text("名前の本人だけが、周囲に画面を見せずに操作してください。")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button(next.name+"さんの確認へ",action:open)
                            .buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule).controlSize(.large)
                    }else if takesTurn && online {
                        Text(s.me?.name ?? "").font(NightType.heading(.title2,strong:true)).foregroundStyle(NightTheme.gold)
                        Button(s.phase=="night" ? "夜の画面を開く" : "投票画面を開く",action:open)
                            .buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule).controlSize(.large)
                    }else{
                        if s.phase=="defense" {ForEach(s.candidates,id:\.self){id in Text(s.name(id)+"  \(s.config.defenseSeconds)秒").foregroundStyle(NightTheme.gold)}}
                        Button(s.phase=="day" ? "議論を始める" : "進行画面へ",action:close)
                            .buttonStyle(NightActionButtonStyle()).buttonBorderShape(.capsule).controlSize(.large)
                    }
                    if takesTurn {
                        Button(online ? "いったん戻る" : "順番を選び直す",action:close).buttonStyle(NightActionButtonStyle(secondary:true))
                    }
                }.padding(28).frame(maxWidth:600).frame(maxWidth:.infinity,minHeight:500)
            }.defaultScrollAnchor(.center)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}

struct SessionWaitingRoom:View {
    let s:Snapshot
    @EnvironmentObject var store:GameStore
    @Environment(\.dismiss) private var dismiss
    private var participants:[Player]{s.players.filter{!$0.gm && !$0.left}}
    private var eligible:[Player]{participants.filter(\.alive)}
    private var ready:[String]{s.readyIDs ?? []}
    private var mine:Bool{ready.contains(s.meID)}
    var body:some View {
        NavigationStack{
            ScrollView{
                VStack(alignment:.leading,spacing:18){
                    PhaseBanner(s:s)
                    HStack{
                        Text("完了 \(eligible.filter{ready.contains($0.id)}.count) / \(eligible.count)人")
                            .font(NightType.heading(.title2)).foregroundStyle(NightTheme.gold)
                        Spacer()
                    }
                    if s.me?.alive==true && s.me?.gm != true && !["lobby","ended"].contains(s.phase){
                        Button{store.send(mine ? "unready" : "ready")}label:{
                            Text(mine ? "操作中に戻す" : "このフェーズの操作を終えた").frame(maxWidth:.infinity)
                        }.buttonStyle(NightActionButtonStyle()).controlSize(.large).disabled(s.paused||store.busy||s.readyIDs==nil)
                    }
                    VStack(spacing:0){
                        ForEach(participants){p in
                            HStack(spacing:12){
                                ThemedIcon(name:"player.avatar",size:32)
                                VStack(alignment:.leading,spacing:4){
                                    Text(p.name).font(.headline)
                                    Text(p.connected ? "接続中" : "一時切断").font(.caption).foregroundStyle(p.connected ? .secondary : NightTheme.red)
                                }
                                Spacer()
                                Text(!p.alive ? "見学" : ready.contains(p.id) ? "完了" : "操作中")
                                    .font(.subheadline.weight(.medium)).foregroundStyle(ready.contains(p.id) ? NightTheme.gold : .secondary)
                            }.padding(14)
                            if p.id != participants.last?.id{Divider().opacity(0.3)}
                        }
                    }.background(NightTheme.panel.opacity(0.85),in:RoundedRectangle(cornerRadius:16))
                    Text("操作を終えたら完了を押してください。夜の能力や投票の内容は表示しません。")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("完了の報告だけではフェーズは進みません。必要な行動・投票と時間に従って進行します。")
                        .font(.caption).foregroundStyle(.secondary)
                    if s.readyIDs==nil {Text("待機室を使うにはサーバーの更新が必要です。").foregroundStyle(NightTheme.gold)}
                }.padding(16).frame(maxWidth:650).frame(maxWidth:.infinity)
            }.background{SceneBackground(phase:s.phase,kind:.hall,dim:0.68)}
                .navigationTitle("待機室").navigationBarTitleDisplayModeCompat()
                .toolbar{Button("戻る"){dismiss()}}
        }.preferredColorScheme(.dark)
    }
}
