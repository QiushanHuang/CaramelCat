import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red:Double(rgb>>16 & 255)/255,green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255)
    }
}
struct StudioColors {
    var scheme:ColorScheme
    private var dark:Bool {scheme == .dark}
    var accent:Color {Color(rgb:dark ? 0xF3AA7F:0xA84C29)}
    var paper:Color {Color(rgb:dark ? 0x282524:0xFCFAF7)}
    var muted:Color {Color(rgb:dark ? 0x221F1F:0xF5F0E9)}
    var selected:Color {Color(rgb:dark ? 0x583A2A:0xF8E1D0)}
    var card:Color {Color(rgb:dark ? 0x332F2E:0xFFFEFC)}
    var line:Color {Color.primary.opacity(0.09)}
    var ink:Color {Color(rgb:dark ? 0xF6EEE6:0x352C26)}
}
func speedText(_ speed:Double)->String {
    let num=String(format:"%.2f",locale:Locale(identifier:"en_US_POSIX"),speed)
    return (num.hasSuffix(".00") ? String(num.dropLast(3)):num.hasSuffix("0") ? String(num.dropLast()):num)+"×"
}
func secondsText(_ seconds:Double)->String {
    String(format:"%.2f 秒",locale:Locale(identifier:"en_US_POSIX"),seconds)
}

struct SettingsRoot:View {
    @ObservedObject var model:SettingsController
    @Environment(\.colorScheme) var scheme
    private var tab:Int {model.tab}
    @State private var action=Pose.tailRaise
    private var c:StudioColors {StudioColors(scheme:scheme)}
    var body:some View {
        VStack(spacing:0) {
            ZStack {
                HStack(spacing:6){
                    Text("\(CatStore.displayName)").font(.system(size:16,weight:.bold,design:.rounded))
                    Text("设置").foregroundStyle(.secondary)
                    Spacer()
                }.padding(.leading,83)
                HStack(spacing:3){
                    tabButton("动作节奏","waveform",0)
                    tabButton("日常陪伴","pawprint.fill",1)
                    tabButton("动作规则","list.bullet.rectangle",2)
                }.padding(3).background(c.line.opacity(0.67),in:Capsule())
                HStack {
                    Spacer()
                    Button {model.panelWindow?.performClose(nil)} label:{
                        Text("完成").fontWeight(.medium).frame(width:57,height:26)
                            .background(c.card,in:Capsule())
                            .overlay(Capsule().stroke(c.line))
                    }.buttonStyle(.plain).keyboardShortcut(.defaultAction)
                        .help("设置自动保存，关闭窗口")
                }.padding(.trailing,20)
            }.frame(height:57)
            Divider()
            if tab==0 && !model.pet.photoMode {
                HStack(spacing:0) {
                    ActionList(model:model,action:Binding(get:{model.pet.skin != 0 && action.isNew ? .knead:action},set:{action=$0}),c:c).frame(width:233).background(c.muted)
                    Divider()
                    ActionDetail(model:model,pose:model.pet.skin != 0 && action.isNew ? .knead : action,c:c)
                }
            }else if tab==1{
                CompanionView(model:model,c:c)
            }else{RulesPage(model:model,c:c)}
        }.frame(width:852,height:622).background(c.paper)
            .foregroundStyle(c.ink).tint(c.accent).font(.system(size:13))
            .environment(\.locale,Locale(identifier:"zh_CN"))
            .onExitCommand{model.panelWindow?.performClose(nil)}
    }
    func tabButton(_ text:String,_ symbol:String,_ index:Int)->some View {
        Button {model.tab=index} label:{
            Label(text,systemImage:symbol).labelStyle(.titleAndIcon).font(.system(size:13,weight:.medium))
                .foregroundStyle(tab==index ? c.accent:c.ink.opacity(0.76))
                .frame(width:108,height:29).contentShape(Capsule())
                .background(tab==index ? c.card : .clear,in:Capsule())
        }.buttonStyle(.plain)
            .accessibilityAddTraits(tab==index ? .isSelected:[])
    }
}

