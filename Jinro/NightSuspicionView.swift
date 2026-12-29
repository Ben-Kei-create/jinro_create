import SwiftUI

/// Shared night target list. Ability roles and villagers use the same layout, so a glance
/// at someone's screen during the night does not reveal whether they hold an ability.
struct NightTargetList:View {
    let players:[Player]
    @Binding var selection:String
    var body:some View {
        VStack(spacing:8){
            ForEach(players){p in
                Button{selection=p.id}label:{
                    HStack(spacing:12){
                        ThemedIcon(name:"player.avatar",size:30).font(.headline).frame(width:34,height:34).background(NightTheme.gold.opacity(selection==p.id ? 0.3 : 0.1),in:Circle())
                        Text(p.name).font(.body).lineLimit(2)
                        Spacer(minLength:4)
                        ThemedIcon(name:selection==p.id ? "checkmark.circle.fill" : "circle").foregroundStyle(selection==p.id ? NightTheme.gold : .secondary)
                    }.padding(.horizontal,12).frame(minHeight:50).contentShape(Rectangle())
                    .background(selection==p.id ? NightTheme.gold.opacity(0.14) : .white.opacity(0.04),in:RoundedRectangle(cornerRadius:12))
                    .overlay(RoundedRectangle(cornerRadius:12).stroke(selection==p.id ? NightTheme.gold.opacity(0.6) : .clear))
                }.buttonStyle(.plain).accessibilityAddTraits(selection==p.id ? .isSelected : [])
            }
        }
    }
}

/// Villager-only, selection-only. No network request, vote, aggregate, persistence, or reveal.
/// `chosen` lives in GameScreen memory and is cleared each night.
struct NightSuspicionView:View {
    let s:Snapshot
    @Binding var chosen:String
    @State private var selected=""
    @State private var confirm=false
    var body:some View {
        Panel{
            Text("気になる人を選ぶ").font(.headline)
            if !chosen.isEmpty {
                Text("選択中：\(s.name(chosen))").font(.title3.bold()).foregroundStyle(NightTheme.gold)
                Button("選び直す"){selected=chosen;chosen=""}.buttonStyle(NightActionButtonStyle(secondary:true))
            }else{
                NightTargetList(players:s.players.filter{!$0.gm && $0.alive && !$0.left && $0.id != s.meID},selection:$selected)
                if !selected.isEmpty{Text("対象：\(s.name(selected))").font(.title3.bold())}
                Button("この相手に決定"){confirm=true}.buttonStyle(NightActionButtonStyle()).disabled(selected.isEmpty)
            }
            NightLabel("この画面の中だけの選択です。送信・集計・公開はされず、保存もしません。",systemImage:"lock").font(.caption).foregroundStyle(.secondary)
        }
        .confirmationDialog("\(s.name(selected))を対象にしますか？",isPresented:$confirm,titleVisibility:.visible){Button("確定する"){chosen=selected;selected=""};Button("キャンセル",role:.cancel){}}
    }
}
