import Foundation
import SwiftUI

enum Role: String, CaseIterable, Codable, Identifiable {
    case villager, wolf, knight, seer, medium, madman
    var id: String { rawValue }
    var title: String { switch self { case .villager: "村人"; case .wolf: "人狼"; case .knight: "騎士"; case .seer: "占い師"; case .medium: "霊媒師"; case .madman: "狂人" } }
    var symbol: String { switch self { case .villager: "leaf"; case .wolf: "pawprint.fill"; case .knight: "shield.lefthalf.filled"; case .seer: "eye"; case .medium: "flame"; case .madman: "theatermasks" } }
    var team: String { self == .wolf || self == .madman ? "人狼陣営" : "村人陣営" }
    var color: Color { self == .wolf || self == .madman ? Color(red:0.85,green:0.34,blue:0.36) : Color(red:0.78,green:0.72,blue:0.53) }
    var detail: String { switch self {
    case .villager: "会話と投票で人狼を見つける。"
    case .wolf: "夜に人間を襲撃する。人狼同士は仲間が分かる。"
    case .knight: "夜に1人を襲撃から守る。自分は守れない。"
    case .seer: "夜に1人を占い、人狼か人間かを知る。狂人は人間と出る。"
    case .medium: "処刑された人が人狼か人間かを知る。狂人は人間と出る。"
    case .madman: "能力はないが、人狼陣営の勝利を目指す。人狼の正体は分からない。"
    } }
}
struct GameConfig: Codable, Equatable {
    var count = 13
    var roles: [String:Int] = ["villager":6,"wolf":3,"knight":1,"seer":1,"medium":1,"madman":1]
    var gm = false
    var daySeconds = 540
    var minDaySeconds = 180
    var shortenDay = true
    var nightSeconds = 180
    var voteSeconds = 90
    var defenseSeconds = 5
    var firstAttack = false
    var firstSeer = true
    var repeatGuard = false
    var voteOrder = false
    var speakOrder = false
    var total: Int { roles.values.reduce(0,+) }
    mutating func preset(_ n: Int) {
        count=n
        roles=n == 9 ? ["villager":3,"wolf":2,"knight":1,"seer":1,"medium":1,"madman":1] : ["villager":6,"wolf":3,"knight":1,"seer":1,"medium":1,"madman":1]
    }
}
struct Player: Codable, Identifiable {
    let id: String; let name: String; let gm: Bool; let alive: Bool; let left: Bool; let connected: Bool; let role: String?
}
struct Message: Codable, Identifiable {
    let id: String; let sender: String; let senderName: String; let text: String; let channel: String; let to: String?; let time: Double
}
struct GameEvent: Codable, Identifiable { let id: String; let text: String; let time: Double }
struct Snapshot: Codable {
    let serverNow: Double
    let revision: Int
    let code: String; let ownerID: String; let meID: String; let config: GameConfig
    let phase: String; let day: Int; let deadline: Double?; let paused: Bool; let pauseReason: String; let remaining: Double?
    let winner: String?; let lastVictim: String?; let players: [Player]; let myRole: String?; let infos: [String]; let wolfNames: [String]
    let messages: [Message]; let log: [GameEvent]; let candidates: [String]; let runoff: Int; let speakers: [String]; let order: [String]
    let readyIDs:[String]?
    let nextVoter: String?
    let nightReady: Bool?
    let pendingNightNames: [String]
    let voted: Bool; let acted: Bool; let canAct: Bool; let canVote: Bool; let targets: [String]; let submittedVotes: Int; let neededVotes: Int; let closed: Bool
    var me: Player? { players.first { $0.id == meID } }
    var isOwner: Bool { ownerID == meID }
    var phaseTitle: String {
        switch phase { case "lobby": "参加者を待っています"; case "night": day == 0 ? "最初の夜" : "第\(day)夜"; case "morning": "\(day)日目・朝"; case "day": "\(day)日目・議論"; case "vote": "\(day)日目・\(candidates.isEmpty ? "投票" : "決選投票")"; case "defense": "\(day)日目・最終弁明"; default: "ゲーム終了" }
    }
    func name(_ id: String) -> String { players.first{$0.id == id}?.name ?? "不明" }
}
struct APIEnvelope: Codable { var code: String?; var token: String?; var snapshot: Snapshot?; var closed: Bool?; var error: String? }
struct Connection: Codable { var base: String; var code: String; var token: String }
/// Player-authored notes only. Never populated from secret role data.
struct NoteEntry: Codable {
    var claim="未設定"
    var suspicion="未設定"
    var reason=""
    var roleGuess="未設定"
    var judgment="未設定"
    var judgmentSource=""
    var voteIntent="未設定"
    init() {}
    mutating func migrateSourceToComment(){
        guard !judgmentSource.isEmpty else{return}
        reason += (reason.isEmpty ? "" : "\n")+"判定の出典："+judgmentSource
        judgmentSource=""
    }
    enum CodingKeys:String,CodingKey {case claim,suspicion,reason,roleGuess,judgment,judgmentSource,voteIntent}
    init(from decoder:Decoder)throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        claim=try c.decodeIfPresent(String.self,forKey:.claim) ?? "未設定"
        suspicion=try c.decodeIfPresent(String.self,forKey:.suspicion) ?? "未設定"
        reason=try c.decodeIfPresent(String.self,forKey:.reason) ?? ""
        roleGuess=try c.decodeIfPresent(String.self,forKey:.roleGuess) ?? "未設定"
        judgment=try c.decodeIfPresent(String.self,forKey:.judgment) ?? "未設定"
        judgmentSource=try c.decodeIfPresent(String.self,forKey:.judgmentSource) ?? ""
        voteIntent=try c.decodeIfPresent(String.self,forKey:.voteIntent) ?? "未設定"
    }
}

