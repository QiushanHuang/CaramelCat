import AppKit

extension SettingsController {
    func putRule(_ rule:Routine) {
        let enabledBefore=pet.book.rules.first(where:{$0.id==rule.id})?.enabled == true
        pet.book.put(rule)
        if enabledBefore && !rule.enabled && pet.book.playing==rule.id { pet.stopRoutine() }
        pet.startScheduler()
        pet.refreshMenu()
    }
    func removeRule(_ id:UUID) {
        if pet.book.playing==id {pet.stopRoutine()}
        pet.book.remove(id);pet.startScheduler();pet.refreshMenu()
    }
    func runRule(_ rule:Routine) {pet.startRoutine(rule,manual:true)}
    func stopRule() {pet.stopRoutine()}
}

extension Pet {
    func startScheduler() {
        guard !testing && !benchmark else{return}
        guard book.hasClock else {
            scheduleTimer?.invalidate(); scheduleTimer=nil; return
        }
        guard scheduleTimer==nil else{return}
        let t=Timer(timeInterval:1,repeats:true){ [weak self] _ in self?.checkClock(now:Date()) }
        t.tolerance=0.2
        scheduleTimer=t
        RunLoop.main.add(t,forMode:.common)
    }
    func checkClock(now:Date) {
        let ready=skin==0 && !paused && !sleeping
        book.poll(now:now,calendar:.autoupdatingCurrent,eligible:ready)
        if ready && (pose == .idle || pose == .look) && !book.active && cat.press==nil &&
            pathEnd==nil && ball==nil {playPendingRule()}
    }
    func playPendingRule() {
        guard pendingTap == nil && !book.waiting.isEmpty && !book.active && skin==0 && !paused && !sleeping else{return}
        while !book.waiting.isEmpty {
            let id=book.waiting.removeFirst()
            if let r=book.rules.first(where:{$0.id==id && $0.enabled}) {
                startRoutine(r,manual:false)
                break
            }
        }
    }
    @discardableResult func trigger(_ kind:Trigger)->Bool {
        guard skin==0,let r=book.matching(kind).randomElement() else{return false}
        startRoutine(r,manual:kind == .click || kind == .doubleClick)
        return true
    }
    func playIdleChoice()->Bool {
        let groups=book.matching(.idle)
        let ordinary=settings.choices
        let count=ordinary.count+groups.count
        guard count>0 else{return false}
        let n=Int.random(in:0..<count)
        if n<ordinary.count {act(ordinary[n])}
        else {startRoutine(groups[n-ordinary.count],manual:false)}
        return true
    }
    func startRoutine(_ rule:Routine,manual:Bool) {
        guard skin==0,!rule.steps.isEmpty else{return}
        if manual {
            cancelPlay()
            paused=false
            updateTimer()
        }else if paused || sleeping || book.active || !rule.enabled {return}
        book.begin(rule)
        nextInRoutine()
        render()
    }
    func stopRoutine() {
        guard book.active else{return}
        cancelPlay()
        act(.idle);render();refreshMenu()
    }
    func nextInRoutine(){
        resetMovement()
        guard let key=book.pop() else {act(.idle);refreshMenu();return}
        if Routine.move.contains(key){startMovement(key)}
        else if let p=Pose(rawValue:key),lib.frames[p] != nil {act(p)}
        else {book.finish();act(.idle)}
        refreshMenu()
    }
    func finishAction() {
        if book.active {nextInRoutine()}
        else {act(.idle)}
    }
    func startMovement(_ key:String) {
        if key=="ball" {playBall();return}
        raisedWalk=key=="tailWalk" && skin==0
        classicWalk=key=="walk" || raisedWalk
        let box=screen
        // A saved position may no longer fit after a resolution change or unplugging a screen.
        if !box.contains(CGRect(origin:home,size:size)) {place(on:box)}
        boundsAtRun=box
        runBack=home.x
        pathEnd=home.x+width/2<box.midX ? box.maxX-width-16:box.minX+16
        act(.idle)
    }
    func handleTap(_ number:Int,option:Bool) {
        if !option && number==1 && skin==0 && (!book.matching(.click).isEmpty || !book.matching(.doubleClick).isEmpty) {
            let work=DispatchWorkItem{ [weak self] in
                guard let self else{return}
                self.pendingTap=nil
                if self.cat.press==nil {self.tap(1,option:false)}
            }
            pendingTap=work
            DispatchQueue.main.asyncAfter(deadline:.now()+NSEvent.doubleClickInterval,execute:work)
        }else{tap(number,option:option)}
    }
}
