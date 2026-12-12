import Foundation

extension Pose {
    static let meals: [Pose] = [.foodFlat,.foodUp,.waterFlatOpen,.waterFlatClosed,.waterUpOpen,.waterUpClosed]
    static let tails: [Pose] = [.tailRaise,.tailSway]
    static let beds: [Pose] = [.sleep,.curl,.sideNap,.belly]
    static let resting: [Pose] = [.loaf,.chinRest,.yawn,.stretch] + beds
    static let regular: [Pose] = [.knead,.groom,.wave,.jump,.beg,.focus,.sad,.idle]
    static let extra: [Pose] = meals+tails+resting.filter{$0 != .sleep}
    static let fixed: [Pose] = [.tailSway,.loaf,.chinRest,.curl,.sideNap,.belly]
    static let restNames = ["自然眨眼","正坐","伏低","并爪坐","贴地趴","原版眨眼"] + fixed.map{$0.title}
    static let groups: [(String,[Pose])] = [("尾巴",tails),("吃粮与喝水",meals),("休息与睡觉",resting),("小动作",regular)]
    var isBed:Bool {Self.beds.contains(self)}
    var isNew:Bool {Self.extra.contains(self)}
    var isMeal:Bool {Self.meals.contains(self)}
    var lifeTiming:[Double]? {
        switch self {
        case .foodUp,.foodFlat: return [160,105,85,135,130,120,145,175,210]
        case .waterFlatOpen,.waterFlatClosed,.waterUpOpen,.waterUpClosed: return [155,97,85,97,82,97,90,116,159]
        case .tailRaise: return [140,94,88,86,85,94,105,140,340]
        case .tailSway: return [180,150,146,181,227,166,155,138,155]
        case .curl,.sideNap,.belly: return [540,455,411,398,440,425,465,530,582]
        case .loaf,.chinRest: return [630,312,235,155,218,204,285,365,525]
        case .stretch: return [170,125,154,200,382,236,157,128,180]
        case .yawn: return [230,109,121,144,287,172,145,121,245]
        default: return nil
        }
    }
}

enum Trigger: String, Codable, CaseIterable {
    case manual, idle, clock, interval, launch, click, doubleClick
    var title: String {
        switch self {
        case .manual: return "手动播放"
        case .idle: return "空闲随机"
        case .clock: return "定点播放"
        case .interval: return "固定间隔"
        case .launch: return "启动应用时"
        case .click: return "单击\(CatStore.displayName)"
        case .doubleClick: return "双击\(CatStore.displayName)"
        }
    }
}

enum Order: String, Codable, CaseIterable {
    case sequence, choose, shuffle
    var title:String {
        switch self {case .sequence:return "按顺序";case .choose:return "随机选一";case .shuffle:return "打乱顺序"}
    }
}

struct Routine: Identifiable, Codable, Equatable {
    var id=UUID()
    var name="新组合"
    var enabled=true
    var trigger=Trigger.manual
    var mode=Order.sequence
    var steps:[String]=["tailRaise","tailSway"]
    var minute=12*60
    var days=Set(1...7)
    var interval=30
    var times=1
    var title:String {
        let t=name.trimmingCharacters(in:.whitespacesAndNewlines)
        return t.isEmpty ? "未命名组合" : t
    }
    var summary:String {
        switch trigger {
        case .clock:
            let ds=days.count==7 ? "每天":days==Set(2...6) ? "周一至周五":days==Set([1,7]) ? "周末":"周"+[2,3,4,5,6,7,1].filter{days.contains($0)}.map{["","日","一","二","三","四","五","六"][$0]}.joined(separator:"、")
            return ds+String(format:" %02d:%02d",minute/60,minute%60)
        case .interval: return "每 \(interval) 分钟"
        default: return trigger.title
        }
    }
    static let move = ["run","walk","tailWalk","ball"]
    static let any = ["anyFood","anyWater","anyBed"]
    static let special = ["run":"跑一圈","walk":"沿桌散步","tailWalk":"翘尾散步","ball":"追毛线球","anyFood":"随机吃粮","anyWater":"随机喝水","anyBed":"随机睡姿"]
    static let options = move + any + Pose.tunable.filter{$0 != .idle}.map(\.rawValue)
    static func label(_ id:String) -> String {
        special[id] ?? Pose(rawValue:id)?.shortName ?? "动作"
    }
    static func resolved(_ step:String)->String {
        switch step {
        case "anyFood": return [Pose.foodUp,.foodFlat].randomElement()!.rawValue
        case "anyWater": return Pose.meals.dropFirst(2).randomElement()!.rawValue
        case "anyBed": return Pose.beds.randomElement()!.rawValue
        default: return step
        }
    }
    func plan()->[String] {
        (0..<times).flatMap { _ -> [String] in
            let order:[String]
            switch mode {
            case .sequence:order=steps
            case .choose:order=steps.randomElement().map{[$0]} ?? []
            case .shuffle:order=steps.shuffled()
            }
            return order.map(Self.resolved)
        }
    }
    static func examples()->[Routine] {
        [Routine(name:"翘尾巡游",steps:["tailRaise","tailSway","tailWalk","loaf"]),
         Routine(name:"饭后小憩",steps:["foodUp","waterFlatClosed","groom","curl"]),
         Routine(name:"睡醒伸懒腰",steps:["yawn","stretch","tailRaise","waterUpOpen"]),
         Routine(name:"跑完补水",steps:["run","anyWater","chinRest"]),
         Routine(name:"午间打盹",enabled:false,trigger:.clock,steps:["groom","anyBed"],minute:13*60),
         Routine(name:"起来走走",enabled:false,trigger:.interval,steps:["stretch","tailWalk"],interval:45)]
    }
    mutating func sanitize(){
        steps=steps.filter{Self.options.contains($0)}
        if steps.isEmpty { steps=["tailSway"];enabled=false }
        days=days.intersection(Set(1...7))
        if days.isEmpty {days=Set(1...7)}
        minute=max(0,min(1439,minute))
        interval=max(1,min(1440,interval));times=max(1,min(8,times))
    }
}

