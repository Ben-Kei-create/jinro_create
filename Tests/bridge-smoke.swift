import Foundation
import JavaScriptCore

@main struct BridgeSmoke {
    static func main() throws {
        precondition(ChatRoute.defaultChannel(phase:"night",role:"wolf")=="wolves")
        for role in Role.allCases where role != .wolf {precondition(ChatRoute.defaultChannel(phase:"night",role:role.rawValue)=="public")}
        precondition(ChatRoute.defaultChannel(phase:"day",role:"wolf")=="public")
        // Night suspicion: only a living, non-GM villager on their own device during an unpaused night.
        precondition(ScreenRules.showsNightSuspicion(online:true,phase:"night",role:"villager",alive:true,gm:false,paused:false))
        for role in Role.allCases where role != .villager {precondition(!ScreenRules.showsNightSuspicion(online:true,phase:"night",role:role.rawValue,alive:true,gm:false,paused:false),"\(role) must keep its own UI")}
        precondition(!ScreenRules.showsNightSuspicion(online:false,phase:"night",role:"villager",alive:true,gm:false,paused:false),"Shared device must not show it")
        precondition(!ScreenRules.showsNightSuspicion(online:true,phase:"night",role:"villager",alive:false,gm:false,paused:false),"Dead villagers must not see it")
        precondition(!ScreenRules.showsNightSuspicion(online:true,phase:"night",role:nil,alive:true,gm:true,paused:false),"GM must not see it")
        precondition(!ScreenRules.showsNightSuspicion(online:true,phase:"night",role:"villager",alive:true,gm:false,paused:true))
        for phase in ["lobby","morning","day","vote","defense","ended"] {precondition(!ScreenRules.showsNightSuspicion(online:true,phase:phase,role:"villager",alive:true,gm:false,paused:false))}
        // Tabs: chat only exists with one device per person.
        precondition(ScreenRules.tabs(online:true)==[.board,.chat,.notes,.settings])
        precondition(ScreenRules.tabs(online:false)==[.board,.notes,.settings])
        print("Screen rules: night suspicion visibility, shared-device chat hidden: PASS")
        let context=JSContext()!
        let file=URL(fileURLWithPath:CommandLine.arguments[1])
        context.evaluateScript(try String(contentsOf:file,encoding:.utf8))
        precondition(context.exception==nil,"JavaScriptCore must load shared rules")
        context.evaluateScript("var c=JinroEngine.defaults();var r=JinroEngine.create('OFFLINE','p0','参加者1',c,Date.now());for(var i=1;i<13;i++)JinroEngine.join(r,'p'+i,'参加者'+(i+1),Date.now());JinroEngine.act(r,'p0',{type:'start'},Date.now());")
        precondition(context.exception==nil,"Offline game must start")
        let raw=context.evaluateScript("JSON.stringify(JinroEngine.snapshot(r,'p0'))")!.toString()!
        let snapshot=try JSONDecoder().decode(Snapshot.self,from:Data(raw.utf8))
        precondition(snapshot.players.count==13 && snapshot.phase=="night")
        precondition(snapshot.players.allSatisfy{$0.role==nil})
        precondition(snapshot.myRole != nil)
        let saved=context.evaluateScript("JSON.stringify(r)")!.toString()!
        let restored=JSContext()!
        restored.evaluateScript(try String(contentsOf:file,encoding:.utf8))
        restored.evaluateScript("var r=\(saved)")
        let resumed=restored.evaluateScript("JSON.stringify(JinroEngine.snapshot(r,'p0'))")!.toString()!
        precondition(raw==resumed,"Checkpoint must preserve all state")
        print("JavaScriptCore → Swift Codable → checkpoint restore: PASS")
    }
}