struct ActionList:View {
    @ObservedObject var model:SettingsController
    @Binding var action:Pose
    let c:StudioColors
    private func icon(_ p:Pose)->NSImage {
        guard let frames=model.pet.lib.frames[p] else{return NSImage()}
        let fraction:Double
        switch p {
        case .tailRaise: fraction=0.92
        case .knead: fraction=0.24
        case .groom: fraction=0.63
        case .idle: fraction=0.35
        case .sad: fraction=0.43
        case .focus: fraction=0.76
        default: fraction=0.50
        }
        return frames[Int(Double(frames.count)*fraction)].image
    }
    var body:some View {
        VStack(spacing:4) {
            ScrollView {
             LazyVStack(alignment:.leading,spacing:4) {
              ForEach(Pose.groups.indices,id:\.self){ idx in
               let group=Pose.groups[idx]
               if model.pet.skin == 0 || idx>=2 {
                Text(group.0).font(.system(size:11,weight:.semibold)).foregroundStyle(.secondary).padding(.leading,10).padding(.vertical,4)
                ForEach(group.1.filter{model.pet.skin==0 || !$0.isNew},id:\.self){ p in
                Button {action=p} label:{
                    HStack(spacing:9) {
                        Image(nsImage:icon(p)).resizable().interpolation(.high).frame(width:39,height:42).offset(y:-1)
                        Text(p.shortName).fontWeight(action==p ? .semibold:.medium).lineLimit(1)
                        Spacer(minLength:2)
                        Text(speedText(model.pet.settings.rate(p))).font(.system(size:12,weight:.medium,design:.rounded))
                            .monospacedDigit().foregroundStyle(action==p || model.pet.settings.rate(p) != 1 ? c.accent:c.ink.opacity(0.55))
                    }.padding(.leading,8).padding(.trailing,13).frame(height:47).contentShape(Rectangle())
                        .background(action==p ? c.selected : .clear, in:RoundedRectangle(cornerRadius:11))
                }.buttonStyle(.plain).accessibilityLabel(p.shortName)
                    .accessibilityValue(speedText(model.pet.settings.rate(p)))
                    .accessibilityAddTraits(action==p ? .isSelected:[])
            }
               }
              }
             }
            }
            Divider().padding(.horizontal,6)
            Button {model.restoreActions()} label:{
                Label("恢复全部动作默认值",systemImage:"arrow.counterclockwise")
                    .font(.system(size:12)).foregroundStyle(.secondary).frame(maxWidth:.infinity).frame(height:35)
            }.buttonStyle(.plain)
        }.padding(.horizontal,12).padding(.top,13).padding(.bottom,13)
    }
}

