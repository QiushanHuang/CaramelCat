import AppKit
import Foundation
import QuartzCore

enum Pose: String, CaseIterable {
    case idle,right,left,wave,jump,sad,beg,knead,focus,sleep,groom,look
    case foodFlat,foodUp,waterFlatOpen,waterFlatClosed,waterUpOpen,waterUpClosed,tailRaise,tailSway,curl,sideNap,belly,loaf,chinRest,stretch,yawn
    var title:String { ["眨眨眼","向右跑","向左跑","挥挥爪","跳一下","趴下来","求关注","踩奶","歪头观察","打盹","洗脸","看指针","平尾吃粮","翘尾吃粮","平尾睁眼喝水","平尾闭眼喝水","翘尾睁眼喝水","翘尾闭眼喝水","起身翘尾","翘尾回头","蜷成团","侧卧熟睡","露肚睡","揣手香箱","下巴贴地","伸懒腰","打哈欠"][Pose.allCases.firstIndex(of:self)!] }
}
let skins=["biscuit"]
let names=["焦糖像素"]
let benchmark=CommandLine.arguments.contains("--motion-probe")
let testing=CommandLine.arguments.contains("--self-test")
let sandboxPreferences=CommandLine.arguments.contains("--settings-qa")
let prefs = sandboxPreferences ? UserDefaults(suiteName:"local.caramel.QA.preferences13")! : UserDefaults.standard
func clamp(_ x:CGFloat,_ lo:CGFloat,_ hi:CGFloat)->CGFloat { min(max(x,lo),max(hi,lo)) }
func direction(_ v:CGPoint,_ count:Int)->Int {
    (Int(round(atan2(v.x,v.y)*CGFloat(count)/(2*CGFloat.pi)))+count)%count
}
struct Frame {
    let image:NSImage
    let rep:NSBitmapImageRep
    let yOffset:Int
    // Offsets are measured downwards in 192 × 208 source pixels.
    static func yOffset(for url:URL) -> Int {
        let skin = url.deletingLastPathComponent().lastPathComponent
        let name = url.deletingPathExtension().lastPathComponent
        let action = String(name.prefix { !$0.isNumber })
        switch (skin,action) {
        case ("biscuit","gaze"): return 18
        case ("biscuit","focus"), ("biscuit","oldsad"): return -5
        case ("biscuit","sleep"): return -4
        case ("biscuit","sit"), ("biscuit","low"): return -6
        case ("biscuit","jump") where name=="jump4": return -6
        case ("minuet","look"): return 17
        case ("minuet","groom"): return -13
        case ("minuet","sleep"): return -8
        case ("ink","left"), ("ink","right"): return 18
        default: return 0
        }
    }
    init(_ url:URL) {
        guard let bitmap=CatStore.bitmap(url),bitmap.pixelsWide==192,bitmap.pixelsHigh==208,bitmap.hasAlpha else { fatalError("Invalid frame " + url.path) }
        yOffset=Self.yOffset(for:url)
        rep=bitmap; image=NSImage(size:NSSize(width:192,height:208)); image.addRepresentation(bitmap)
    }
    func drawingRect(in bounds:NSRect) -> NSRect {
        bounds.offsetBy(dx:0,dy:-CGFloat(yOffset)*bounds.height/208)
    }
    func opaque(_ point:NSPoint, in bounds:NSRect) -> Bool {
        let area=drawingRect(in:bounds)
        guard bounds.contains(point), area.contains(point) else { return false }
        let x=min(191,Int((point.x-area.minX)/area.width*192))
        let y=207-min(207,Int((point.y-area.minY)/area.height*208))
        return (rep.colorAt(x:x,y:y)?.alphaComponent ?? 0)>0.16
    }
}
final class Library {
    let frames:[Pose:[Frame]]
    var chase=[Pose:[Frame]]()
    var rests=[Frame]()
    var upright=[Pose:[Frame]]()
    var originalBlink=[Frame]()
    init(_ skin:Int) {
        let url=Bundle.main.resourceURL!.appendingPathComponent(skins[skin])
        var result=[Pose:[Frame]]()
        for p in Pose.allCases {
            if p.isNew {
                if skin==0 {
                    let folder=url.appendingPathComponent("life")
                    result[p]=(0..<9).map{ Frame(folder.appendingPathComponent(p.rawValue+String($0)+".png")) }
                }
                continue
            }
            if skin==0 {
                let motion=url.appendingPathComponent("motion")
                let tracks:[Pose:String]=[.wave:"wave",.jump:"jump",.groom:"groom",.knead:"knead",.idle:"idle",.look:"look"]
                if let name=tracks[p] {
                    result[p]=(0..<(p == .look ? 16:12)).map { Frame(motion.appendingPathComponent(name+String($0)+".png")) }
                    continue
                }
                let custom:[Pose:[String]]=[
                    .sad:(0..<4).map{"oldsad"+String($0)},
                    .right:(0..<4).map{"oldright"+String($0)},
                    .left:(0..<4).map{"oldleft"+String($0)}
                ]
                if let names=custom[p] {
                    result[p]=names.map{Frame(url.appendingPathComponent($0+".png"))}
                    if p == .left || p == .right {
                        let stem=p == .left ? "dashL":"dash"
                        chase[p]=(0..<12).map{Frame(motion.appendingPathComponent(stem+String($0)+".png"))}
                    }
                    continue
                }
            }
            let count=p == .beg ? 6:4
            result[p]=(0..<count).map{ Frame(url.appendingPathComponent(p.rawValue+String($0)+".png")) }
        }
        if skin==0 {
            for (dir,stem) in [(Pose.right,"tailWalk"),(Pose.left,"tailWalkL")] {
                upright[dir]=(0..<9).map{Frame(url.appendingPathComponent("life/"+stem+String($0)+".png"))}
            }
            originalBlink=(0..<4).map { Frame(url.appendingPathComponent("oldidle"+String($0)+".png")) }
            rests=["sit3","low0","sit0","low3"].map{Frame(url.appendingPathComponent($0+".png"))}}
        if skin==0 {
            for pose in Pose.fixed {
                let keyframe=pose == .tailSway ? 2:0
                rests.append(result[pose]![keyframe])
            }
        }
        frames=result
    }
}
final class Kitty:NSView {
    weak var owner:Pet?
    var current:Frame?
    var pixel=false
    var press:CGPoint?, base=CGPoint.zero, moved=false
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect:NSRect) {
        NSColor.clear.setFill(); bounds.fill(using:.copy)
        guard let current else {return}
        NSGraphicsContext.current?.imageInterpolation=pixel ? .none:.high
        current.image.draw(in:current.drawingRect(in:bounds), from:.zero, operation:.sourceOver, fraction:1, respectFlipped:true,hints:nil)
    }
    override func mouseDown(with e:NSEvent) {
        guard let p=owner else {return}
        if e.modifierFlags.contains(.control) {rightMouseDown(with:e); return}
        p.pendingTap?.cancel();p.pendingTap=nil
        press=NSEvent.mouseLocation; base=p.window.frame.origin; moved=false
    }
    override func mouseDragged(with e:NSEvent) {
        guard let p=owner,let a=press else{return}
        let pos=NSEvent.mouseLocation, dx=pos.x-a.x, dy=pos.y-a.y
        if !moved && hypot(dx,dy)<4{return}
        if !moved {
            p.cancelPlay()
            p.previous = -1
            moved=true
        }
        let next=CGPoint(x:base.x+dx,y:base.y+dy)
        let state:Pose=abs(next.x-p.home.x)<0.7 && p.isRunning ? p.pose:(next.x<p.home.x ? .left:.right)
        if state != p.pose {p.act(state)}
        p.move(next)
    }
    override func mouseUp(with e:NSEvent) {
        guard let p=owner,press != nil else{return}
        press=nil
        if moved { p.place(on:NSScreen.screens.first{$0.frame.contains(NSEvent.mouseLocation)}?.visibleFrame);p.save();p.act(.focus);p.refreshMenu();return }
        p.cancelPlay()
        p.handleTap(e.clickCount,option:e.modifierFlags.contains(.option))
    }
    override func rightMouseDown(with e:NSEvent) {
        if let p=owner { NSMenu.popUpContextMenu(p.menu(),with:e,for:self) }
    }
}
func makePetPanel(_ size:CGSize)->NSPanel {
    let w=NSPanel(contentRect:CGRect(origin:.zero,size:size),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    w.backgroundColor = .clear; w.isOpaque=false; w.isReleasedWhenClosed=false
    w.hasShadow=false; w.level = .floating; w.hidesOnDeactivate=false
    w.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
    w.isMovable=false; w.animationBehavior = .none
    return w
}
final class Pet:NSObject,NSApplicationDelegate {
    let cat=Kitty(), window=makePetPanel(CGSize(width:144,height:156)), toy=makePetPanel(CGSize(width:28,height:28))
    var settings=MotionSettings()
    let book=RoutineBook((testing || benchmark) ? nil:prefs)
    var pendingTap: DispatchWorkItem?
    var raisedWalk=false
    var scheduleTimer:Timer?
    var manualSleep:Pose = .sleep
    var panel: SettingsController?
    var actionWallAge=0.0
    var status:NSStatusItem!, timer:Timer!, lib:Library!
    var skin=0, home=CGPoint.zero, width:CGFloat=144, pose=Pose.idle
    var ball:Ball?, pathEnd:CGFloat?, runClock=0.0, floor:CGFloat=0
    var age=0.0, nextIdle=12.0, gaze=0, still=5.0, prevMouse=CGPoint.zero
    var track=true, roam=true, pass=false, paused=false, sleeping=false, lastTime=0.0
    var previous = -1, photoIndex=0, restIndex=0
    var link:CADisplayLink?
    var selectedHz=0
    var screenHz=60
    var strideMotion=Stride()
    var head=HeadTurn()
    var classicWalk=false
    var boundsAtRun=CGRect.zero
    var leapRoom:CGFloat=0
    let yarn=YarnView(frame:NSRect(x:0,y:0,width:28,height:28))
    var probeStarted=0.0
    var sampleTimes=[Double]()
    var stamps=[Int]()
    var phaseCounter=0
    var slowClock=CommandLine.arguments.contains("--legacy-clock")
    var strideProgress:Double {
        // Make a full number of strides before a known turn so all paws are back down.
        if ball==nil,let goal=pathEnd {
            let leg=strideMotion.distance+abs(goal-home.x)
            let count=max(1,(leg/(width*(raisedWalk ? 0.62 : classicWalk ? 0.91:1.20))).rounded())
            return (strideMotion.distance*count/max(1,leg)).truncatingRemainder(dividingBy:1)
        }
        return Timeline.stridePhase(distance:strideMotion.distance,width:width,sprint:true)
    }
    var strideLift:Double {
        guard isSprint else{return 0}
        let phase=strideProgress
        let margin:CGFloat
        if let b=ball {
            margin=max(0,abs(b.x-home.x-width/2)-0.48*width)
        } else {margin=abs((pathEnd ?? home.x)-home.x)}
        let fraction=clamp(margin/(0.44*width),0,1)
        let weight=fraction*fraction*(3-2*fraction)
        return weight * Timeline.bound(phase:phase,frame:min(11,Int(phase*12)),width:width)
    }
    var isRunning:Bool {pose == .left || pose == .right}
    var isSprint:Bool {skin == 0 && !classicWalk && cat.press==nil && isRunning}
    var jumpCount:Int {lib.frames[.jump]!.count}
    var photoMode:Bool { false }
    var runBack:CGFloat?
    func refreshMenu(){ status?.menu=menu();panel?.sync() }
    func tap(_ click:Int,option:Bool) {
        if paused {paused=false;updateTimer()}
        if !option && skin==0 && trigger(click>1 ? .doubleClick:.click) {refreshMenu();return}
        if option {playBall()}
        else if click>1 {act(.jump)}

        else {act(.wave)}
        refreshMenu()
    }
    var size:CGSize { CGSize(width:width,height:width*208/192) }
    var screen:CGRect {
        let point=CGPoint(x:home.x+size.width/2,y:home.y+size.height/2)
        return (NSScreen.screens.first{$0.frame.contains(point)} ?? NSScreen.screens.first)?.visibleFrame ?? window.frame
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        if testing {
            if let i=CommandLine.arguments.firstIndex(of:"--test-pack") {
                guard i+1<CommandLine.arguments.count else {exit(2)}
                let sample=URL(fileURLWithPath:CommandLine.arguments[i+1])
                do {try CatStore.checkImport(sample);try CatStore.loadTest(sample)}
                catch {print("Invalid cat:",error);exit(2)}
            }
            test();return
        }
        if !benchmark && !sandboxPreferences,let id=Bundle.main.bundleIdentifier, let existing=NSRunningApplication.runningApplications(withBundleIdentifier:id).first(where:{$0.processIdentifier != ProcessInfo.processInfo.processIdentifier}) {
            existing.activate(options:[]); NSApp.terminate(nil);return
        }
        prefs.register(defaults:["track":true,"roam":true,"width":144.0])
        if !benchmark {settings=MotionSettings.read(from:prefs)}
        skin=skins.indices.contains(prefs.integer(forKey:"skin")) ? prefs.integer(forKey:"skin"):0
        width=clamp(prefs.double(forKey:"width"),84,240)
        track=prefs.bool(forKey:"track");roam=prefs.bool(forKey:"roam")
        pass=prefs.bool(forKey:"pass")
        restIndex=Int(clamp(Double(prefs.integer(forKey:"restIndex")),0,Double(Pose.restNames.count-1)))
        window.ignoresMouseEvents=pass
        if !benchmark {CatStore.restore()}
        lib=Library(skin)
        window.contentView=cat;cat.owner=self;cat.setAccessibilityLabel("\(CatStore.displayName)，右键打开互动菜单")
        toy.ignoresMouseEvents=true
        toy.contentView=yarn
        if benchmark {
            restIndex=0;skin=0;lib=Library(0);width=144;track=false;pass=true;roam=false
            let area=screen
            home=CGPoint(x:area.minX+36,y:area.minY+8)
            place()
            window.ignoresMouseEvents=true
            act(.wave);render();window.orderFrontRegardless()
            probeStarted=CACurrentMediaTime()
            updateTimer()
            DispatchQueue.main.asyncAfter(deadline:.now()+9) {
                if self.sampleTimes.isEmpty { print("NO DISPLAY CALLBACKS");exit(2) }
                self.finishProbe()
            }
            return
        }
        status=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image=CaramelSymbol.menuIcon()
        status.button?.toolTip="\(CatStore.displayName) · 右键小猫或点这里"
        status.menu=menu()
        if let val=prefs.string(forKey:"origin") {home=NSPointFromString(val);place()}else{resetPosition()}
        act(photoMode ? .idle:.wave); render(); window.orderFrontRegardless()
        NotificationCenter.default.addObserver(self,selector:#selector(screensChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        updateTimer()
        startScheduler()
        if skin==0 {_ = trigger(.launch)}
        if CommandLine.arguments.contains("--settings") || CommandLine.arguments.contains("--rules") {
            DispatchQueue.main.async { self.openSettings();if CommandLine.arguments.contains("--rules"){self.panel?.tab=2} }
        }
    }
    func updateTimer(){
        guard !testing else{return}
        if paused && pass {link?.isPaused=true;return}
        lastTime=CACurrentMediaTime()
        if benchmark && slowClock {
            if timer == nil {
                timer=Timer.scheduledTimer(withTimeInterval:1/30,repeats:true){[weak self] _ in self?.tick()}
                timer.tolerance=0.004
            }
            return
        }
        if link == nil {
            let l=window.displayLink(target:self,selector:#selector(refresh(_:)))
            link=l
            updateScreenClock()
            l.add(to:.main,forMode:.common)
            NotificationCenter.default.addObserver(self,selector:#selector(updateScreenClock),name:NSWindow.didChangeScreenNotification,object:window)
        }
        link?.isPaused=false
        requestCadence()
    }
    @objc func updateScreenClock(){
        screenHz=max(30,min(120,window.screen?.maximumFramesPerSecond ?? 60))
        selectedHz=0
        requestCadence()
    }
    @objc func refresh(_ l:CADisplayLink){ tick() }
    func requestCadence(){
        guard let link else{return}
        let idleTime=pose == .idle && age.truncatingRemainder(dividingBy:3.75)<2.35
        let lowPower=(idleTime || pose.isBed) && ball==nil && pathEnd==nil && cat.press==nil
        let hz=benchmark ? screenHz:(paused ? 12:lowPower ? 24:screenHz)
        if selectedHz != hz {
            selectedHz=hz
            let peak=Float(hz)
            link.preferredFrameRateRange=CAFrameRateRange(minimum:min(peak,60),maximum:peak,preferred:peak)
        }
    }
    func applicationWillTerminate(_ notification:Notification){ scheduleTimer?.invalidate();link?.invalidate();timer?.invalidate();if !testing && !benchmark && lib != nil {save()} }
    func save() {
        guard !testing && !benchmark else{return}
        prefs.set(NSStringFromPoint(home),forKey:"origin")
        prefs.set(skin,forKey:"skin");prefs.set(width,forKey:"width")
        prefs.set(track,forKey:"track");prefs.set(roam,forKey:"roam")
        prefs.set(pass,forKey:"pass");prefs.set(restIndex,forKey:"restIndex")
    }
    func move(_ point:CGPoint) { home=point; window.setFrameOrigin(point) }
    func place(on frame:CGRect?=nil) {
        let a=frame ?? screen
        home.x=clamp(home.x,a.minX,a.maxX-width)
        home.y=clamp(home.y,a.minY,a.maxY-size.height)
        window.setFrame(NSRect(origin:home,size:size),display:true)
    }
    @objc func screensChanged(){let keep=sleeping;cancelPlay();sleeping=keep;place();act(keep ? manualSleep:.idle);refreshMenu()}
    func resetPosition(){
        let a=NSScreen.screens.first?.visibleFrame ?? screen
        home=CGPoint(x:a.maxX-width-36,y:a.minY+8);place()
    }
    func act(_ state:Pose) {
        pose=state;age=0;actionWallAge=0;previous = -1;still=4
        if state != .look {head.ready=false}
        if state == .jump {leapRoom=max(0,screen.maxY-home.y-size.height)}
        requestCadence()
        scheduleIdle()
    }
    func cancelPlay(dropPending:Bool=false) {
        pendingTap?.cancel();pendingTap=nil
        let running=book.active
        if dropPending {book.clear()} else {book.finish()}
        resetMovement()
        if running {refreshMenu()}
    }
    func resetMovement() { raisedWalk=false;toy.orderOut(nil);ball=nil;pathEnd=nil;runBack=nil;runClock=0;sleeping=false;strideMotion=Stride();classicWalk=false }
    func playBall(){
        resetMovement()
        let a=screen, x=home.x+width/2
        floor=home.y+width*0.075;boundsAtRun=a
        ball=Ball(x:x,y:min(a.maxY-20,floor+width*0.6),dx:(x>a.midX ? -1:1)*min(520,a.width*0.38),dy:340)
        ball!.spin = -ball!.dx/30
        yarn.angle=0
        toy.setFrameOrigin(CGPoint(x:x-14,y:ball!.y-14))
        if !testing { toy.orderFrontRegardless() }
        act(.beg)
    }
    func run(_ dt:Double) {
        let steps=strideMotion.advance(dt)
        var pos=home.x
        var arrived=false
        var caught=false
        let area=boundsAtRun
        let field=CGRect(x:area.minX,y:floor,width:area.width,height:max(30,area.maxY-floor))
        for _ in 0..<steps {
            runClock += Stride.quantum
            if var b=ball {
                b.step(Stride.quantum,in:field)
                ball=b
                if runClock<0.24 {continue}
                let side:CGFloat=(b.x >= pos+width/2) ? 1:-1
                let reach=width*0.24
                let stretch=b.x-(pos+width/2)
                // Stay behind the ball until it descends within paw reach.
                let offset=side*min(reach,abs(stretch))
                pathEnd=clamp(b.x-width/2-offset,area.minX,area.maxX-width)
            }
            guard let goal=pathEnd else {continue}
            let before=pos
            pos=strideMotion.position(pos,toward:goal,width:width,chasing:ball != nil,pace:settings.pace*(raisedWalk ? 0.50:1))
            pos=clamp(pos,area.minX,area.maxX-width)
            if abs(pos-before)>0.0001 {
                let target:Pose=(pos>before) ? .right:.left
                if pose != target {act(target)}
            }
            if let b=ball {
                if abs(b.x-(pos+width/2))<=width*0.48 && b.y<=floor+width*0.32 {
                    arrived=true;caught=true;break
                }
                if pos==goal && pose != .beg {act(.beg)}
            } else if pos==goal {
                if let back=runBack {pathEnd=back;runBack=nil;runClock=0;strideMotion.distance=0;act(.idle)}
                else {arrived=true;break}
            }
        }
        home.x=pos
        if let b=ball {
            yarn.angle=b.angle
            if !testing {toy.setFrameOrigin(CGPoint(x:b.x-14,y:b.y-14))}
        }
        if arrived {
            resetMovement()
            if book.active && !caught { nextInRoutine() }
            else {act(caught ? .jump:.focus)}
        }
    }
    func tick() {
        let now=CACurrentMediaTime()
        let elapsed=max(0,now-lastTime);lastTime=now
        // A suspended display or a sleeping computer must not advance a whole play cycle.
        let dt=elapsed>0.25 ? 0:min(0.125,elapsed)
        if benchmark {probe(now)}
        requestCadence()
        let mouse=NSEvent.mouseLocation
        if cat.press==nil {
            let point=CGPoint(x:mouse.x-window.frame.minX,y:mouse.y-window.frame.minY)
            let ignore=pass || cat.current?.opaque(point,in:cat.bounds) != true
            if window.ignoresMouseEvents != ignore {window.ignoresMouseEvents=ignore}
        }
        if paused || !window.isVisible {return}
        if pendingTap != nil || (cat.press != nil && !cat.moved) {return}
        if skin==0 && !book.active && (pose == .idle || pose == .look) && !sleeping &&
            pathEnd==nil && ball==nil && cat.press==nil { playPendingRule() }
        advanceClocks(by:dt)
        if cat.press != nil {render();return}
        let d=CGPoint(x:mouse.x-home.x-width*0.48,y:mouse.y-home.y-size.height*0.63)
        let moved=hypot(prevMouse.x-mouse.x,prevMouse.y-mouse.y)>0.5
        prevMouse=mouse;still += dt
        if pathEnd != nil || ball != nil {run(dt)}
        else if pose == .idle || pose == .look {
            if moved {still=0}
            if track && (!photoMode || (5...7).contains(photoIndex)) && still<1.65 && hypot(d.x,d.y)>width*0.14 && hypot(d.x,d.y)<max(560,width*4) {
                if pose != .look {act(.look);still=0}
                gaze=head.follow(d,dt:dt,count:lib.frames[.look]!.count)
            } else if pose == .look {act(.idle)}
            else if shouldFireIdle { fireIdle() }
        } else if shouldFinishAction {finishAction()}
        render()
    }
    func duration()->Double { playback.duration }
    func frameIndex(_ n:Int)->Int {

        switch pose {
        case .look: return gaze%n
        case .left,.right:
            if ball != nil || pathEnd != nil {return min(n-1,Int(strideProgress*Double(n)))}
            return Int(age*Double(n)/(n==4 ? 0.46:0.78))%n
        default: return playback.frame(at:age,count:n)
        }
    }
    func jumpLift(frameCount n:Int) -> CGFloat {
        playback.lift(at:age,count:n,width:width,clearance:leapRoom)
    }
    func render(){
        let resting=(pose == .idle && restIndex>0 && restIndex != 5 && skin==0 && restIndex<Pose.restNames.count)
        let original=pose == .idle && skin==0 && restIndex==5
        let walkFrames=raisedWalk ? lib.upright[pose] : (isSprint ? lib.chase[pose]:nil)
        let frames=resting ? lib.rests:(original ? lib.originalBlink:(walkFrames ?? lib.frames[pose]!))
        let i=resting ? restIndex-(restIndex>5 ? 2:1):frameIndex(frames.count)
        if previous != i {
            previous=i;cat.current=frames[i];cat.pixel=skin==0;cat.needsDisplay=true
        }
        if benchmark {stamps.append(i)}
        var lift=pose == .jump ? jumpLift(frameCount:frames.count):0
        if isSprint {lift=strideLift}
        let target=CGPoint(x:home.x,y:home.y+min(lift,isSprint ? max(0,boundsAtRun.maxY-size.height-home.y):leapRoom))
        if !testing && cat.press==nil {
            let origin=window.frame.origin
            if abs(target.x-origin.x)>=0.49 || abs(target.y-origin.y)>=0.49 {window.setFrameOrigin(target)}
        }
    }
    func menu()->NSMenu {
        let m=NSMenu()
        func add(_ label:String,_ cmd:String,_ on:Bool=false, _ parent:NSMenu?=nil) -> NSMenuItem {
            let item=NSMenuItem(title:label,action:#selector(choose(_:)),keyEquivalent:"")
            item.target=self;item.representedObject=cmd;item.state=on ? .on:.off;(parent ?? m).addItem(item);return item
        }
        func sub(_ s:String)->NSMenu {
            let child=NSMenu(title:s)
            m.addItem(withTitle:s,action:nil,keyEquivalent:"").submenu=child
            return child
        }
        func action(_ text:String,_ id:String,_ flag:Bool=false){_ = add(text,id,flag)}
        let intro=m.addItem(withTitle:CatStore.displayName+"  ·  焦糖像素",action:nil,keyEquivalent:"")
        intro.isEnabled=false
        m.addItem(.separator())
        action("导入猫咪…","importCat")
        let cats=sub("我的猫咪")
        _=add(CatStore.builtin,"builtinCat",CatStore.active == nil,cats)
        for (id,name) in CatStore.list(){_=add(name,"switchCat."+id,CatStore.active==id,cats)}
        m.addItem(.separator())
        action("抛毛线球　⌥ 单击","ball")
        action("跑一圈","run")
        if skin==0 {
            action("沿桌散步","walk")
            action("翘尾散步","tailWalk")
            if book.active {action("停止当前组合","stopRule")}
            let routines=sub("动作组合")
            for r in book.rules { _=add(r.title,"routine."+r.id.uuidString,book.playing==r.id,routines) }
            routines.addItem(.separator())
            _=add("编辑触发规则…","ruleSettings",false,routines)
        }
        action(sleeping ? "叫醒\(CatStore.displayName)":"睡一会儿","nap")
        if skin==0 {
            for (category,poses) in Pose.groups.prefix(3) {
                let group=sub(category)
                for p in poses { _=add(p.title,"do."+p.rawValue,false,group) }
                if category=="休息与睡觉" {
                    let naps=NSMenu(title:"保持睡姿")
                    group.addItem(withTitle:"保持睡姿",action:nil,keyEquivalent:"").submenu=naps
                    for p in Pose.beds { _=add(p.title,"nap."+p.rawValue,sleeping && manualSleep==p,naps) }
                }
            }
            let forms=sub("休息姿势")
            for (i,title) in Pose.restNames.enumerated(){_=add(title,"rest."+String(i),i==restIndex,forms)}
        }
        let acts=sub("小动作")
        for p in [Pose.wave,.jump,.knead,.groom,.beg,.focus,.sad,.idle] { _=add(p.title,"do."+p.rawValue,false,acts) }
        m.addItem(.separator())
        let sizes=sub("大小")
        for i in [96,120,144,176,208,240] { _=add(String(i)+" 点","size."+String(i),Int(width)==i,sizes) }
        action(photoMode ? "侧卧时跟随指针":"目光跟随","track",track)
        action(photoMode ? "自动换照片":"偶尔自己玩","roam",roam)
        action("鼠标穿透","pass",pass)
        action(paused ? "继续活动":"暂停动画","pause")
        action("回到主屏右下角","reset")
        m.addItem(.separator())
        let open=add("设置…","settings")
        open.keyEquivalent=",";open.keyEquivalentModifierMask=[.command]
        open.image=NSImage(systemSymbolName:"gearshape",accessibilityDescription:nil)
        action("退出\(CatStore.displayName)","quit")
        return m
    }
    @objc func choose(_ item:NSMenuItem) {
        guard let c=item.representedObject as? String else{return}
        performCommand(c)
    }
    func performCommand(_ c:String) {
        if c=="importCat" {pickCat();return}
        if c=="builtinCat" || c.hasPrefix("switchCat.") {
            do {
                if c=="builtinCat" {CatStore.reset()} else {try CatStore.select(String(c.dropFirst(10)))}
                reloadCat()
            } catch {showImportError(error)}
            return
        }
        if c=="settings" {openSettings();return}
        if c=="ruleSettings" {openSettings();panel?.tab=2;return}
        if c=="stopRule" {stopRoutine();return}
        if c.hasPrefix("routine."),let r=book.rules.first(where:{"routine."+$0.id.uuidString==c}) {startRoutine(r,manual:true);return}
        if c=="quit" { NSApp.terminate(nil);return }
        switch c {
        case "track":track.toggle();if pose == .look {act(.idle)}
        case "roam":roam.toggle();scheduleIdle()
        case "pass":pass.toggle();window.ignoresMouseEvents=pass
        case "pause":paused.toggle();book.waiting=[];pendingTap?.cancel();pendingTap=nil
        default:
            let wasSleeping=sleeping,wasPaused=paused
            cancelPlay(dropPending:c.hasPrefix("style.") || c.hasPrefix("nap"));paused=false
            let arg=String(c.split(separator:".").last ?? "")
            if c.hasPrefix("style."),let i=Int(arg),skins.indices.contains(i) {
                skin=i;lib=Library(i);if skin != 0 {manualSleep = .sleep};act(photoMode ? .idle:.wave)
            } else if c.hasPrefix("rest."),let i=Int(arg),Pose.restNames.indices.contains(i) {restIndex=i;act(.idle)
            } else if c.hasPrefix("size."),let w=Double(arg) {
                let frame=screen;home.x += (width-w)/2;width=clamp(w,84,240);place(on:frame);act(.idle)
            } else if c.hasPrefix("do."),let p=Pose(rawValue:arg),lib.frames[p] != nil {act(p)}
            else if c=="reset"{resetPosition();act(.wave)}
            else if c=="ball"{playBall()}
            else if Routine.move.contains(c){ startMovement(c) }
            else if c=="nap"{sleeping = !wasSleeping;manualSleep = .sleep;act(sleeping ? .sleep:.wave)}
            else if c.hasPrefix("nap."), let p=Pose(rawValue:arg),p.isBed,skin==0 {
                sleeping=true;manualSleep=p;act(p)
            }
            if c.hasPrefix("size.") || c.hasPrefix("style.") || c=="reset" {
                sleeping=wasSleeping;paused=wasPaused
                if sleeping {act(manualSleep)} else if paused {act(.idle)}
            }
        }
        updateTimer();render();save();refreshMenu()
    }
    func testFrames(){
        var all=Array(lib.frames.values).flatMap{$0}+lib.rests
        all += lib.upright.values.flatMap{$0}
        all += lib.originalBlink
        all += lib.chase.values.flatMap{$0}
        let bounds=NSRect(x:0,y:0,width:192,height:208)
        var minMargin=208, shifted=0
        for f in all {
            let dy=f.yOffset
            if dy != 0 { shifted+=1 }
            // Sample every scanline, including each side of the moved silhouette.
            var maxY = -1
            for y in 0..<208 {
                let row=y+dy
                for x in stride(from:0,to:192,by:4) {
                    let solid=(f.rep.colorAt(x:x,y:y)?.alphaComponent ?? 0)>0.16
                    if solid {
                        maxY=max(maxY,row)
                        minMargin=min(minMargin,min(row,207-row))
                    }
                    if dy != 0 {
                        let point=NSPoint(x:CGFloat(x)+0.5,y:207.5-CGFloat(row))
                        precondition(f.opaque(point,in:bounds)==solid, "Offset hit test failed")
                    }
                }
            }
            precondition(maxY>0)
            for side in [96.0,144.0,208.0,240.0] {
                let area=NSRect(x:0,y:0,width:side,height:side*208/192)
                precondition(abs(f.drawingRect(in:area).minY + CGFloat(dy)*side/192)<0.0001)
            }
        }
        precondition(minMargin>=3)
        act(.jump)
        let n=lib.frames[.jump]!.count
        var peak=0.0
        for k in 0...1200 {
            age=duration()*Double(k)/1200
            let index=frameIndex(n)
            precondition((0..<n).contains(index))
            let lift=jumpLift(frameCount:n)
            precondition(lift >= 0 && lift <= width*0.78)
            if n>1 && (index==0 || index>=n-1 || (skin==0 && (index<3 || index>=9))) {
                precondition(lift<0.00001,"Contact frame floating")
            }
            peak=max(peak,lift)
        }
        precondition(peak>0)
        if skin==0 {
            age=Timeline.landing
            precondition(jumpLift(frameCount:n)<0.00001)
        }
        print(skins[skin], "vertical margin (px)", minMargin, "calibrated slots", shifted, "jump OK")
    }
    func test(){
        for n in [8,16] {
            for k in 0..<n {
                let angle=Double(k)*2*Double.pi/Double(n)
                precondition(direction(.init(x:sin(angle),y:cos(angle)),n)==k)
            }
        }
        window.contentView=cat;cat.owner=self;resetPosition()
        for i in skins.indices {
            performCommand("style."+String(i))
            testFrames()
            var total=lib.chase.values.reduce(0){$0+$1.count}
            for p in Pose.allCases where lib.frames[p] != nil {
                act(p)
                let frames=lib.frames[p]!
                for f in frames{
                    precondition(!f.opaque(.zero,in:cat.bounds))
                    precondition((1...9).contains { y in (1...9).contains { x in
                        f.opaque(CGPoint(x:cat.bounds.width*CGFloat(x)/10,y:cat.bounds.height*CGFloat(y)/10),in:cat.bounds)
                    }}, "Empty sprite")
                }
                for step in 0..<400 {age=Double(step)/30;gaze=step;render()}
                total += frames.count
            }
            print(names[i],total,"frames OK")
            for c in ["nap","nap","size.96","size.208","pass","pass","pause","pause","reset","run","ball"] {
                performCommand(c)
                if c=="run" || c=="ball" {
                    let start=home
                    var elapsed=0.0
                    while ball != nil || pathEnd != nil {run(1/30);elapsed+=1/30;precondition(elapsed<90)}
                    if c=="ball"{precondition(pose == .jump && elapsed<11)}
                    if c=="run"{precondition(start==home)};print(c,elapsed)
                }
            }
            precondition(!sleeping && !pass && !paused)
            if skin==0 {for n in [1,2,3,4,5,0] {performCommand("rest."+String(n));precondition(restIndex==n)}}
            performCommand("nap");performCommand("pause");screensChanged();performCommand("size.144")
            precondition(sleeping && paused);performCommand("pause");performCommand("nap")
            tap(1,option:false);precondition(pose == .wave)
            tap(2,option:false);precondition(pose == .jump)
            move(CGPoint(x:-100000,y:-100000));screensChanged()
            precondition(screen.contains(window.frame))
            resetPosition()
            _ = menu()
        }
        testPhysicalTime()
        checkActionPlayback()
        testSettings()
        checkSchedule()
        checkLife()
        print("PASS");NSApp.terminate(nil)
    }
}
let app=NSApplication.shared
let pet=Pet()
app.setActivationPolicy(.accessory)
app.delegate=pet
app.run()
