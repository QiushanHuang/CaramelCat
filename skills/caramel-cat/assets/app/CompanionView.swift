import SwiftUI

extension SettingsController {
    func membership(_ pose:Pose)->Binding<Bool> {
        Binding(get:{self.pet.settings.automatic.contains(pose)},set:{include in
            self.update {settings in
                if include {settings.automatic.insert(pose)} else {settings.automatic.remove(pose)}
            }
        })
    }
    func flag(_ path:KeyPath<Pet,Bool>,_ command:String)->Binding<Bool> {
        Binding(get:{self.pet[keyPath:path]},set:{if $0 != self.pet[keyPath:path] {self.command(command)}})
    }
}

struct CompanionView:View {
    @ObservedObject var model:SettingsController
    let c:StudioColors
    var pet:Pet { model.pet }
    var s:MotionSettings { pet.settings }
    private func interval(_ lower:Bool)->Binding<Int> {
        Binding(get:{lower ? s.lower:s.upper},set:{n in
            model.update { next in
                if lower {next.lower=n;next.upper=max(n,next.upper)}
                else {next.upper=n;next.lower=min(n,next.lower)}
            }
        })
    }
    private var size:Binding<Double> {
        Binding(get:{pet.width},set:{value in
            let room=pet.screen
            pet.home.x += (pet.width-value)/2
            pet.width=value
            pet.place(on:room)
            if pet.ball != nil || pet.pathEnd != nil {
                pet.cancelPlay()
                pet.act(.idle)
            }
            if pet.pose == .jump {pet.leapRoom=max(0,room.maxY-pet.home.y-pet.size.height)}
            pet.save()
            model.sync()
        })
    }
    private var pace:Binding<Double> {
        Binding(get:{s.pace},set:{v in model.update{$0.pace=min(1.5,max(0.5,(v*20).rounded()/20))}})
    }
    func intervalRow(_ lower:Bool)->some View {
        let title = lower ? "最短空闲间隔":"最长空闲间隔"
        let value = interval(lower)
        // Give short intervals more of the slider track. Buttons offer exact second increments.
        let level = Binding<Double>(get:{ log(Double(value.wrappedValue)/5)/log(120.0) },
            set:{v in value.wrappedValue=min(600,max(5,Int((5*pow(120.0,v)).rounded())))})
        return VStack(spacing:5) {
            HStack {
                Text(title).fontWeight(.medium)
                Spacer()
                CountControl(value:value,bounds:5...600,step:1,unit:"秒",label:title,c:c)
            }
            Slider(value:level,in:0...1).accessibilityLabel(title).accessibilityValue("\(value.wrappedValue) 秒")
        }
    }
    func toggleRow(_ label:String,_ value:Binding<Bool>)->some View {
        HStack {
            Text(label)
            Spacer()
            Toggle(label,isOn:value).labelsHidden().toggleStyle(.switch).accessibilityLabel(label)
        }
    }
    var body:some View {
        HStack(alignment:.top,spacing:18){
            VStack(alignment:.leading,spacing:15) {
                HStack {
                    Text(pet.photoMode ? "自动换照":"自动活动").font(.system(size:18,weight:.semibold))
                    Spacer()
                    Toggle(pet.photoMode ? "自动换照":"自动活动",isOn:model.flag(\.roam,"roam")).toggleStyle(.switch).labelsHidden()
                }
                Divider()
                VStack(alignment:.leading,spacing:13) {
                    intervalRow(true)
                    intervalRow(false)
                    Divider()
                    if !pet.photoMode {
                        HStack {
                            Text("随机动作").font(.headline)
                            Spacer()
                            Text("已选 \(s.choices.filter{pet.skin==0 || !$0.isNew}.count) 项").foregroundStyle(.secondary)
                        }
                        ScrollView { LazyVGrid(columns:[GridItem(.flexible(),alignment:.leading),GridItem(.flexible(),alignment:.leading)],alignment:.leading,spacing:14) {
                            ForEach(Pose.automatic.filter{pet.skin==0 || !$0.isNew},id:\.self) {p in
                                Toggle(p.shortName,isOn:model.membership(p)).toggleStyle(.checkbox)
                            }
                        }
                        .padding(.vertical,3) }
                        if s.choices.isEmpty { Text("当前没有勾选单个动作。").font(.caption).foregroundStyle(.secondary) }
                    }
                }.disabled(!pet.roam)
                Spacer(minLength:2)
                Button("恢复活动默认值"){
                    model.update {v in
                        let defaults=MotionSettings()
                        v.lower=defaults.lower;v.upper=defaults.upper;v.automatic=defaults.automatic
                    }
                    if !pet.roam {model.command("roam")}
                }.buttonStyle(.link)
            }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                .background(c.card,in:RoundedRectangle(cornerRadius:16))
                .overlay(RoundedRectangle(cornerRadius:16).stroke(c.line))
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    Text("桌面上的\(CatStore.displayName)").font(.system(size:18,weight:.semibold))
                    Spacer()
                    Text("焦糖像素").foregroundStyle(c.accent)
                }
                ZStack {
                    SunnyStage()
                    let frame=pet.lib.frames[.idle]![pet.photoMode ? pet.photoIndex:0]
                    Image(nsImage:frame.image).resizable().interpolation(.high).scaledToFit()
                        .frame(width:pet.width*0.54,height:pet.width*0.54*208/192)
                        .frame(maxHeight:.infinity,alignment:.bottom).padding(.bottom,9)
                }.frame(height:145).clipShape(RoundedRectangle(cornerRadius:11))
                setting("大小","\(Int(pet.width)) 点")
                Slider(value:size,in:84...240,step:4,onEditingChanged:{editing in if !editing { pet.refreshMenu() }})
                    .accessibilityLabel("桌宠大小").accessibilityValue("\(Int(pet.width)) 点")
                HStack{
                    Text("跑动速度").font(.headline)
                    Button {pace.wrappedValue=1} label:{Image(systemName:"arrow.counterclockwise").font(.caption)}
                        .buttonStyle(.plain).help("恢复原速").accessibilityLabel("恢复跑动原速")
                    Spacer()
                    Text(speedText(s.pace)).monospacedDigit().foregroundStyle(c.accent)
                }
                Slider(value:pace,in:0.5...1.5,step:0.05)
                    .accessibilityLabel("跑动速度").accessibilityValue(speedText(s.pace))
                Divider()
                toggleRow(pet.photoMode ? "侧卧时跟随指针":"目光跟随",model.flag(\.track,"track"))
                toggleRow("鼠标穿透",model.flag(\.pass,"pass"))
                    .help("穿透时仍可通过菜单栏猫咪打开设置")
            }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                .background(c.card,in:RoundedRectangle(cornerRadius:16))
                .overlay(RoundedRectangle(cornerRadius:16).stroke(c.line))
        }.padding(20).frame(maxHeight:.infinity)
    }
    func setting(_ title:String,_ value:String)->some View {
        HStack {Text(title).font(.headline);Spacer();Text(value).monospacedDigit().foregroundStyle(c.accent)}
    }
}