// Channel routing is UI convenience; the server independently enforces access.
enum ChatRoute {
    static func defaultChannel(phase:String,role:String?)->String {
        phase=="night" && role=="wolf" ? "wolves" : "public"
    }
}

/// Display rules for screens whose visibility depends on mode and role.
/// Pure functions so that the conditions can be verified without UI.
enum ScreenRules {
    /// Suspicion picking is only for living villagers on their own device during an active night.
    /// The choice stays in view memory: never sent, aggregated, persisted, or revealed.
    static func showsNightSuspicion(online:Bool,phase:String,role:String?,alive:Bool,gm:Bool,paused:Bool)->Bool {
        online && phase=="night" && role=="villager" && alive && !gm && !paused
    }
    /// Chat is unavailable on a shared single device, so the tab is not shown there.
    static func tabs(online:Bool)->[GameTab] {
        online ? GameTab.allCases : GameTab.allCases.filter{$0 != .chat}
    }
}

enum GameTab:Int,CaseIterable,Identifiable {
    case board, chat, notes, settings
    var id:Int {rawValue}
    var title:String {switch self{case .board:"進行";case .chat:"チャット";case .notes:"メモ";case .settings:"設定"}}
    var symbol:String {switch self{case .board:"hourglass";case .chat:"bubble.left.and.text.bubble.right";case .notes:"book.closed";case .settings:"gearshape"}}
    var selectedSymbol:String {switch self{case .board:"hourglass.tophalf.filled";case .chat:"bubble.left.and.text.bubble.right.fill";case .notes:"book.closed.fill";case .settings:"gearshape.fill"}}
}

struct TimeNotice:Identifiable {
    let id=UUID()
    let minutes:Int
    let expiresAt:Date
}
/// Detect each threshold once per phase, without replaying old cues on every tick.
struct ClockCueTracker {
    private var phase=""
    private var previous:Int?
    private var shown:Set<Int>=[]
    mutating func cue(key:String,seconds:Int,paused:Bool)->Int? {
        if key != phase {phase=key;previous=nil;shown=[]}
        guard !paused,seconds>0 else{return nil}
        defer{previous=seconds}
        // Crossing a threshold can also occur after a delayed timer / reconnect.
        let crossed=[180,60].filter{limit in !shown.contains(limit) && seconds<=limit && (previous.map{$0>limit} ?? (seconds==limit))}
        guard let limit=crossed.last else{return nil}
        for t in [180,60] where seconds<=t {shown.insert(t)}
        return limit/60
    }
}
