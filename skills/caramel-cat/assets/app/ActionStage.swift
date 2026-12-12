import SwiftUI
import QuartzCore

/// Preview has its own time origin. Scrubbing speed never restarts or seeks the desktop cat.
struct StageClock {
    var position=0.0
    var last=CACurrentMediaTime()
    var rate=1.0
    var paused=false
    func elapsed(at now:Double) -> Double {
        position + (paused ? 0:max(0,now-last)*rate)
    }
    mutating func apply(speed:Double,playing:Bool,now:Double) {
        position=elapsed(at:now)
        last=now
        rate=speed
        paused = !playing
    }
}

struct SunnyStage:View {
    @Environment(\.colorScheme) private var scheme
    private var dark:Bool {scheme == .dark}
    var body: some View {
        Canvas { context, size in
            let w=size.width,h=size.height
            let floor=h-37
            let wall = dark ? [Color(rgb:0x343345),Color(rgb:0x49455d)] : [Color(rgb:0xF4E4CD),Color(rgb:0xE9CEB1)]
            let wood = dark ? [Color(rgb:0x56464a),Color(rgb:0x40343a)] : [Color(rgb:0xE9C69F),Color(rgb:0xF6D9B7)]
            let rect=CGRect(origin:.zero,size:size)
            context.fill(Path(rect),with:.linearGradient(Gradient(colors:wall),startPoint:.zero,endPoint:.init(x:w,y:h)))
            context.fill(Path(CGRect(x:0,y:floor,width:w,height:37)),with:.linearGradient(Gradient(colors:wood),startPoint:.init(x:0,y:floor),endPoint:.init(x:0,y:h)))
            context.fill(Path(CGRect(x:0,y:floor,width:w,height:1)),with:.color(.black.opacity(0.09)))
            context.drawLayer { light in
                light.addFilter(.blur(radius:6))
                for pane in 0..<3 {
                    for row in 0..<2 {
                        let start=CGFloat(pane)*w*0.29+w*0.21
                        let y0=row==0 ? -10:h*0.4
                        let y1=row==0 ? h*0.4-14:h+18
                        let points=[CGPoint(x:start-0.53*y0,y:y0),CGPoint(x:start+w*0.26-0.53*y0,y:y0),
                                    CGPoint(x:start+w*0.26-0.53*y1,y:y1),CGPoint(x:start-0.53*y1,y:y1)]
                        var p=Path();p.addLines(points);p.closeSubpath()
                        light.fill(p,with:.color(dark ? Color(rgb:0xBBCAFF).opacity(0.105):Color(rgb:0xFFF8E1).opacity(0.60)))
                    }
                }
            }
        }.accessibilityHidden(true)
    }
}

struct ActionStage: View {
    let images:[Frame]
    let track:ActionPlayback
    let rate:Double
    let repeats:Int
    @State private var clock=StageClock()
    @State private var playing=true
    @Environment(\.accessibilityReduceMotion) var reduced
    private var heroSize: CGFloat {track.pose == .jump ? 114:166}
    var body:some View {
        ZStack {
            SunnyStage()
            TimelineView(.animation(minimumInterval:track.pose == .jump ? 1.0/90:1.0/60,paused:!playing)) { _ in
                let elapsed=clock.elapsed(at:CACurrentMediaTime())
                let hold=(track.pose == .idle || track.pose.isBed) ? 0.0 : 0.42*rate
                let phase=elapsed.truncatingRemainder(dividingBy:track.duration+hold)
                let shown=min(phase,max(0,track.duration-1e-6))
                let idx=track.frame(at:shown,count:images.count)
                let y=track.lift(at:shown,count:images.count,width:heroSize,clearance:75)
                let frame=images[idx]
                ZStack(alignment:.bottom) {
                    Ellipse().fill(Color(rgb:0x623923).opacity(0.20-0.12*y/75))
                        .frame(width:heroSize*0.69,height:9).blur(radius:4+y*0.04).offset(y:-15)
                    Image(nsImage:frame.image).resizable().interpolation(.high)
                        .frame(width:heroSize,height:heroSize*208/192)
                        .offset(y:-7-y+CGFloat(frame.yOffset)*heroSize/192)
                }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottom)
                .overlay(alignment:.topLeading){
                    if repeats>1 {
                        let current=min(repeats,Int(shown/track.cycle)+1)
                        Text("第 \(current) / \(repeats) 轮").font(.system(size:11,weight:.medium)).monospacedDigit()
                            .padding(.horizontal,9).padding(.vertical,5)
                            .background(.regularMaterial,in: Capsule()).padding(12)
                    }
                }.accessibilityElement(children:.ignore).accessibilityLabel(track.pose.shortName+"动画预览")
            }.allowsHitTesting(false)
        }
        .frame(height:224)
        .overlay(alignment:.bottomTrailing){
            HStack(spacing:6){
                Button {
                    clock=StageClock(rate:rate);playing=true
                } label:{ Image(systemName:"arrow.counterclockwise").frame(width:28,height:28) }
                    .help("重新播放预览").accessibilityLabel("重新播放预览")
                Button {
                    playing.toggle();clock.apply(speed:rate,playing:playing,now:CACurrentMediaTime())
                } label:{Image(systemName:playing ? "pause.fill":"play.fill").frame(width:28,height:28)}
                    .help(playing ? "暂停预览":"播放预览").accessibilityLabel(playing ? "暂停预览":"播放预览")
            }.font(.system(size:12,weight:.semibold)).buttonStyle(.plain).padding(.horizontal,5)
                .padding(.vertical,3).background(.regularMaterial,in:Capsule()).padding(11)
        }.clipShape(RoundedRectangle(cornerRadius:16,style:.continuous))
        .overlay(RoundedRectangle(cornerRadius:16).stroke(Color.primary.opacity(0.065),lineWidth:1))
        .onAppear{
            playing = !reduced
            clock=StageClock(rate:rate,paused:reduced)
        }
        .onChange(of:rate){ _, r in clock.apply(speed:r,playing:playing,now:CACurrentMediaTime()) }
        .onChange(of:repeats){ _, _ in clock=StageClock(rate:rate,paused:!playing) }
    }
}
