import Foundation
@main struct ClockCuesSmoke {
    static func main(){
        var cues=ClockCueTracker()
        precondition(cues.cue(key:"day1",seconds:540,paused:false)==nil)
        precondition(cues.cue(key:"day1",seconds:181,paused:false)==nil)
        precondition(cues.cue(key:"day1",seconds:180,paused:false)==3)
        precondition(cues.cue(key:"day1",seconds:180,paused:false)==nil)
        precondition(cues.cue(key:"day1",seconds:60,paused:true)==nil)
        precondition(cues.cue(key:"day1",seconds:179,paused:false)==nil)
        precondition(cues.cue(key:"day1",seconds:59,paused:false)==1)
        precondition(cues.cue(key:"day1",seconds:58,paused:false)==nil)
        precondition(cues.cue(key:"day1",seconds:0,paused:false)==nil)
        precondition(cues.cue(key:"night1",seconds:180,paused:false)==3)
        precondition(cues.cue(key:"day2",seconds:40,paused:false)==nil)
        precondition(cues.cue(key:"day3",seconds:600,paused:false)==nil)
        precondition(cues.cue(key:"day3",seconds:30,paused:false)==1)
        print("Clock cues: thresholds, pause, skipped ticks, no duplicate, phase reset, no old cue on restore: PASS")
    }
}
