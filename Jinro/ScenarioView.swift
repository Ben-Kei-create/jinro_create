import SwiftUI

struct ScenarioView:View {
    let s:Snapshot
    @EnvironmentObject var store:GameStore
    @Environment(\.dismiss) private var dismiss
    @State private var day=2
    @State private var phase="night"
    @State private var roles:[String:String]=[:]
    @State private var living:[String:Bool]=[:]
    @State private var infos:[String:String]=[:]
    @State private var guards:[String:String]=[:]
    var body:some View{NavigationStack{Form{
        Section{Text("GMが以前の状態を入力して始めます。通常の一時切断ではこの機能を使わず、元のセッションに戻ってください。").font(.footnote);Stepper("\(day)日目",value:$day,in:1...30);Picker("時間帯",selection:$phase){Text("朝").tag("morning");Text("議論").tag("day");Text("夜").tag("night")}}
        Section("全員の状態"){ForEach(s.players.filter{!$0.gm}){p in DisclosureGroup(p.name){Picker("役職",selection:Binding(get:{roles[p.id] ?? "villager"},set:{roles[p.id]=$0})){ForEach(Role.allCases){Text($0.title).tag($0.rawValue)}};Toggle("生存",isOn:Binding(get:{living[p.id] ?? true},set:{living[p.id]=$0}));TextField("本人に引き継ぐ占い・霊媒の結果",text:Binding(get:{infos[p.id] ?? ""},set:{infos[p.id]=$0}),axis:.vertical);if roles[p.id]=="knight"{Picker("前夜の護衛先",selection:Binding(get:{guards[p.id] ?? ""},set:{guards[p.id]=$0})){Text("なし").tag("");ForEach(s.players.filter{!$0.gm && $0.id != p.id}){Text($0.name).tag($0.id)}}}}}}
        Section{Text("配役人数・生存者・前夜の護衛先・本人向けの過去結果を確認してください。投票・夜の行動は未入力から始めます。以前の記録は復元されません。").font(.caption);Button("この状態で開始"){let states=s.players.filter{!$0.gm}.map{p->[String:Any] in ["id":p.id,"role":roles[p.id] ?? "villager","alive":living[p.id] ?? true,"info":infos[p.id] ?? "","lastGuard":guards[p.id] ?? ""]};store.startScenario(day:day,phase:phase,players:states);if store.snapshot?.phase != "lobby"{dismiss()}}}
    }.navigationTitle("途中から開始").toolbar{Button("閉じる"){dismiss()}}}.onAppear{var deck:[String]=[];for role in Role.allCases{deck += Array(repeating:role.rawValue,count:s.config.roles[role.rawValue] ?? 0)};for (i,p) in s.players.filter({!$0.gm}).enumerated(){if roles[p.id]==nil{roles[p.id]=deck[i]}}}}
}
