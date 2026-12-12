import Foundation

/// Independent of the presentation clock. Integrate gravity, impulses and friction at 240 Hz.
struct Ball {
    var x,y,dx,dy:CGFloat
    var angle:CGFloat=0
    var spin:CGFloat=0
    var grounded=false
    var impacts=0
    static let radius:CGFloat=14
    mutating func step(_ dt:CGFloat,in area:CGRect) {
        let r=Self.radius,g=1260.0, floor=area.minY+r
        let xBefore=x
        if grounded {
            let damping=exp(-2.15*dt)
            x += dx*(1-damping)/2.15
            dx *= damping
            if abs(dx)<0.25 {dx=0}
            y=floor
        } else {
            x += dx*dt
            y += dy*dt-0.5*g*dt*dt
            dy -= g*dt
        }
        if x < area.minX+r || x > area.maxX-r {
            x=clamp(x,area.minX+r,area.maxX-r)
            dx *= -0.68
        }
        if y>area.maxY-r { y=area.maxY-r; dy = -abs(dy)*0.62 }
        if !grounded && y<=floor && dy<0 {
            impacts += 1
            y=floor
            dy = -dy*0.56
            dx *= 0.81
            if dy<38 {dy=0;grounded=true}
            spin += (-dx/r-spin)*0.55
        }
        if grounded {angle -= (x-xBefore)/r}
        else {angle += spin*dt}
    }
}

/// Travel in desktop points. Animation phases use arc length, so slowing the cat also slows its paws.
struct Stride {
    var speed:CGFloat=0
    var distance:CGFloat=0
    var remainder:Double=0
    static let quantum=1.0/240
    mutating func advance(_ dt:Double) -> Int {
        remainder += dt
        let steps=Int((remainder+1e-10)/Self.quantum)
        remainder -= Double(steps)*Self.quantum
        return max(0,steps)
    }
    mutating func position(_ x:CGFloat, toward goal:CGFloat, width:CGFloat, chasing:Bool, pace:Double=1) -> CGFloat {
        let span=goal-x
        let accel=max(1100,width*(chasing ? 12:9))*pace*pace
        let limit=max(180,width*(chasing ? 2.35:1.95))*pace
        let desired=min(limit,sqrt(2*accel*abs(span))) * (span<0 ? -1:1)
        let next=speed+clamp(desired-speed,-accel*Self.quantum,accel*Self.quantum)
        let dx=0.5*(speed+next)*Self.quantum
        let reaches=abs(span)<0.001 || (span*dx>=0 && abs(dx)>=abs(span))
        let delta=reaches ? span:dx
        distance += abs(delta)
        speed=reaches ? 0:next
        return x+delta
    }
}

enum Timeline {
    static let wave:[Double]  = [70,64,52,52,60,78,92,67,70,56,60,93]
    static let groom:[Double] = [78,68,64,72,88,65,74,95,82,74,66,94]
    static let knead:[Double] = [72,58,52,69,83,74,72,58,52,69,83,74]
    // Last stance pose, six airborne poses, first contact and relaxation.
    static let jump:[Double]  = [66,87,65,54,59,67,68,57,55,53,86,93]
    static let takeoff=jump.prefix(3).reduce(0,+)/1000
    static let landing=jump.prefix(9).reduce(0,+)/1000
    static let jumpCenterY:[CGFloat]=[137,146,133,116,100,114,126,128,115,130,137,135]
    static let dashCenterY:[CGFloat]=[158,154,150,151,149,157,153,144,147,151,153,157]
    static func frame(_ ms:[Double],time:Double,loop:Bool=false)->Int {
        let total=ms.reduce(0,+)
        var remaining=max(0,time*1000)
        if loop {remaining=remaining.truncatingRemainder(dividingBy:total)}
        for (i,value) in ms.enumerated(){
            remaining -= value
            if remaining < -1e-7 {return i}
        }
        return ms.count-1
    }
    static func arc(_ t:Double)->CGFloat {
        let u=clamp(t,0,1)
        return 4*u*(1-u)
    }
    static func leap(time:Double,frame:Int,width:CGFloat,clearance:CGFloat)->CGFloat{
        guard (3...8).contains(frame) else {return 0}
        let phase=(time-takeoff)/(landing-takeoff)
        let midline=jumpCenterY[2]+(jumpCenterY[9]-jumpCenterY[2])*phase
        // Register each airborne drawing by torso mass, then follow a ballistic path.
        let offset=(jumpCenterY[frame]-midline)*width/192
        let peak=min(max(0,clearance-width*0.025),width*0.61)
        return clamp(arc(phase)*peak+offset,0,max(0,clearance))
    }
    static func stridePhase(distance:CGFloat,width:CGFloat,sprint:Bool)->Double {
        (distance/(width*(sprint ? 1.20:0.91))).truncatingRemainder(dividingBy:1)
    }
    static func bound(phase:Double,frame:Int,width:CGFloat)->CGFloat {
        guard (3...7).contains(frame) else {return 0}
        let u=(phase*12-3)/5
        let mid=dashCenterY[2]+(dashCenterY[8]-dashCenterY[2])*u
        return max(0,(arc(u)*15 + dashCenterY[frame]-mid)*width/192)
    }
}

/// Follow the shortest angular path across the 0/360 boundary, with a small hysteresis band.
struct HeadTurn {
    var radians=0.0
    var slot=0
    var ready=false
    static func wrap(_ x:Double)->Double { atan2(sin(x),cos(x)) }
    mutating func follow(_ point:CGPoint,dt:Double,count:Int)->Int {
        let target=atan2(point.x,point.y)
        let spacing=Double.pi*2/Double(count)
        if !ready {
            ready=true
            radians=target
            slot=direction(point,count)
        } else {
            let difference=Self.wrap(target-radians)
            radians=Self.wrap(radians+clamp(difference*(1-exp(-dt/0.055)),-dt*11,dt*11))
            let gap=Self.wrap(radians-Double(slot)*spacing)
            if abs(gap)>spacing*0.58 {
                slot=(slot + (gap>0 ? 1:-1) + count)%count
            }
        }
        return slot
    }
}
