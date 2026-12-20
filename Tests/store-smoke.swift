import Foundation

@main struct StoreSmoke {
    @MainActor static func main() throws {
        let base=FileManager.default.temporaryDirectory.appendingPathComponent("jinro-store-"+UUID().uuidString,isDirectory:true)
        defer{try? FileManager.default.removeItem(at:base)}
        let checkpoint=base.appendingPathComponent("offline-session.json")
        let engine=URL(fileURLWithPath:CommandLine.arguments[1])
        let service="jinro.test."+UUID().uuidString
        let store=GameStore(engineURL:engine,checkpointURL:checkpoint,sessionService:service,loadSaved:false)
        store.createLocal(config:GameConfig(),names:(1...13).map{"参加者\($0)"})
        precondition(store.error==nil,store.error ?? "")
        precondition(store.snapshot?.players.count==13)
        store.control("start")
        precondition(store.snapshot?.phase=="night")
        let ownerRole=store.snapshot!.myRole
        let seer=store.snapshot!.players.first{store.localView(for:$0.id)?.myRole=="seer"}!
        let madman=store.snapshot!.players.first{store.localView(for:$0.id)?.myRole=="madman"}!
        store.send("night",target:madman.id,as:seer.id)
        precondition(store.localView(for:seer.id)!.infos.last!.hasSuffix("人間"))
        let code=store.snapshot!.code
        precondition(FileManager.default.fileExists(atPath:checkpoint.path))
        let attrs=try FileManager.default.attributesOfItem(atPath:checkpoint.path)
        precondition((attrs[.posixPermissions] as? NSNumber)?.intValue==0o600)
        let restored=GameStore(engineURL:engine,checkpointURL:checkpoint,sessionService:service)
        precondition(restored.snapshot?.code==code)
        precondition(restored.snapshot?.myRole==ownerRole)
        precondition(restored.snapshot?.phase=="night")
        precondition(restored.localView(for:seer.id)?.infos==store.localView(for:seer.id)?.infos)
        restored.control("pause");precondition(restored.snapshot!.paused)
        restored.control("resume");precondition(!restored.snapshot!.paused)
        restored.clear();precondition(!FileManager.default.fileExists(atPath:checkpoint.path))
        print("GameStore: local creation, private seer result, protected save, relaunch, pause/resume, clear: PASS")
    }
}
