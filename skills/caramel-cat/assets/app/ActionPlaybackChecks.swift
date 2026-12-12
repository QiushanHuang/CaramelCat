import Foundation

/// Exercise the shared local clock without a window, preferences, or display link.
func checkActionPlayback() {
    // Ordered as in Library: biscuit, minuet, photo, ink, plush.
    let repeating: [(Pose, [Int], Double, Double)] = [
        (.wave,  [12,4,1,4,4], 0.814, 1.13),
        (.knead, [12,6,1,6,4], 0.816, 1.05),
        (.groom, [12,4,1,5,5], 0.920, 1.30),
        (.beg,   [6,6,1,6,5],  1.55,  1.55),
        (.focus, [4,6,1,6,4],  1.55,  1.55),
        (.sad,   [4,8,1,8,4],  1.80,  1.80)
    ]
    let speeds = (5...40).map { Double($0) / 20 }
    for skin in 0...4 {
        for (pose, counts, pixel, other) in repeating {
            let count = counts[skin]
            let standard = ActionPlayback(pose: pose, skin: skin)
            let cycle = skin == 0 ? pixel : other
            precondition(standard.cycle == cycle)
            precondition(standard.duration == cycle * (pose == .knead || pose == .groom ? 2 : 1))
            precondition(ActionPlayback(pose: pose, skin: skin, repetitions: 0).duration == cycle)
            let action = ActionPlayback(pose: pose, skin: skin, repetitions: 9)
            precondition(action.duration == cycle * 8)
            precondition(action.lift(at: cycle / 2, count: count, width: 144, clearance: 90) == 0)
            let last = pose == .sad && count == 4 ? 0 : count - 1
            for speed in speeds {
                let wallCycle = cycle / speed
                for round in 0..<8 {
                    let start = wallCycle * Double(round)
                    precondition(action.frame(at: start * speed, count: count) == 0)
                    let middle = action.frame(at: (start + wallCycle / 2) * speed, count: count)
                    precondition(middle == action.frame(at: cycle / 2, count: count))
                    precondition(action.frame(at: (start + wallCycle * 0.999) * speed, count: count) == last)
                }
                precondition(action.frame(at: 8 * wallCycle * speed, count: count) == last)
            }
        }

        let nap = ActionPlayback(pose: .sleep, skin: skin, repetitions: 8)
        let n = skin == 2 ? 1 : 4
        precondition(nap.duration == 0.8 * Double(n))
        for step in 0...40 {
            precondition(nap.frame(at: Double(step) * 0.8, count: n) == step % n)
        }
        let jump = ActionPlayback(pose: .jump, skin: skin, repetitions: 8)
        let count = [12,5,1,5,4][skin]
        precondition(jump.duration == (skin == 0 ? 0.81 : 0.78))
        for speed in speeds {
            var peak: CGFloat = 0
            for sample in 0...240 {
                let age = jump.duration / speed * Double(sample) / 240 * speed
                let index = jump.frame(at: age, count: count)
                let lift = jump.lift(at: age, count: count, width: 144, clearance: 37)
                precondition((0..<count).contains(index) && (0...37).contains(lift))
                let contact = skin == 0 ? !(3...8).contains(index) : count > 1 && (index == 0 || index == count - 1)
                if contact || sample == 0 || sample == 240 { precondition(lift == 0) }
                peak = max(peak, lift)
            }
            precondition(peak > 0)
        }
        precondition(jump.lift(at: jump.cycle / 2, count: count, width: 144, clearance: 0) == 0)
        if skin == 2 {
            let lift = jump.lift(at: jump.cycle / 2, count: 1, width: 144, clearance: 144)
            precondition(abs(lift - 144 * 0.54) < 1e-8)
        }
    }
    let idle = ActionPlayback(pose: .idle, skin: 0, repetitions: 8)
    precondition(idle.duration == 3.75)
    for start in [0.0, 3.75, 75] {
        precondition(idle.frame(at: start, count: 12) == 0)
        precondition(idle.frame(at: start + 1.41, count: 12) == 1)
        precondition(idle.frame(at: start + 1.41, count: 4) == 0)
        precondition(idle.frame(at: start + 3.55, count: 12) == 11)
        precondition(idle.frame(at: start + 3.55, count: 4) == 3)
    }
    let sad = ActionPlayback(pose: .sad, skin: 0)
    precondition((0..<9).map { sad.frame(at: Double($0) * 0.2, count: 4) } == [0,1,2,3,3,3,2,1,0])
    print("PASS: action timing, 5 timing profiles, \(speeds.count) speeds, 8 rounds, jump contact, both blinks")
}
