import AppKit
import SwiftUI
import Combine

private final class PreferencesWindow:NSWindow {
    override func performKeyEquivalent(with event:NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers?.lowercased()=="w" {
            performClose(nil); return true
        }
        return super.performKeyEquivalent(with:event)
    }
}

final class SettingsController: NSObject, NSWindowDelegate, ObservableObject {
    unowned let pet: Pet
    private(set) var panelWindow: NSWindow?
    var tab=0 {didSet{sync()}}
    let objectWillChange = ObservableObjectPublisher()
    init(owner: Pet) {
        pet = owner
        super.init()
    }
    func sync() { objectWillChange.send() }

    func present() {
        if let w = panelWindow {
            if w.isMiniaturized {w.deminiaturize(nil)}
            NSApp.activate(ignoringOtherApps:true)
            w.makeKeyAndOrderFront(nil)
            return
        }
        let w = PreferencesWindow(contentRect: NSRect(x:0,y:0,width:852,height:622),
                         styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],
                         backing:.buffered, defer:false)
        w.title = "\(CatStore.displayName)设置"
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isMovableByWindowBackground = true
        w.isReleasedWhenClosed = false
        w.isRestorable = false
        w.tabbingMode = .disallowed
        w.appearance = nil
        let host = NSHostingView(rootView:SettingsRoot(model:self))
        host.sizingOptions = []
        host.safeAreaRegions = []
        w.contentView = host
        w.setContentSize(NSSize(width:852,height:622))
        w.delegate=self
        if let display=NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) ?? NSScreen.main {
            let box=display.visibleFrame
            let origin=NSPoint(x:box.midX-w.frame.width/2, y:box.midY-w.frame.height/2)
            w.setFrameOrigin(origin)
        } else { w.center() }
        panelWindow=w
        NSApp.activate(ignoringOtherApps:true)
        w.makeKeyAndOrderFront(nil)
        w.makeFirstResponder(nil)
    }
    func windowWillClose(_ notification:Notification) {
        panelWindow?.delegate=nil
        panelWindow=nil
        pet.panel=nil
    }
    func update(_ body:(inout MotionSettings)->Void) {
        var next=pet.settings
        body(&next)
        pet.revise(next)
    }
    func command(_ name:String) { pet.performCommand(name) }
    func play(_ pose:Pose) {
        guard !pet.photoMode else{return}
        if pose == .idle && pet.skin == 0 { pet.restIndex=0 }
        command("do."+pose.rawValue)
    }
    func restoreActions() {
        guard let w=panelWindow else{return}
        let a=NSAlert()
        a.messageText="恢复全部动作的默认值？"
        a.informativeText="将重置动作速度、连续播放轮数和自动打盹时长。造型、大小和活动间隔会保留。"
        a.addButton(withTitle:"恢复默认")
        a.addButton(withTitle:"取消")
        a.beginSheetModal(for:w){ [weak self] response in
            if response == .alertFirstButtonReturn {self?.update{$0.resetActions()}}
        }
    }
}
