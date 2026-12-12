import AppKit
import CryptoKit
import ImageIO
import UniformTypeIdentifiers

enum CatStore {
    static let builtin="__CAT__"
    static private(set) var displayName=builtin
    static private(set) var active:String?
    private static var images=[String:NSBitmapImageRep]()
    private static let pref="Caramel.activePack"
    private struct Pack: Decodable { let name:String;let frames:[String:Data] }
    private struct Loaded {
        let name:String
        let images:[String:NSBitmapImageRep]
        let bytes:Data
        let id:String
    }
    enum Problem:LocalizedError {
        case invalid
        var errorDescription:String? { "猫咪包不完整或版本不兼容。请用配套 Skill 重新导出 .caramelcat 文件。" }
    }
    private static var folder:URL {
        let base=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
        return base.appendingPathComponent(Bundle.main.bundleIdentifier!).appendingPathComponent("Cats")
    }
    private static var prefix:String { Bundle.main.resourceURL!.appendingPathComponent("biscuit").path+"/" }
    static func bitmap(_ url:URL)->NSBitmapImageRep? {
        if active != nil {return images[String(url.path.dropFirst(prefix.count))]}
        guard let data=try? Data(contentsOf:url) else {return nil};return NSBitmapImageRep(data:data)
    }
    private static func read(_ url:URL)throws->Loaded {
        let props=try url.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey])
        guard props.isRegularFile==true,let size=props.fileSize,size>38,size<=64*1024*1024+38 else {throw Problem.invalid}
        let bytes=try Data(contentsOf:url),payload=bytes.dropFirst(38)
        guard bytes.count==size,bytes.prefix(6)==Data("CCAT1\n".utf8) else {throw Problem.invalid}
        let digest=Data(SHA256.hash(data:payload))
        guard digest==bytes[6..<38] else {throw Problem.invalid}
        let pack=try JSONDecoder().decode(Pack.self,from:payload)
        let slots=try JSONDecoder().decode([String].self,from:Data(contentsOf:Bundle.main.url(forResource:"slots",withExtension:"json")!))
        guard !pack.name.isEmpty,pack.name.count<=32,
              pack.name.unicodeScalars.allSatisfy({CharacterSet.alphanumerics.union(CharacterSet(charactersIn:" -_·")).contains($0)}),
              slots.count==287,Set(slots)==Set(pack.frames.keys) else {throw Problem.invalid}
        var decoded=[String:NSBitmapImageRep]()
        for key in slots {
            guard let data=pack.frames[key],data.count<=524288,
                  let source=CGImageSourceCreateWithData(data as CFData,nil),
                  CGImageSourceGetType(source) as String? == "public.png",
                  CGImageSourceGetCount(source)==1,
                  let meta=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [String:Any],
                  meta[kCGImagePropertyPixelWidth as String] as? Int == 192,
                  meta[kCGImagePropertyPixelHeight as String] as? Int == 208,
                  let image=CGImageSourceCreateImageAtIndex(source,0,nil),
                  image.width==192,image.height==208,CGImageSourceGetStatus(source) == .statusComplete,
                  [.first,.last,.premultipliedFirst,.premultipliedLast].contains(image.alphaInfo) else {throw Problem.invalid}
            let rep=NSBitmapImageRep(cgImage:image)
            guard rep.hasAlpha, (rep.colorAt(x:0,y:0)?.alphaComponent ?? 1)<0.16,
                  (1...9).contains(where:{ y in (1...9).contains(where:{x in
                    (rep.colorAt(x:x*19,y:y*20)?.alphaComponent ?? 0)>0.16
                  })}) else {throw Problem.invalid}
            decoded[key]=rep
        }
        return Loaded(name:pack.name,images:decoded,bytes:bytes,id:digest.map{String(format:"%02x",$0)}.joined())
    }
    static func list()->[(String,String)] {
        let index=prefs.dictionary(forKey:"Caramel.library") as? [String:String] ?? [:]
        return index.filter{validID($0.key)}.map{($0.key,$0.value+" · "+$0.key.prefix(6))}.sorted{$0.1<$1.1}
    }
    private static func validID(_ id:String)->Bool {id.count==64 && id.allSatisfy{$0.isHexDigit}}
    static func reset(defaults:UserDefaults=prefs){
        active=nil;images=[:];displayName=builtin;defaults.removeObject(forKey:pref)
    }
    private static func activate(_ cat:Loaded) {
        images=cat.images;displayName=cat.name;active=cat.id
    }
    static func select(_ id:String,from root:URL=folder,defaults:UserDefaults=prefs)throws {
        guard validID(id) else {throw Problem.invalid}
        let cat=try read(root.appendingPathComponent(id+".caramelcat"))
        guard cat.id==id else {throw Problem.invalid}
        activate(cat);defaults.set(id,forKey:pref)
    }
    static func restore(){
        if let id=prefs.string(forKey:pref) {
            do {try select(id)} catch {reset()}
        }
    }
    static func loadTest(_ url:URL)throws {
        let cat=try read(url)
        activate(cat)
        print("Loaded",cat.name,cat.images.count)
    }
    static func checkImport(_ url:URL)throws {
        precondition(testing)
        let suite="io.github.caramelcat.qa."+UUID().uuidString
        let store=UserDefaults(suiteName:suite)!
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        defer {
            store.removePersistentDomain(forName:suite)
            try? FileManager.default.removeItem(at:root)
        }
        try add(url,into:root,defaults:store)
        let id=active!
        let label=displayName
        displayName=builtin;active=nil;images=[:]
        try select(store.string(forKey:pref)!,from:root,defaults:store)
        precondition(active==id && displayName==label)
        let damaged=root.appendingPathComponent("bad.caramelcat")
        var bytes=try Data(contentsOf:url)
        bytes[bytes.count-1] ^= 1
        try bytes.write(to:damaged)
        do {try add(damaged,into:root,defaults:store);fatalError("Damaged file accepted")}
        catch Problem.invalid {}
        precondition(active==id && displayName==label)
        reset(defaults:store)
        precondition(active==nil && displayName==builtin && store.string(forKey:pref)==nil)
        print("PASS: add, reopen, reject damaged file, restore bundled cat")
    }
    static func add(_ url:URL,into root:URL=folder,defaults:UserDefaults=prefs)throws {
        let cat=try read(url)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        try cat.bytes.write(to:root.appendingPathComponent(cat.id+".caramelcat"),options:.atomic)
        var index=defaults.dictionary(forKey:"Caramel.library") as? [String:String] ?? [:]
        index[cat.id]=cat.name;defaults.set(index,forKey:"Caramel.library")
        activate(cat);defaults.set(cat.id,forKey:pref)
    }
}

extension Pet {
    func reloadCat(){
        cancelPlay()
        let visible=panel?.panelWindow?.isVisible == true
        panel?.panelWindow?.close()
        lib=Library(0)
        cat.setAccessibilityLabel(CatStore.displayName+"，右键打开互动菜单")
        status.button?.toolTip=CatStore.displayName+" · 右键小猫或点这里"
        act(paused ? .idle:.wave);render();refreshMenu()
        if visible {openSettings()}
    }
    func showImportError(_ error:Error) {
        let alert=NSAlert()
        alert.messageText="无法载入猫咪"
        alert.informativeText=error.localizedDescription
        alert.runModal()
    }
    func pickCat(){
        let dialog=NSOpenPanel()
        dialog.title="选择 Skill 导出的猫咪包"
        dialog.allowedContentTypes=[UTType(filenameExtension:"caramelcat") ?? .data]
        dialog.canChooseDirectories=false;dialog.allowsMultipleSelection=false
        NSApp.activate(ignoringOtherApps:true)
        guard dialog.runModal() == .OK,let url=dialog.url else{return}
        do {try CatStore.add(url);reloadCat()} catch {showImportError(error)}
    }
}
