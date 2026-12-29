import Foundation

@main struct NotesSmoke {
    static func main() throws {
        // Existing saved notes must survive addition of the structured fields.
        let legacy=Data(#"{"p1":{"claim":"占い師","suspicion":"人狼寄り","reason":"発言の根拠"}}"#.utf8)
        var rows=try JSONDecoder().decode([String:NoteEntry].self,from:legacy)
        precondition(rows["p1"]!.claim=="占い師")
        precondition(rows["p1"]!.suspicion=="人狼寄り")
        precondition(rows["p1"]!.reason=="発言の根拠")
        precondition(rows["p1"]!.roleGuess=="未設定")
        rows["p1"]!.roleGuess="狂人"
        rows["p1"]!.judgment="判定が割れた"
        rows["p1"]!.judgmentSource="2日目、参加者2は人間・参加者3は人狼と発言"
        rows["p1"]!.voteIntent="候補"
        let restored=try JSONDecoder().decode([String:NoteEntry].self,from:JSONEncoder().encode(rows))
        precondition(restored["p1"]!.reason=="発言の根拠")
        precondition(restored["p1"]!.roleGuess=="狂人")
        precondition(restored["p1"]!.judgment=="判定が割れた")
        precondition(restored["p1"]!.judgmentSource==rows["p1"]!.judgmentSource)
        precondition(restored["p1"]!.voteIntent=="候補")
        precondition(restored["other"]==nil)
        var migrated=restored["p1"]!
        migrated.migrateSourceToComment()
        precondition(migrated.reason.contains("発言の根拠"))
        precondition(migrated.reason.contains("2日目"))
        precondition(migrated.judgmentSource.isEmpty)
        let before=migrated.reason;migrated.migrateSourceToComment();precondition(migrated.reason==before)
        print("Notes: legacy migration, structured fields, comments, separate participant records: PASS")
    }
}
