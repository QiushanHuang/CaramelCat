import AppKit
import QuartzCore

extension Pet {
    // Exercises the same view, physics, compositing and window placement as an ordinary launch.
    // Neither preferences nor an existing instance are touched.
    func probe(_ now:Double) {
        let elapsed=now-probeStarted
        sampleTimes.append(now)
        if phaseCounter == 0 && elapsed>=1.05 {phaseCounter=1;act(.jump)}
        if phaseCounter == 1 && elapsed>=2.0 {phaseCounter=2;playBall()}
        if phaseCounter == 2 && elapsed>=5.25 {phaseCounter=3;cancelPlay();act(.knead)}
        if elapsed>=6.45 {finishProbe()}
    }
    func finishProbe() {
        guard sampleTimes.count>3 else {exit(2)}
        link?.invalidate();timer?.invalidate()
        let deltas=zip(sampleTimes.dropFirst(),sampleTimes).map{($0.0-$0.1)*1000}.sorted()
        let hz=Double(deltas.count)*1000/deltas.reduce(0,+)
        let p95=deltas[Int(Double(deltas.count-1)*0.95)]
        let requested=slowClock ? 30:screenHz
        let gap=deltas.filter{$0>1500/Double(requested)}.count
        let changes=zip(stamps.dropFirst(),stamps).filter{$0.0 != $0.1}.count
        print("clock=\(slowClock ? "Timer":"CADisplayLink") requested=\(requested) measuredCallbackHz=\(hz) intervals=\(deltas.count) p95ms=\(p95) longestMs=\(deltas.last!) delayedIntervals=\(gap) frameIndexChanges=\(changes)")
        window.orderOut(nil);toy.orderOut(nil)
        NSApp.terminate(nil)
    }
    func testPhysicalTime(){
        let field=CGRect(x:0,y:0,width:810,height:540)
        var reference:[Double]?
        for hz in [30,60,90,120,144] {
            var clock=Stride()
            var b=Ball(x:185,y:80,dx:470,dy:340,spin:-15)
            var trace=[Double]()
            var p=CGFloat(65)
            var peak=0.0
            for i in 1...(hz*4) {
                let count=clock.advance(1/Double(hz))
                for _ in 0..<count {
                    b.step(Stride.quantum,in:field)
                    precondition(b.x>=14 && b.y>=14 && b.x<=796 && b.y<=526)
                    peak=max(peak,b.y)
                    p=clock.position(p,toward:660,width:144,chasing:true)
                }
                if i%hz==0 {trace += [b.x,b.y,b.angle,p]}
            }
            precondition(b.grounded && b.impacts>=3 && b.impacts<10 && p==660)
            precondition(abs(peak-(80+340*340/2520.0))<0.01)
            if let reference {precondition(zip(reference,trace).allSatisfy{abs($0-$1)<0.00001})}
            else {reference=trace}
            print("physics \(hz) Hz, peak \(peak), impacts \(b.impacts), track \(trace)")
        }
        var head=HeadTurn()
        _=head.follow(CGPoint(x:0,y:1),dt:1/60,count:16)
        for _ in 0..<120 {
            let old=head.slot
            let next=head.follow(CGPoint(x:-0.01,y:-1),dt:1/60,count:16)
            precondition([0,1,15].contains(abs(next-old)))
        }
        precondition(head.slot==8)
        performCommand("style.0")
        for p in [Pose.wave,.jump,.groom,.knead,.idle] {
            act(p)
            let n=lib.frames[p]!.count
            var seen=Set<Int>()
            let length=p == .idle ? 3.75:duration()
            for k in 0..<Int(60*length) {
                age=Double(k)/60
                let v=frameIndex(n)
                seen.insert(v)
                if p == .jump && (v<3 || v>=9) {precondition(jumpLift(frameCount:n)==0)}
            }
            print("sample 60Hz",p,seen.count,"of",n)
            precondition(seen.count==n)
        }
        for rate in [30,60,120,144] {
            for width in [96.0,144,240] {
                self.width=width;place()
                for edge in [screen.minX,screen.maxX-width] {
                    home.x=edge;playBall()
                    var ticks=0
                    while ball != nil {
                        run(1.0/Double(rate));ticks+=1
                        precondition(home.x>=boundsAtRun.minX-0.01 && home.x+width<=boundsAtRun.maxX+0.01)
                        precondition(ticks<12*rate)
                    }
                    precondition(pose == .jump)
                }
            }
        }
        var maxDrop=0.0
        var cases=0
        for areaWidth in [1280.0,1728,2560] {
            for catWidth in [96.0,144,176,240] {
                for chase in [false,true] {
                    for hz in [60,120] {
                        width=catWidth
                        let area=CGRect(x:0,y:0,width:areaWidth,height:900)
                        home=CGPoint(x:areaWidth-width-36,y:8)
                        let start=home.x
                        cancelPlay();boundsAtRun=area
                        if chase {
                            floor=home.y+width*0.075
                            let v=min(520.0,areaWidth*0.38)
                            ball=Ball(x:home.x+width/2,y:floor+width*0.6,dx:-v,dy:340,spin:v/30)
                            act(.beg)
                        }else{runBack=start;pathEnd=16;act(.idle)}
                        var ticks=0
                        while pathEnd != nil || ball != nil {
                            let wasReturning=runBack==nil, previousLift=strideLift
                            run(1/Double(hz))
                            if (pathEnd==nil && ball==nil) || (!wasReturning && runBack==nil) {
                                maxDrop=max(maxDrop,previousLift)
                            }
                            ticks += 1
                            precondition(ticks<hz*60)
                        }
                        if !chase {precondition(abs(home.x-start)<0.01)}
                        cases += 1
                    }
                }
            }
        }
        print("run termination cases",cases,"maximum last-tick airborne offset",maxDrop)
        precondition(maxDrop<2.0)
        print("PASS: pursuit, contact, screen edges, 5 clocks, 16 directions")
    }
}
