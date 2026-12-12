import Foundation

/// No wall-clock waits, active windows or writes to the real preferences domain.
func checkSchedule() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
    func at(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day,
                                           hour: hour, minute: minute, second: second))!
    }
    let start = at(12, 8, 0)
    precondition(calendar.component(.weekday, from: start) == 7)

    // Verify every randomized outcome by its invariants. An unusual valid permutation must pass.
    let steps = ["run", "tailWalk", "foodFlat", "foodUp", "wave", "wave"]
    for repeats in 1...8 {
        var rule = Routine(steps: steps, times: repeats)
        precondition(rule.plan() == Array(repeating: steps, count: repeats).flatMap { $0 })
        rule.mode = .shuffle
        let shuffled = rule.plan()
        precondition(shuffled.count == steps.count * repeats)
        for i in 0..<repeats {
            let first = i * steps.count
            precondition(shuffled[first..<(first + steps.count)].sorted() == steps.sorted())
        }
        rule.mode = .choose
        let choices = rule.plan()
        precondition(choices.count == repeats && choices.allSatisfy(steps.contains))
    }
    let drinks = Set(["waterFlatOpen", "waterFlatClosed", "waterUpOpen", "waterUpClosed"])
    let beds = Set(["sleep", "curl", "sideNap", "belly"])
    let menu = Set(Routine.options)
    precondition(drinks.isSubset(of: menu) && beds.isSubset(of: menu))
    precondition(Set(["run", "ball", "walk", "tailWalk", "anyFood", "anyWater", "anyBed"]).isSubset(of: menu))
    for _ in 0..<32 {
        let result = Routine(steps: ["run", "anyWater", "anyFood", "anyBed"]).plan()
        precondition(result.count == 4 && result[0] == "run")
        precondition(drinks.contains(result[1]) && ["foodFlat", "foodUp"].contains(result[2]))
        precondition(beds.contains(result[3]))
    }

    let suite = "local.caramel.schedule-test." + UUID().uuidString
    let store = UserDefaults(suiteName: suite)!
    defer { store.removePersistentDomain(forName: suite) }
    let book = RoutineBook(store, now: start)
    for r in book.rules { book.remove(r.id) }
    precondition(book.rules.isEmpty && !book.hasClock)
    for kind in Trigger.allCases {
        var entry = Routine(trigger: kind, steps: ["run", "obsolete", "groom"])
        book.put(entry, now: start)
        let filtered = book.matching(kind)
        precondition(filtered.map(\.id) == [entry.id] && filtered.first?.steps == ["run", "groom"])
        entry.enabled = false
        book.put(entry, now: start)
        precondition(book.matching(kind).isEmpty && !book.hasClock)
        book.remove(entry.id)
    }
    var malformed = Routine(steps: ["unknown"], minute: 2000, days: [-1, 8], interval: -5, times: 99)
    malformed.sanitize()
    precondition(!malformed.enabled && !malformed.steps.isEmpty && malformed.minute == 1439)
    precondition(malformed.days == Set(1...7) && malformed.interval == 1 && malformed.times == 8)

    var clock = Routine(name: "早饭", trigger: .clock, steps: ["foodUp", "waterFlatClosed", "groom"],
                        minute: 480, days: [7], times: 2)
    var other = Routine(name: "散步", trigger: .clock, steps: ["tailWalk"], minute: 480, days: [7])
    book.put(clock, now: start)
    book.put(other, now: start)
    precondition(book.hasClock)
    func poll(_ b: RoutineBook, _ now: Date, _ eligible: Bool = true) {
        b.poll(now: now, calendar: calendar, eligible: eligible)
    }
    poll(book, at(12,7,59,59))
    precondition(book.waiting.isEmpty)
    poll(book, start)
    poll(book, at(12,8,0,1))
    precondition(book.waiting == [clock.id, other.id])
    other.enabled = false
    book.put(other, now: start)
    precondition(book.waiting == [clock.id])
    book.waiting.removeAll()
    book.begin(clock)
    precondition(book.active && book.total == 6 && book.next == 0)
    for (index, expected) in (clock.steps + clock.steps).enumerated() {
        precondition(book.pop() == expected && book.current == expected && book.next == index + 1)
    }
    precondition(book.pop() == nil && !book.active && book.current == nil && book.remainder.isEmpty)
    poll(book, at(12,8,0,20))
    precondition(book.waiting.isEmpty)
    let reopened = RoutineBook(UserDefaults(suiteName: suite)!, now: at(12,8,0,25))
    precondition(reopened.rules == [clock, other] && !reopened.active)
    poll(reopened, at(12,8,0,30))
    precondition(reopened.waiting.isEmpty, "Reopening within the same minute repeated a clock rule")
    clock.name = "迟点吃"
    reopened.put(clock, now: at(12,8,0,33))
    poll(reopened, at(12,8,0,59))
    precondition(reopened.waiting.isEmpty)
    clock.minute = 540
    reopened.put(clock, now: at(12,8,20))
    poll(reopened, at(12,9,0))
    precondition(reopened.waiting == [clock.id], "Changing the scheduled minute must enable the new time today")
    reopened.clear()
    poll(reopened, at(13,9,0))
    precondition(reopened.waiting.isEmpty, "Sunday cannot trigger a Saturday-only rule")
    poll(reopened, at(19,9,0), false)
    poll(reopened, at(19,9,0,40))
    precondition(reopened.waiting.isEmpty, "Do not replay a clock event missed while asleep")
    poll(reopened, at(26,9,0,40))
    precondition(reopened.waiting == [clock.id])
    reopened.remove(clock.id)
    precondition(reopened.waiting.isEmpty && !reopened.hasClock)
    reopened.remove(other.id)
    precondition(RoutineBook(store, now: start).rules.isEmpty)

    let intervals = RoutineBook(nil, now: start)
    var interval = Routine(trigger: .interval, steps: ["run", "anyWater"], interval: 1)
    intervals.put(interval, now: start)
    poll(intervals, start.addingTimeInterval(59.9))
    precondition(intervals.waiting.isEmpty)
    poll(intervals, start.addingTimeInterval(60))
    precondition(intervals.waiting == [interval.id])
    interval.interval = 3
    intervals.put(interval, now: start.addingTimeInterval(61))
    precondition(intervals.waiting.isEmpty, "An old interval cannot remain queued after retiming")
    poll(intervals, start.addingTimeInterval(240))
    precondition(intervals.waiting.isEmpty)
    poll(intervals, start.addingTimeInterval(241), false)
    poll(intervals, start.addingTimeInterval(242))
    precondition(intervals.waiting.isEmpty)
    poll(intervals, start.addingTimeInterval(421))
    poll(intervals, start.addingTimeInterval(601))
    precondition(intervals.waiting == [interval.id], "A busy pet should queue a given routine only once")
    intervals.waiting.removeAll()
    intervals.begin(interval)
    poll(intervals, start.addingTimeInterval(781))
    precondition(intervals.waiting.isEmpty && intervals.active)
    intervals.clear()
    precondition(!intervals.active && intervals.waiting.isEmpty && intervals.total == 0)
    poll(intervals, start.addingTimeInterval(1100))
    precondition(intervals.waiting.isEmpty, "Do not drain missed intervals as a burst")
    poll(intervals, start.addingTimeInterval(1141))
    precondition(intervals.waiting == [interval.id])
    interval.enabled = false
    intervals.put(interval, now: start.addingTimeInterval(1142))
    poll(intervals, start.addingTimeInterval(1321))
    precondition(intervals.waiting.isEmpty)
    print("PASS: routine plans, random pools, 7 triggers, weekdays, restart dedup, retiming, pause and missed intervals")
}