/// Dates are interpreted using the local calendar. Never replay old minutes after a wake.
final class RoutineBook {
    private static let key="Caramel.routines.v1"
    private static let stamps="Caramel.clockDays.v1"
    private let store:UserDefaults?
    private var triggered:[String:String]=[:]
    private var deadlines:[UUID:Date]=[:]
    private(set) var rules:[Routine]
    var waiting:[UUID]=[]
    var playing:UUID?
    var remainder:[String]=[]
    var current:String?
    var next: Int { max(0,total-remainder.count) }
    var total=0
    var active:Bool {playing != nil}
    init(_ defaults:UserDefaults?,now:Date=Date()) {
        store=defaults
        if let bytes=defaults?.data(forKey:Self.key),let saved=try? JSONDecoder().decode([Routine].self,from:bytes) {
            rules=saved.map {entry in var item=entry;item.sanitize();return item}
        } else {rules=Routine.examples()}
        triggered=defaults?.dictionary(forKey:Self.stamps) as? [String:String] ?? [:]
        for r in rules where r.trigger == .interval {deadlines[r.id]=now.addingTimeInterval(Double(r.interval)*60)}
    }
    func put(_ input:Routine,now:Date=Date()) {
        var r=input
        r.sanitize()
        let old=rules.first{$0.id==r.id}
        if let i=rules.firstIndex(where:{$0.id==r.id}) { rules[i]=r }
        else {rules.append(r)}
        if old?.interval != r.interval || old?.trigger != r.trigger || old?.enabled != r.enabled {
            deadlines[r.id]=now.addingTimeInterval(Double(r.interval)*60)
        }
        if old?.minute != r.minute {triggered[r.id.uuidString]=nil}
        if old?.interval != r.interval || old?.trigger != r.trigger || old?.minute != r.minute || old?.days != r.days || !r.enabled {
            waiting.removeAll{$0==r.id}
        }
        persist()
    }
    func remove(_ id:UUID) {
        rules.removeAll{$0.id==id};waiting.removeAll{$0==id}
        deadlines[id]=nil;triggered[id.uuidString]=nil;persist()
    }
    private func persist(){
        guard let store else{return}
        if let data=try? JSONEncoder().encode(rules) {store.set(data,forKey:Self.key)}
        store.set(triggered,forKey:Self.stamps)
    }
    func matching(_ kind:Trigger)->[Routine] {rules.filter{$0.enabled && $0.trigger==kind}}
    var hasClock:Bool {rules.contains{$0.enabled && ($0.trigger == .clock || $0.trigger == .interval)}}
    func poll(now:Date,calendar:Calendar,eligible:Bool) {
        let c=calendar.dateComponents([.year,.month,.day,.weekday,.hour,.minute],from:now)
        let day="\(c.year!)-\(c.month!)-\(c.day!)"
        let minute=c.hour!*60+c.minute!
        for r in rules where r.enabled {
            if r.trigger == .clock {
                guard r.days.contains(c.weekday!),r.minute==minute,triggered[r.id.uuidString] != day else{continue}
                triggered[r.id.uuidString]=day
                store?.set(triggered,forKey:Self.stamps)
            } else if r.trigger == .interval {
                guard let deadline=deadlines[r.id],now>=deadline else{continue}
                let period=Double(r.interval*60)
                let elapsed=now.timeIntervalSince(deadline)
                deadlines[r.id]=deadline.addingTimeInterval((floor(elapsed/period)+1)*period)
                if elapsed>=60 {continue}
            } else {continue}
            if eligible && !waiting.contains(r.id) && playing != r.id {waiting.append(r.id)}
        }
    }
    func begin(_ rule:Routine) {
        playing=rule.id
        remainder=rule.plan()
        total=remainder.count
        current=nil
    }
    func pop()->String? {
        guard !remainder.isEmpty else{finish();return nil}
        let step=remainder.removeFirst()
        current=step
        return step
    }
    func finish(){playing=nil;current=nil;remainder=[];total=0}
    func clear(){finish();waiting=[]}
}
