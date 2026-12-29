import SwiftUI

/// Original illustration assets, grouped by meaning. Native action/state marks stay native.
enum IconCatalog {
    static func asset(for symbol:String)->String? {
        if symbol=="player.avatar"{return "IconPlayer"}
        if symbol.hasPrefix("lock"){return "IconLock"}
        if symbol.hasPrefix("person.badge"){return "IconGM"}
        if symbol.hasPrefix("person.wave") || symbol.hasPrefix("mic") || symbol=="list.number"{return "IconSpeech"}
        if symbol.hasPrefix("person"){return "IconPeople"}
        if symbol.hasPrefix("bubble"){return "TabChat"}
        if symbol.hasPrefix("book") || symbol.hasPrefix("pencil") || symbol=="square.and.pencil"{return "TabNotes"}
        if symbol.hasPrefix("gearshape") || symbol.hasPrefix("slider"){return "TabSettings"}
        if symbol.hasPrefix("moon"){return "IconNight"}
        if symbol.hasPrefix("sun"){return "IconDay"}
        if symbol.hasPrefix("hourglass") || symbol=="clock" || symbol=="clock.fill" || symbol.hasPrefix("play.circle") || symbol.hasPrefix("pause.circle"){return "TabProgress"}
        if symbol.hasPrefix("pawprint"){return "RoleWolf"}
        if symbol=="leaf"{return "RoleVillager"}
        if symbol.hasPrefix("shield"){return "RoleKnight"}
        if symbol=="eye" || symbol=="eye.fill"{return "RoleSeer"}
        if symbol.hasPrefix("flame"){return "RoleMedium"}
        if symbol.hasPrefix("theatermasks"){return "RoleMadman"}
        if symbol.hasPrefix("checkmark.seal"){return "IconVote"}
        if symbol.hasPrefix("scroll"){return "IconRecord"}
        if symbol.hasPrefix("speaker"){return "IconSound"}
        if symbol.hasPrefix("square.stack") || symbol=="sparkles"{return "IconDeck"}
        if symbol.hasPrefix("flag"){return "IconFinish"}
        if symbol=="iphone" || symbol.hasPrefix("antenna") || symbol.hasPrefix("hand.raised"){return "IconDevice"}
        if symbol=="rectangle.bottomthird.inset.filled"{return "IconNotice"}
        return nil
    }
}
struct ThemedIcon:View {
    let name:String
    var size:CGFloat=22
    var body:some View {
        Group {
            if let asset=IconCatalog.asset(for:name){
                Image(asset).renderingMode(.original).resizable().scaledToFit().frame(width:size,height:size)
            }else{
                // Only standard controls, checks, warnings and direction marks use system symbols.
                Image(systemName:name)
            }
        }.accessibilityHidden(true)
    }
}
struct NightLabel:View {
    let title:String
    let symbol:String
    init(_ title:String,systemImage:String){self.title=title;self.symbol=systemImage}
    var body:some View {Label{Text(title)}icon:{ThemedIcon(name:symbol)}}
}