struct ActionDetail:View {
    @ObservedObject var model:SettingsController
    let pose:Pose
    let c:StudioColors
    var pet:Pet {model.pet}
    var value:MotionSettings {pet.settings}
    var speed:Double {value.rate(pose)}
    var count:Int {value.count(pose)}
    var tracking:ActionPlayback { ActionPlayback(pose:pose,skin:pet.skin,repetitions:count) }
    var rate:Binding<Double> {
        Binding(get:{speed},set:{v in model.update{$0.setRate(v,for:pose)}})
    }
    var subtitle:String {
        let duration=secondsText(tracking.duration/speed)
        if pose.isBed {return "呼吸一轮约 "+duration+"  ·  自动休息 "+String(value.autoSleep)+" 秒"}
        if pose == .idle {return "每 "+duration+" 眨眼一次"}
        if count>1 {return "\(count) 轮约 "+duration}
        return "每次约 "+duration
    }
    var body:some View {
        VStack(alignment:.leading,spacing:0){
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text(pose.shortName).font(.system(size:23,weight:.bold))
                    Text(names[pet.skin]+"   ·   "+subtitle).font(.system(size:12)).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer()
                Button {model.play(pose)}label:{
                    Label("在桌面播放",systemImage:"play.fill").font(.system(size:13,weight:.semibold))
                        .padding(.horizontal,15).frame(height:32)
                        .foregroundStyle(Color.white).background(Color(rgb:0xAB4E2B),in:Capsule())
                }.buttonStyle(.plain).help("在桌面上的\(CatStore.displayName)播放当前动作，会结束正在进行的互动")
            }.frame(height:54)
            if let frames=pet.lib.frames[pose],!frames.isEmpty {
                ActionStage(images:frames,track:tracking,rate:speed,repeats:count)
                    .id("\(pet.skin)/\(pose.rawValue)").padding(.top,13)
            }
            HStack(spacing:10){
                Text("播放速度").font(.system(size:14,weight:.semibold))
                Text(speedText(speed)).font(.system(size:17,weight:.bold,design:.rounded)).foregroundStyle(c.accent).monospacedDigit()
                Spacer()
                Button {model.update{$0.reset(pose)}} label:{
                    Label("重置此动作",systemImage:"arrow.counterclockwise").font(.system(size:12)).foregroundStyle(.secondary)
                }.buttonStyle(.plain)
            }.padding(.top,22)
            HStack(spacing:11){
                Image(systemName:"tortoise.fill").foregroundStyle(.secondary)
                Slider(value:rate,in:MotionSettings.speeds,step:0.05)
                    .accessibilityLabel(pose.shortName+"播放速度").accessibilityValue(speedText(speed))
                Image(systemName:"hare.fill").foregroundStyle(.secondary)
            }.frame(height:40)
            HStack(spacing:7){
                ForEach([0.25,0.5,0.75,1,1.25,1.5,2],id:\.self){ v in
                    Button {rate.wrappedValue=v} label:{
                        Text(speedText(v)).monospacedDigit().font(.system(size:12,weight:.medium,design:.rounded))
                            .frame(maxWidth:.infinity).frame(height:28)
                            .foregroundStyle(v==speed ? c.accent:c.ink)
                            .background(v==speed ? c.selected:c.card,in:RoundedRectangle(cornerRadius:8))
                            .overlay(RoundedRectangle(cornerRadius:8).stroke(v==speed ? c.accent.opacity(0.5):c.line))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("设为 "+speedText(v))
                        .accessibilityAddTraits(v==speed ? .isSelected:[])
                }
            }
            if pose != .jump && pose != .idle {
                HStack {
                    if let fixed=Pose.fixed.firstIndex(of:pose) {
                        Button(pet.restIndex==fixed+6 ? "取消休息定格":"设为休息定格"){
                            model.command("rest."+String(pet.restIndex==fixed+6 ? 0:fixed+6))
                        }.buttonStyle(.link)
                    }
                    Spacer()
                    Toggle("加入空闲随机",isOn:model.membership(pose)).toggleStyle(.checkbox)
                }.padding(.top,14)
            }
            Spacer(minLength:10)
            Divider()
            HStack(spacing:8){
                if pose.allowsRepeats {
                    Text("每次播放").fontWeight(.medium)
                    Spacer()
                    CountControl(value:Binding(get:{count},set:{n in model.update{$0.setCount(n,for:pose)}}),
                                 bounds:1...8,step:1,unit:"轮",label:pose.shortName+"轮数",c:c)
                } else if pose.isBed {
                    Text("自动打盹时长").fontWeight(.medium)
                    Spacer()
                    CountControl(value:Binding(get:{value.autoSleep},set:{n in model.update{$0.autoSleep=n}}),
                                 bounds:3...90,step:1,unit:"秒",label:"自动打盹时长",c:c)
                } else if pose == .jump {
                    Text("加入自动活动").fontWeight(.medium)
                    Spacer()
                    Toggle("",isOn:model.membership(.jump)).labelsHidden().toggleStyle(.switch).accessibilityLabel("自动扑跳")
                } else {
                    Text("休息姿势").fontWeight(.medium)
                    Spacer()
                    if pet.skin==0 {
                        Picker("休息姿势",selection: Binding(get:{pet.restIndex},set:{model.command("rest."+String($0))})) {
                            ForEach(Array(Pose.restNames.enumerated()),id:\.offset){ i,name in Text(name).tag(i) }
                        }.labelsHidden().frame(width:150)
                    }else{Text("自然眨眼").foregroundStyle(.secondary)}
                }
            }.frame(height:63)
        }.padding(.horizontal,24).padding(.top,19).padding(.bottom,7)
    }
}

struct CountControl:View {
    @Binding var value:Int
    let bounds:ClosedRange<Int>
    let step:Int
    let unit:String
    let label:String
    let c:StudioColors
    var body:some View {
        HStack(spacing:4){
            Button{value=max(bounds.lowerBound,value-step)}label:{
                Image(systemName:"minus").frame(width:28,height:29).contentShape(Rectangle())
            }.disabled(value<=bounds.lowerBound).accessibilityLabel("减少"+label)
            Text("\(value) "+unit).monospacedDigit().frame(minWidth:55).fontWeight(.medium)
            Button{value=min(bounds.upperBound,value+step)}label:{
                Image(systemName:"plus").frame(width:28,height:29).contentShape(Rectangle())
            }.disabled(value>=bounds.upperBound).accessibilityLabel("增加"+label)
        }.buttonStyle(.plain).background(c.card,in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).stroke(c.line))
    }
}
