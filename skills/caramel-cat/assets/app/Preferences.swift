import AppKit

extension Pose {
    static let tunable: [Pose] = [.knead, .groom, .wave, .jump, .beg, .focus, .sad, .idle, .sleep] + Pose.extra
    static let automatic: [Pose] = [.knead, .groom, .wave, .beg, .focus, .sleep, .jump, .sad] + Pose.extra
    var allowsRepeats: Bool { (isNew && !isBed) || [.knead, .groom, .wave, .beg, .focus, .sad].contains(self) }
    var initialRepeats: Int { isMeal ? 3 : self == .groom || self == .knead ? 2 : 1 }
    var shortName: String {
        switch self {
        case .wave: return "挥爪"
        case .jump: return "扑跳"
        case .sad: return "趴下"
        case .idle: return "眨眼"
        default: return title
        }
    }
}

struct MotionSettings: Equatable {
    private static let key = "Caramel.motionSettings.v1"
    static let speeds = 0.25...2.0
    static let counts = 1...8
    private var speedsByName: [String: Double] = [:]
    private var repeatsByName: [String: Int] = [:]
    var automatic: Set<Pose> = [.knead,.groom,.wave,.beg,.focus,.sleep,.tailRaise,.tailSway,.waterUpOpen,.foodFlat,.curl,.loaf,.stretch]
    var lower = 14
    var upper = 32
    var autoSleep = 12
    var pace = 1.0

    func rate(_ p: Pose) -> Double { speedsByName[p.rawValue] ?? 1 }
    func count(_ p: Pose) -> Int { repeatsByName[p.rawValue] ?? p.initialRepeats }
    var choices: [Pose] { Pose.automatic.filter { automatic.contains($0) } }

    mutating func setRate(_ v: Double, for p: Pose) {
        guard Pose.tunable.contains(p), v.isFinite else { return }
        let k = min(2.0, max(0.25, (v*20).rounded()/20))
        speedsByName[p.rawValue] = k == 1 ? nil : k
    }
    mutating func setCount(_ v: Int, for p: Pose) {
        guard p.allowsRepeats else { return }
        let n = min(8, max(1, v))
        repeatsByName[p.rawValue] = n == p.initialRepeats ? nil : n
    }
    mutating func reset(_ p: Pose) {
        setRate(1, for:p)
        setCount(p.initialRepeats, for:p)
        if p.isBed { autoSleep = 12 }
    }
    mutating func resetActions() {
        speedsByName = [:]; repeatsByName = [:]; autoSleep = 12
    }
    func save(to defaults: UserDefaults) {
        let values: [String: Any] = [
            "rates":speedsByName, "repeats":repeatsByName,
            "automatic":choices.map(\.rawValue), "lower":lower, "upper":upper,
            "autoSleep":autoSleep, "pace":pace
        ]
        defaults.set(values, forKey:Self.key)
    }
    static func read(from defaults: UserDefaults) -> MotionSettings {
        var s = Self()
        guard let d=defaults.dictionary(forKey:key) else { return s }
        for (k,v) in d["rates"] as? [String:NSNumber] ?? [:] {
            if let p=Pose(rawValue:k) {s.setRate(v.doubleValue,for:p)}
        }
        for (k,v) in d["repeats"] as? [String:NSNumber] ?? [:] {
            if let p=Pose(rawValue:k) {s.setCount(v.intValue,for:p)}
        }
        if let ids=d["automatic"] as? [String] {
            s.automatic = Set(ids.compactMap(Pose.init(rawValue:))).intersection(Pose.automatic)
        }
        if let value=d["lower"] as? Int { s.lower=min(600,max(5,value)) }
        if let value=d["upper"] as? Int { s.upper=min(600,max(5,value)) }
        s.upper=max(s.lower,s.upper)
        if let value=d["autoSleep"] as? Int { s.autoSleep=min(90,max(3,value)) }
        if let value=d["pace"] as? Double, value.isFinite { s.pace=min(1.50,max(0.50,value)) }
        return s
    }
}

extension Pet {
    var playback:ActionPlayback {ActionPlayback(pose:pose,skin:skin,repetitions:settings.count(pose))}
    var localSpeed:Double {
        guard !photoMode && pathEnd==nil && ball==nil && cat.press==nil else{return 1}
        return settings.rate(pose)
    }
    func advanceClocks(by seconds: Double) {
        actionWallAge += seconds
        age += seconds * localSpeed
    }
    var isActionComplete: Bool {
        if pose.isBed { return actionWallAge >= Double(settings.autoSleep) }
        return age >= duration()
    }
    func scheduleIdle() {
        nextIdle=actionWallAge+Double.random(in:Double(settings.lower)...Double(settings.upper))
    }
    func revise(_ next: MotionSettings) {
        let old=settings
        guard old != next else {return}
        settings=next
        if old.lower != next.lower || old.upper != next.upper || old.automatic != next.automatic {
            scheduleIdle()
        }
        if !testing && !benchmark {next.save(to:prefs)}
        panel?.sync()
    }
    func openSettings() {
        if panel == nil {panel=SettingsController(owner:self)}
        panel?.present()
    }
    func fireIdle() {
        if playIdleChoice() { return }
        else if let picked=settings.choices.filter({!$0.isNew}).randomElement() {
            act(picked)
        } else { scheduleIdle() }
    }
}

extension Pet {
    var shouldFireIdle:Bool { roam && actionWallAge >= nextIdle }
    var shouldFinishAction:Bool { !sleeping && isActionComplete }
}
