import Foundation
@main struct ClientSmoke {
    @MainActor static func wait(_ s:GameStore) async throws {
        for _ in 0..<150 {if !s.busy{return};try await Task.sleep(for:.milliseconds(100))}
        fatalError("API operation timed out")
    }
    @MainActor static func main() async throws {
        let engine=URL(fileURLWithPath:CommandLine.arguments[1]),base=CommandLine.arguments[2]
        var stores:[GameStore]=[]
        let owner=GameStore(engineURL:engine,sessionService:"jinro.test."+UUID().uuidString,loadSaved:false,saveSessions:false)
        let previousBase=owner.apiBase
        defer{owner.apiBase=previousBase}
        owner.apiBase=base
        var config=GameConfig();config.count=5;config.roles=["villager":2,"wolf":1,"seer":1,"knight":0,"medium":0,"madman":1]
        owner.createRemote(config:config,name:"主催");try await wait(owner)
        precondition(owner.snapshot != nil,owner.error ?? "No room")
        stores.append(owner)
        let code=owner.snapshot!.code
        for i in 1...4 {let guest=GameStore(engineURL:engine,sessionService:"jinro.test."+UUID().uuidString,loadSaved:false,saveSessions:false);guest.apiBase=base;guest.joinRemote(code:code,name:"参加者\(i)");try await wait(guest);precondition(guest.snapshot != nil,guest.error ?? "No guest");stores.append(guest)}
        stores[1].send("chat",text:"全体メッセージ",channel:"public");try await wait(stores[1]);owner.reconnect();try await wait(owner);precondition(owner.snapshot!.messages.last?.text=="全体メッセージ")
        owner.control("start");try await wait(owner)
        for s in stores {s.reconnect();try await wait(s);precondition(s.snapshot!.phase=="night");precondition(s.snapshot!.players.allSatisfy{$0.role==nil})}
        stores[1].send("ready");try await wait(stores[1])
        owner.reconnect();try await wait(owner)
        precondition(owner.snapshot!.readyIDs?.contains(stores[1].snapshot!.meID)==true)
        stores[1].send("unready");try await wait(stores[1])
        precondition(stores[1].snapshot!.readyIDs?.isEmpty==true)
        let seer=stores.first{$0.snapshot?.myRole=="seer"}!,madman=stores.first{$0.snapshot?.myRole=="madman"}!,wolf=stores.first{$0.snapshot?.myRole=="wolf"}!
        seer.send("night",target:madman.snapshot!.meID);try await wait(seer);precondition(seer.snapshot!.infos.last?.hasSuffix("人間")==true)
        wolf.send("chat",text:"人狼だけの会議",channel:"wolves");try await wait(wolf)
        for s in stores where s.snapshot!.myRole != "wolf" {s.reconnect();try await wait(s);precondition(!s.snapshot!.messages.contains{$0.channel=="wolves"})}
        owner.control("close");try await wait(owner)
        stores[1].reconnect();try await wait(stores[1]);precondition(stores[1].snapshot==nil,"Closed sessions must return to home")
        print("Swift URLSession + API: create/join/chat/private roles/seer/wolf-only chat/session end: PASS")
    }
}
