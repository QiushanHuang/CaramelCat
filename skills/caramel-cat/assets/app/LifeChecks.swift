import AppKit
extension Pet {
    func checkLife() {
        precondition(testing)
        settings=MotionSettings()
        performCommand("style.0")
        precondition(Pose.extra.count==15 && Pose.beds.count==4 && Pose.meals.count==6)
        for p in Pose.extra {
            performCommand("do."+p.rawValue)
            precondition(pose==p && lib.frames[p]?.count==9)
            let initial=playback.cycle
            var seen=Set<Int>()
            for i in 0..<Int(120*initial) {
                age=Double(i)/120
                let f=frameIndex(9);precondition((0...8).contains(f));seen.insert(f)
            }
            precondition(seen.count==9)
            if p.isBed {
                age=initial;actionWallAge=12;precondition(isActionComplete)
            } else {
                age=duration()-0.001;precondition(!isActionComplete)
                age+=0.002;precondition(isActionComplete)
            }
        }
        for i in Pose.restNames.indices {performCommand("rest."+String(i));precondition(restIndex==i);render()}
        restIndex=0
        for p in Pose.beds {
            performCommand("nap."+p.rawValue)
            advanceClocks(by:100)
            precondition(pose==p && sleeping && !shouldFinishAction)
            performCommand("nap")
        }
        home.x=screen.maxX+400
        let steps=["tailRaise","tailSway","tailWalk","foodFlat","waterUpClosed","curl","stretch","run","ball","groom","loaf"]
        let combined=Routine(steps:steps)
        startRoutine(combined,manual:true)
        for (index,key) in steps.enumerated() {
            precondition(book.next==index+1 && book.current==key)
            if Routine.move.contains(key) {
                var ticks=0
                while book.current==key && (pathEnd != nil || ball != nil) {
                    run(1/60);render();ticks+=1
                    if key=="tailWalk" && isRunning {
                        precondition(raisedWalk && !isSprint && lib.upright[pose]?.count==9)
                    }
                    precondition(ticks<60*200,"step=\(key) home=\(home) end=\(String(describing:pathEnd)) bounds=\(boundsAtRun) ball=\(String(describing:ball)) width=\(width) phase=\(strideProgress)")
                }
                if key != "ball" {precondition(book.next==index+2);continue}
            } else {precondition(pose.rawValue==key)}
            advanceClocks(by:100);precondition(shouldFinishAction)
            finishAction()
        }
        precondition(!book.active && pose == .idle)
        var triggerRule=Routine(trigger:.doubleClick,steps:["waterUpClosed","foodFlat"])
        book.put(triggerRule)
        tap(2,option:false);precondition(pose == .waterUpClosed && book.active)
        performCommand("do.wave");precondition(!book.active && pose == .wave)
        triggerRule.trigger = .idle;book.put(triggerRule)
        settings.automatic=[]
        fireIdle()
        precondition(pose == .waterUpClosed && book.active)
        stopRoutine();precondition(!book.active && pose == .idle)
        let later=Routine(steps:["tailSway"])
        book.put(later)
        startRoutine(triggerRule,manual:true)
        book.waiting=[later.id]
        stopRoutine()
        precondition(!book.active && book.waiting==[later.id])
        playPendingRule()
        precondition(book.playing==later.id)
        stopRoutine()
        let now=Date()
        let c=Calendar.current.dateComponents([.hour,.minute],from:now)
        triggerRule.trigger = .clock;triggerRule.minute=c.hour!*60+c.minute!;book.put(triggerRule)
        act(.groom);checkClock(now:now)
        precondition(book.waiting==[triggerRule.id] && pose == .groom)
        finishAction();checkClock(now:now)
        precondition(book.current=="waterUpClosed" && book.waiting.isEmpty)
        performCommand("pause");precondition(paused)
        performCommand("pause");precondition(!paused)
        precondition(CaramelSymbol.menuIcon().isTemplate)
        print("PASS: 144 daily frames, 4 naps, 6 meal variants, 12 rest options, 11-step integration, click and scheduled rules")
    }
}
