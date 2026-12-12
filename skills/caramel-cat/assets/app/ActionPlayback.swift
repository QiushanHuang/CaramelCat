import Foundation

/// All times are local seconds. The caller applies the speed once, before sampling.
struct ActionPlayback {
    let pose: Pose
    let skin: Int
    let repetitions: Int

    private static let blink: [Double] = [1410,640,440,55,80,55,110,130,170,210,200,250]
    private static let sleepStep = 0.8
    private static let epsilon = 1e-10

    private var timings: [Double]? {
        guard skin == 0 else { return nil }
        if let life=pose.lifeTiming { return life }
        switch pose {
        case .wave: return Timeline.wave
        case .groom: return Timeline.groom
        case .knead: return Timeline.knead
        case .jump: return Timeline.jump
        case .idle: return Self.blink
        default: return nil
        }
    }

    var cycle: Double {
        if let timings { return timings.reduce(0, +) / 1000 }
        switch pose {
        case .idle: return 3.75
        case .sleep: return Self.sleepStep * (skin == 2 ? 1 : 4)
        case .groom: return 1.30
        case .knead: return 1.05
        case .wave: return 1.13
        case .jump: return 0.78
        case .sad: return 1.80
        case .beg, .focus: return 1.55
        default: return 1.2 // Driven separately by stride and gaze.
        }
    }

    private var rounds: Int {
        pose.allowsRepeats ? min(8, max(1, repetitions)) : 1
    }

    var duration: Double { cycle * Double(rounds) }

    func frame(at age: Double, count: Int) -> Int {
        guard count > 1, age.isFinite else { return 0 }
        let period = pose == .sleep ? Self.sleepStep * Double(count) : cycle
        let time: Double
        if pose != .idle && !pose.isBed && age >= period * Double(rounds) - Self.epsilon {
            time = period
        } else {
            let t = max(0, age).truncatingRemainder(dividingBy: period)
            // Exact multiples can round to just below a turn after speed conversion.
            time = period - t < Self.epsilon ? 0 : t
        }
        if let timings, timings.count == count {
            return Timeline.frame(timings, time: time)
        }
        func slot(_ phase: Double, _ size: Int) -> Int {
            min(size - 1, Int(phase * Double(size) + Self.epsilon))
        }
        switch pose {
        case .idle: return slot(max(0, time - 2.92) / 0.83, count)
        case .sad where count == 4: return [0,1,2,3,3,3,2,1,0][slot(time / period, 9)]
        default: return slot(time / period, count)
        }
    }

    func lift(at age: Double, count: Int, width: CGFloat, clearance: CGFloat) -> CGFloat {
        guard pose == .jump, age > 0, age < cycle - Self.epsilon,
              count > 0, width > 0, clearance > 0 else { return 0 }
        let index = frame(at: age, count: count)
        if skin == 0 && count == Timeline.jump.count {
            return Timeline.leap(time: age, frame: index, width: width, clearance: clearance)
        }
        // A single photograph uses the full arc. Other styles reserve both contact frames.
        guard count == 1 || (index > 0 && index < count - 1) else { return 0 }
        let phase = age / cycle
        let flight = count == 1 ? phase : (phase * Double(count) - 1) / Double(count - 2)
        let height = width * (skin == 1 || skin == 3 ? 0.32 : 0.54)
        return min(clearance, height * Timeline.arc(flight))
    }
}

extension ActionPlayback {
    init(pose: Pose, skin: Int) {
        self.init(pose: pose, skin: skin, repetitions: pose.initialRepeats)
    }
}
