import SwiftUI

struct RulesPage: View {
    @ObservedObject var model: SettingsController
    let c: StudioColors
    @State private var selection: UUID?
    @State private var deleting: Routine?
    private var book: RoutineBook { model.pet.book }
    private var selected: Routine? { book.rules.first { $0.id == selection } ?? book.rules.first }

    var body: some View {
        if model.pet.skin != 0 {
            VStack(spacing:14) {
                Image(systemName:"list.bullet.rectangle.portrait").font(.system(size:35)).foregroundStyle(c.accent)
                Text("动作组合使用焦糖像素造型").font(.title3.bold())
                Button("切换到焦糖像素"){ model.command("style.0") }.buttonStyle(.borderedProminent)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        } else {
            HStack(spacing:0) {
                sidebar.frame(width:236).background(c.muted)
                Divider()
                if let rule=selected {
                    RoutineEditor(model:model,rule:rule,c:c,remove:{deleting=rule})
                        .id(rule.id)
                } else {
                    VStack(spacing:14) {
                        Text("还没有动作组合").font(.headline)
                        Button("新建组合",action:add).buttonStyle(.borderedProminent)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                }
            }
            .alert("删除“\(deleting?.title ?? "")”？",
                   isPresented:Binding(get:{deleting != nil},set:{if !$0 {deleting=nil}}),
                   presenting:deleting) { rule in
                Button("取消",role:.cancel) {}
                Button("删除组合",role:.destructive) {
                    let at=book.rules.firstIndex(where:{$0.id==rule.id}) ?? 0
                    model.removeRule(rule.id)
                    selection=book.rules.isEmpty ? nil:book.rules[min(at,book.rules.count-1)].id
                }
            } message:{ _ in Text("触发时间和动作顺序将一并删除，无法撤销。") }
        }
    }

    private func add() {
        let titles=Set(book.rules.map(\.title))
        var fresh=Routine()
        var index=2
        while titles.contains(fresh.title) {
            fresh.name="新组合 \(index)"
            index+=1
        }
        model.putRule(fresh)
        selection=fresh.id
    }

    private var sidebar: some View {
        VStack(spacing:10){
            HStack {
                Text("我的组合").font(.headline)
                Spacer()
                Button(action:add) {
                    Label("新建",systemImage:"plus").fontWeight(.medium)
                        .foregroundStyle(c.accent).padding(.vertical,5).padding(.horizontal,9)
                        .background(c.card,in:Capsule())
                }.buttonStyle(.plain).accessibilityLabel("新建组合")
            }.padding(.horizontal,10)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing:4) {
                        ForEach(book.rules) { rule in
                            listItem(rule).id(rule.id)
                        }
                    }
                }.onChange(of:selection){_,id in
                    if let id {proxy.scrollTo(id)}
                }
            }
            Divider()
            if let playing=book.playing,let entry=book.rules.first(where:{$0.id==playing}) {
                HStack(spacing:7) {
                    Image(systemName:"waveform").foregroundStyle(c.accent)
                    Text(entry.title).lineLimit(1).font(.callout)
                    Spacer()
                    if let step=book.current {Text(Routine.label(step)).font(.caption).foregroundStyle(.secondary).lineLimit(1)}
                    Text("\(book.next)/\(book.total)").monospacedDigit().font(.caption)
                    Button(action:{model.stopRule()}) {
                        Image(systemName:"stop.circle.fill").font(.system(size:19)).foregroundStyle(c.accent)
                    }.buttonStyle(.plain).help("停止当前组合").accessibilityLabel("停止当前组合")
                }.padding(.horizontal,8).frame(height:28)
            } else {
                Text("定时播放需要\(CatStore.displayName)保持运行。").font(.caption).foregroundStyle(.secondary)
                    .frame(height:28)
            }
        }.padding(.horizontal,12).padding(.top,15).padding(.bottom,9)
    }

    private func listItem(_ rule: Routine) -> some View {
        let active = selected?.id == rule.id
        return HStack(spacing:5){
            Button {selection=rule.id} label:{
                VStack(alignment:.leading,spacing:3) {
                    Text(rule.title).fontWeight(active ? .semibold:.medium)
                        .foregroundStyle(active ? c.accent:c.ink).lineLimit(1)
                    HStack(spacing:4) {
                        Image(systemName:icon(rule.trigger))
                        Text(rule.summary).lineLimit(1).minimumScaleFactor(0.88)
                    }.font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading).frame(height:54).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(rule.title+"，"+rule.summary)
                .accessibilityAddTraits(active ? .isSelected:[])
            Toggle("启用"+rule.title,isOn:Binding(get:{rule.enabled},set:{v in
                guard var fresh=book.rules.first(where:{$0.id==rule.id}) else{return}
                fresh.enabled=v
                model.putRule(fresh)
            })).toggleStyle(.switch).controlSize(.small).labelsHidden()
                .help("控制此组合的自动触发，关闭后仍可手动播放")
        }.padding(.horizontal,11).background(active ? c.selected:.clear,in:RoundedRectangle(cornerRadius:11))
    }
    private func icon(_ kind:Trigger) -> String {
        switch kind {
        case .manual:return "hand.tap"
        case .idle:return "shuffle"
        case .clock:return "clock"
        case .interval:return "timer"
        case .launch:return "power"
        case .click,.doubleClick:return "cursorarrow.click"
        }
    }
}

