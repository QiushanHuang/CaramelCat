import AppKit

extension Pet {
    func testSettings() {
        precondition(testing && panel == nil)
        var tuned = MotionSettings()
        tuned.setRate(0.5, for: .knead)
        tuned.setRate(1.5, for: .groom)
        tuned.setCount(3, for: .knead)
        tuned.setCount(5, for: .groom)
        tuned.setRate(0.25, for: .idle)
        tuned.setRate(2, for: .sleep)
        tuned.setRate(0.5, for: .jump)
        tuned.lower = 9
        tuned.upper = 9
        tuned.autoSleep = 7
        tuned.automatic = [.groom]
        tuned.pace = 0.75

        do {
            let suite = "local.caramel.selftest." + UUID().uuidString
            let store = UserDefaults(suiteName: suite)!
            defer { store.removePersistentDomain(forName: suite) }
            precondition(MotionSettings.read(from: store) == MotionSettings())
            tuned.save(to: store)
            revise(MotionSettings.read(from: UserDefaults(suiteName: suite)!))
            precondition(settings == tuned)

            let key = store.persistentDomain(forName: suite)!.keys.first!
            let invalid: [String: Any] = [
                "rates": ["knead": -1, "groom": 25, "left": 2, "unknown": 1],
                "repeats": ["knead": 99, "groom": -1, "jump": 7],
                "automatic": ["jump", "jump", "look", "unknown"],
                "lower": 900, "upper": -1, "pace": 4.0, "autoSleep": -1
            ]
            store.set(invalid, forKey: key)
            var fixed = MotionSettings.read(from: store)
            fixed.setRate(.nan, for: .knead)
            fixed.setRate(-.infinity, for: .groom)
            precondition(fixed.rate(.knead) == 0.25 && fixed.rate(.groom) == 2 && fixed.rate(.left) == 1)
            precondition(fixed.count(.knead) == 8 && fixed.count(.groom) == 1 && fixed.count(.jump) == 1)
            precondition(fixed.automatic == [.jump] && fixed.lower == 600 && fixed.upper == 600)
            precondition(fixed.pace == 1.5 && fixed.autoSleep == 3)
            store.set("invalid", forKey: key)
            precondition(MotionSettings.read(from: store) == MotionSettings())
        }

        let animated = skins.indices.filter { skins[$0] != "photo" }
        precondition(animated.count == 1)
        for i in animated {
            performCommand("style.\(i)")
            precondition(skin == i && !photoMode)
            // Give the two actions different budgets on every pass to catch shared controls.
            for n in 1...8 {
                var config = tuned
                config.setCount(n, for: .knead)
                config.setCount(9 - n, for: .groom)
                revise(config)
                for (p, rate, rounds) in [(Pose.knead, 0.5, n), (.groom, 1.5, 9 - n)] {
                    act(p)
                    let frames = lib.frames[p]!.count
                    let total = playback.cycle * Double(rounds)
                    precondition(localSpeed == rate && duration() == total)
                    advanceClocks(by: total / rate - 0.001)
                    precondition(!isActionComplete && frameIndex(frames) == frames - 1)
                    advanceClocks(by: 0.002)
                    precondition(shouldFinishAction)
                }
            }

            for p in [Pose.knead, .groom] {
                revise(tuned)
                act(p)
                advanceClocks(by: 0.5)
                let before = age, frames = lib.frames[p]!.count
                let index = frameIndex(frames)
                var edited = tuned
                edited.setRate(2, for: p)
                edited.setCount(8, for: p)
                revise(edited)
                precondition(before == 0.5 * tuned.rate(p) && age == before && frameIndex(frames) == index)
                advanceClocks(by: 0.75)
                precondition(age == before + 1.5 && actionWallAge == 1.25 && !shouldFinishAction)
                edited.setCount(1, for: p)
                revise(edited)
                precondition(age == before + 1.5 && shouldFinishAction)
            }

            // At equal fractions of a jump, both the drawing and the vertical position must agree.
            var baseline = [(Int, CGFloat)]()
            for speed in [1.0, 0.25, 2.0] {
                var config = tuned
                config.setRate(speed, for: .jump)
                revise(config)
                act(.jump)
                leapRoom = width
                let step = duration() / (64 * speed)
                for sample in 0..<64 {
                    let frame = frameIndex(jumpCount), lift = jumpLift(frameCount: jumpCount)
                    precondition(!shouldFinishAction)
                    if sample == 32 { precondition(lift > 0) }
                    if speed == 1 { baseline.append((frame, lift)) }
                    else {
                        let (drawing, height) = baseline[sample]
                        precondition(frame == drawing && abs(lift - height) < 1e-7)
                    }
                    advanceClocks(by: step)
                }
                advanceClocks(by: 0.0001)
                precondition(shouldFinishAction && jumpLift(frameCount: jumpCount) == 0)
            }
        }

        revise(tuned)
        act(.idle)
        advanceClocks(by: 9)
        precondition(age == 2.25 && shouldFireIdle)
        fireIdle()
        precondition(pose == .groom && age == 0 && actionWallAge == 0)
        var fast = tuned
        fast.setRate(2, for: .idle)
        act(.idle)
        advanceClocks(by: 1)
        revise(fast)
        advanceClocks(by: 5)
        precondition(age > nextIdle && nextIdle == 9 && !shouldFireIdle)
        fast.automatic = [.sleep]
        revise(fast)
        precondition(nextIdle == 15)
        advanceClocks(by: 9)
        precondition(shouldFireIdle)
        fireIdle()
        precondition(pose == .sleep && !sleeping)
        advanceClocks(by: 6.5)
        precondition(age == 13 && !shouldFinishAction)
        advanceClocks(by: 0.5)
        precondition(shouldFinishAction)
        performCommand("nap")
        advanceClocks(by: 90)
        precondition(sleeping && pose == .sleep && !shouldFinishAction)
        performCommand("nap")
        precondition(!sleeping && pose == .wave)

        for only in Pose.automatic {
            fast.automatic = [only]
            revise(fast)
            precondition(settings.choices == [only])
            for _ in 0..<4 {
                act(.idle)
                advanceClocks(by: 9)
                precondition(shouldFireIdle)
                fireIdle()
                precondition(pose == only && !sleeping)
            }
        }
        fast.automatic = []
        revise(fast)
        act(.idle)
        for _ in 0..<5 {
            advanceClocks(by: 9)
            precondition(shouldFireIdle)
            fireIdle()
            precondition(pose == .idle && !shouldFireIdle && nextIdle == actionWallAge + 9)
        }
        // Use a long, fixed desktop and a stationary ball so both runs reach the speed limit.
        performCommand("style.0")
        width = 144
        for chasing in [false, true] {
            for pace in [0.5, 1.0, 1.5] {
                var config = tuned
                config.pace = pace
                revise(config)
                cancelPlay()
                boundsAtRun = CGRect(x: 0, y: 0, width: 2400, height: 900)
                home = CGPoint(x: 16, y: 8)
                floor = home.y
                if chasing { ball = Ball(x: 2000, y: floor + Ball.radius, dx: 0, dy: 0, grounded: true) }
                else { pathEnd = 2000 }
                act(.idle)
                precondition(localSpeed == 1)
                var peak: CGFloat = 0
                var ticks = 0
                while ball != nil || pathEnd != nil {
                    run(1.0 / 60)
                    peak = max(peak, abs(strideMotion.speed))
                    ticks += 1
                    precondition(ticks < 20 * 60)
                }
                let limit = width * (chasing ? 2.35 : 1.95) * pace
                precondition(abs(peak - limit) < 1e-6 && pose == (chasing ? .jump : .focus))
            }
        }
        print("PASS: isolated settings, 1 caramel style, 1–8 repeats, live edits, idle, sleep, jump, 6 runs")
    }
}