private struct RoutineEditor:View {
    @ObservedObject var model:SettingsController
    let rule:Routine
    let c:StudioColors
    let remove:()->Void
    @State private var adding=false
    @State private var replacing:Int?
    @FocusState private var editingName:Bool
    private var book:RoutineBook {model.pet.book}
    private var playing:Bool {book.playing == rule.id}

    private func change(_ update:(inout Routine)->Void) {
        guard var value=book.rules.first(where:{$0.id==rule.id}) else{return}
        update(&value)
        model.putRule(value)
    }
    private func bind<T>(_ field:WritableKeyPath<Routine,T>)->Binding<T> {
        Binding(get:{ rule[keyPath:field] },set:{new in change{$0[keyPath:field]=new}})
    }

    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            header
            VStack(alignment:.leading,spacing:12) {
                triggerRow
                if rule.trigger == .clock { weekdays }
                if let message=tip {
                    Text(message).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }
                Divider()
                HStack(spacing:9) {
                    Text("播放方式").fontWeight(.medium)
                    Picker("播放方式",selection:bind(\.mode)) {
                        ForEach(Order.allCases,id:\.self) {order in Text(order.title).tag(order)}
                    }.labelsHidden().pickerStyle(.segmented).frame(maxWidth:238)
                    Spacer(minLength:4)
                    Text("整组").fontWeight(.medium)
                    CountControl(value:bind(\.times),bounds:1...8,step:1,unit:"次",label:"整组次数",c:c)
                }
            }.padding(16).background(c.card,in:RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).stroke(c.line))
            HStack {
                Text("动作步骤").font(.headline)
                Text("\(rule.steps.count) 项").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button {adding=true} label: {
                    Label("添加动作",systemImage:"plus.circle.fill").fontWeight(.medium).foregroundStyle(c.accent)
                }.buttonStyle(.plain).popover(isPresented:$adding,arrowEdge:.bottom){
                    ActionChoice(pet:model.pet,c:c) {key in
                        adding=false
                        change{$0.steps.append(key)}
                    }
                }
            }.padding(.horizontal,3)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing:6) {
                        ForEach(Array(rule.steps.enumerated()),id:\.offset){ index,step in
                            entry(step,index:index).id(index)
                        }
                    }.padding(1)
                }.onChange(of:rule.steps.count){old,new in
                    if new>old {proxy.scrollTo(new-1,anchor:.bottom)}
                }
            }
        }.padding(.horizontal,21).padding(.top,16).padding(.bottom,14)
            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
    }

    private var header:some View {
        HStack(spacing:10){
            HStack(spacing:4){
                TextField("组合名称",text:bind(\.name))
                    .font(.system(size:20,weight:.bold)).textFieldStyle(.plain)
                    .focused($editingName).onSubmit{editingName=false}
                    .accessibilityLabel("组合名称")
                Button {editingName=true} label:{
                    Image(systemName:"pencil").foregroundStyle(.secondary)
                }.buttonStyle(.plain).help("修改名称").accessibilityLabel("修改组合名称")
            }.frame(maxWidth:238).padding(.vertical,5)
                .overlay(alignment:.bottom){if editingName {Rectangle().fill(c.accent).frame(height:1)}}
            Spacer()
            Button(action:remove) {
                Image(systemName:"trash").foregroundStyle(.secondary).frame(width:30,height:30)
            }.buttonStyle(.plain).help("删除组合").accessibilityLabel("删除组合")
            Button {
                if playing {model.stopRule()} else {model.runRule(rule)}
            } label:{
                Label(playing ? "停止播放":"立即播放",systemImage:playing ? "stop.fill":"play.fill")
                    .font(.system(size:13,weight:.semibold)).frame(width:115,height:32)
                    .foregroundStyle(Color.white).background(Color(rgb:0xAB4E2B),in:Capsule())
            }.buttonStyle(.plain)
        }.frame(height:38)
    }

    private var tip:String? {
        if !rule.enabled {return "组合已停用，仍可手动播放。"}
        switch rule.trigger {
        case .idle: return model.pet.roam ? "空闲时与随机动作一起抽选。":"请先在「日常陪伴」打开自动活动。"
        case .clock: return "按本机时间触发，应用退出后不会播放。"
        case .launch,.click,.doubleClick:
            return book.matching(rule.trigger).count>1 ? "同一触发方式有多个组合时，随机播放一个。":nil
        default:return nil
        }
    }
    private var triggerRow:some View {
        HStack(spacing:10){
            Text("触发方式").fontWeight(.medium)
            Picker("触发方式",selection:bind(\.trigger)) {
                ForEach(Trigger.allCases,id:\.self){ t in Text(t.title).tag(t) }
            }.labelsHidden().frame(width:133)
            Spacer(minLength:1)
            if rule.trigger == .clock {
                Text("时间")
                Picker("小时",selection:Binding(get:{rule.minute/60},set:{v in change{$0.minute=v*60+$0.minute%60}})){
                    ForEach(0..<24,id:\.self){n in Text(String(format:"%02d",n)).tag(n)}
                }.frame(width:57).labelsHidden()
                Text(":").monospacedDigit()
                Picker("分钟",selection:Binding(get:{rule.minute%60},set:{v in change{$0.minute=($0.minute/60)*60+v}})){
                    ForEach(0..<60,id:\.self){n in Text(String(format:"%02d",n)).tag(n)}
                }.frame(width:57).labelsHidden()
            } else if rule.trigger == .interval {
                Text("每")
                TextField("分钟",value:bind(\.interval),format:.number.grouping(.never))
                    .multilineTextAlignment(.center).monospacedDigit().frame(width:61)
                    .accessibilityLabel("间隔分钟数")
                Stepper("间隔分钟数",value:bind(\.interval),in:1...1440).labelsHidden()
                Text("分钟")
            }
        }.frame(minHeight:26)
    }
    private var weekdays:some View {
        HStack(spacing:6) {
            ForEach([2,3,4,5,6,7,1],id:\.self){day in
                let checked=rule.days.contains(day)
                let name=["","日","一","二","三","四","五","六"][day]
                Button {
                    change {r in
                        if checked {if r.days.count>1 {r.days.remove(day)}} else {r.days.insert(day)}
                    }
                } label:{
                    Text("周"+name).font(.callout).frame(maxWidth:.infinity).frame(height:26)
                        .foregroundStyle(checked ? c.accent:c.ink.opacity(0.75))
                        .background(checked ? c.selected:c.muted,in:RoundedRectangle(cornerRadius:7))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(checked ? .isSelected:[])
                    .disabled(checked && rule.days.count==1)
            }
        }
    }

    private func entry(_ key:String,index:Int)->some View {
        let sameStep=book.current==key || Routine.any.contains(key)
        let current=playing && sameStep && rule.mode == .sequence && (book.next-1)%rule.steps.count==index
        return HStack(spacing:6) {
            Text(String(format:"%02d",index+1)).font(.system(size:12,weight:.medium,design:.rounded))
                .monospacedDigit().foregroundStyle(.secondary).frame(width:26)
            Button {replacing=index} label:{
                HStack(spacing:10) {
                    RoutineThumb(pet:model.pet,key:key,size:43,c:c)
                    Text(Routine.label(key)).fontWeight(.medium).lineLimit(1)
                    Image(systemName:"chevron.down").font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).help("更换动作").accessibilityLabel("更换第 \(index+1) 步，"+Routine.label(key))
                .popover(isPresented:Binding(get:{replacing==index},set:{open in
                    if !open && replacing==index {replacing=nil}
                })) {
                    ActionChoice(pet:model.pet,c:c) {new in
                        replacing=nil
                        change {r in if r.steps.indices.contains(index) {r.steps[index]=new}}
                    }
                }
            stepButton("arrow.up","上移",index,disabled:index==0){change{$0.steps.swapAt(index,index-1)}}
            stepButton("arrow.down","下移",index,disabled:index+1==rule.steps.count){change{$0.steps.swapAt(index,index+1)}}
            Divider().frame(height:14)
            stepButton("minus.circle","移除",index,disabled:rule.steps.count==1){
                change {r in if r.steps.count>1 {r.steps.remove(at:index)}}
            }
        }.padding(.horizontal,10).frame(height:53)
            .background(current ? c.selected:c.card,in:RoundedRectangle(cornerRadius:11))
            .overlay(RoundedRectangle(cornerRadius:11).stroke(current ? c.accent.opacity(0.45):c.line))
    }
    private func stepButton(_ icon:String,_ label:String,_ index:Int,disabled:Bool,action:@escaping ()->Void)->some View {
        Button(action:action){
            Image(systemName:icon).foregroundStyle(.secondary).frame(width:26,height:30).contentShape(Rectangle())
        }.buttonStyle(.plain).help(label).disabled(disabled).accessibilityLabel("\(label)第 \(index+1) 步")
    }
}

private struct RoutineThumb:View {
    let pet:Pet
    let key:String
    let size:CGFloat
    let c:StudioColors
    private var sample:NSImage? {
        if key=="tailWalk" {return pet.lib.upright[.right]?[3].image}
        let pose:Pose? = key=="run" || key=="walk" ? .right:Pose(rawValue:key)
        guard let p=pose, let row=pet.lib.frames[p],!row.isEmpty else {return nil}
        if key=="run",let frames=pet.lib.chase[.right],frames.count>4 {return frames[4].image}
        return row[p == .tailRaise ? row.count-1:row.count/2].image
    }
    var body:some View {
        Group{
            if let image=sample {
                Image(nsImage:image).resizable().interpolation(.high).scaledToFit()
            } else {
                Image(systemName:key=="ball" ? "volleyball.fill":"shuffle")
                    .font(.system(size:size*0.42)).foregroundStyle(c.accent)
            }
        }.frame(width:size,height:size).accessibilityHidden(true)
    }
}

private struct ActionChoice:View {
    let pet:Pet
    let c:StudioColors
    let select:(String)->Void
    private var groups:[(String,[String])] {
        [("跑动与玩耍",Routine.move)] + Pose.groups.map { title, poses in
            (title,poses.filter{$0 != .idle}.map(\.rawValue))
        } + [("随机形态",Routine.any)]
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:10) {
                ForEach(groups.indices,id:\.self){i in
                    let group=groups[i]
                    Text(group.0).font(.system(size:12,weight:.semibold)).foregroundStyle(.secondary)
                    LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:5){
                        ForEach(group.1,id:\.self){step in
                            Button {select(step)} label:{
                                HStack(spacing:7){
                                    RoutineThumb(pet:pet,key:step,size:36,c:c)
                                    Text(Routine.label(step)).font(.system(size:13,weight:.medium)).lineLimit(1)
                                    Spacer(minLength:0)
                                }.padding(.horizontal,7).padding(.vertical,3)
                                    .background(c.muted,in:RoundedRectangle(cornerRadius:9))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }.padding(14)
        }.frame(width:387,height:362).background(c.paper).foregroundStyle(c.ink)
    }
}
