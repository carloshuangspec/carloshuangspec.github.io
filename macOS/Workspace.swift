import AppKit
import UniformTypeIdentifiers

extension NSColor {
    convenience init(rgb: Int) {
        self.init(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                  green: CGFloat((rgb >> 8) & 255) / 255, blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}
let lime = NSColor(rgb: 0xd5fc6a), ink = NSColor(rgb: 0x141517)
let plateColor = NSColor(rgb: 0x232528), secondary = NSColor(rgb: 0xafb4bb)
let hairline = NSColor(rgb: 0x393c40)
func block(_ rect: NSRect, _ fill: NSColor, _ radius: CGFloat = 0, stroke: NSColor? = nil, line: CGFloat = 1) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    fill.setFill()
    path.fill()
    if let stroke { stroke.setStroke(); path.lineWidth = line; path.stroke() }
}

func label(_ text: String, _ rect: NSRect, _ size: CGFloat, _ color: NSColor = .white,
           _ weight: NSFont.Weight = .regular, _ align: NSTextAlignment = .left, mono: Bool = false) {
    let style = NSMutableParagraphStyle()
    style.alignment = align
    style.lineBreakMode = .byTruncatingTail
    let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    let h = ceil(font.ascender - font.descender + font.leading) + 2
    let box = NSRect(x: rect.minX, y: rect.midY - h / 2, width: rect.width, height: h)
    (text as NSString).draw(in: box, withAttributes: [.font:font, .foregroundColor:color,.paragraphStyle:style])
}

final class Pill: NSButton {
    var accent = false
    var active = false
    override func draw(_ dirtyRect: NSRect) {
        let fill = accent ? lime : active ? NSColor(rgb: 0x374330) : plateColor
        block(bounds.insetBy(dx: 1, dy: 1), isHighlighted ? .darkGray : fill, 9, stroke: accent ? nil : hairline)
        let fg = accent ? ink : active ? lime : NSColor.white
        label(title, bounds, 14, isEnabled ? fg : .gray, .semibold, .center)
    }
}

final class Workspace: NSView, NSSearchFieldDelegate {
    var catalog = Catalog(Frame.examples())
    let search = NSSearchField()
    var controls = [String:Pill]()
    var cards = [(NSRect, Int)]()
    var message = tr("AI sample photos  ·  Originals stay on your Mac", "AI 合成样片  ·  原图只在本机处理")
    var zoom = false
    var pinned: Int?
    var center = NSPoint(x:0.5,y:0.5)
    var progressDirectory = FileManager.default.urls(for:.applicationSupportDirectory, in:.userDomainMask).first?
        .appendingPathComponent("Framepick/Selections-v1", isDirectory:true)
    private var progress: PickProgress?
    var quickLookKeys = UserDefaults.standard.bool(forKey:"QuickLookKeys")
    private var visibleImages = [(NSRect, NSRect)]()
    var page = 0
    var drag = false
    var working = false
    private var previews = [Int:CGImage]()
    private let decoding = OperationQueue()
    private var previewVersion = 0
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        decoding.maxConcurrentOperationCount = 1
        decoding.qualityOfService = .userInitiated
        registerForDraggedTypes([.fileURL])
        add("import",tr("＋  Import", "＋  导入照片"),#selector(openFiles),accent:true)
        add("sample",tr("Samples","样片"),#selector(samples))
        add("all",tr("All","全部"),#selector(all))
        add("picked",tr("Picks","已选"),#selector(picks))
        add("similar",tr("Find similar","找相似"),#selector(similar))
        add("back","‹",#selector(previousPage))
        add("forward","›",#selector(nextPage))
        add("compare","",#selector(compare))
        add("zoom",tr("Inspect","看大图"),#selector(inspect))
        add("keep","",#selector(keep))
        add("export","",#selector(save),accent:true)
        search.delegate = self
        search.placeholderString = tr("Search filenames","搜索文件名")
        search.controlSize = .large
        search.focusRingType = .none
        search.sendsSearchStringImmediately = true
        addSubview(search)
        refresh()
    }
    required init?(coder: NSCoder) { fatalError("No nib") }

    private func add(_ key: String, _ title: String, _ selector: Selector, accent: Bool = false) {
        let b = Pill(title:title, target:self, action:selector)
        b.isBordered = false
        b.accent = accent
        b.setButtonType(.momentaryChange)
        b.setAccessibilityLabel(title)
        controls[key] = b
        addSubview(b)
    }

    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        func place(_ key: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat = 36) {
            controls[key]?.frame = NSRect(x:x,y:y,width:width,height:height)
        }
        place("sample",w-237,19,82,38)
        place("import",w-146,19,118,38)
        place("all",28,96,78)
        place("picked",113,96,98)
        place("similar",218,96,125)
        search.frame = NSRect(x:w-360,y:98,width:232,height:32)
        place("back",w-116,96,39)
        place("forward",w-69,96,41)
        place("compare",w-580,h-71,118,44)
        place("zoom",w-452,h-71,116,44)
        place("keep",w-328,h-71,126,44)
        place("export",w-194,h-71,166,44)
    }

    func refresh() {
        let order = catalog.order
        if !order.contains(catalog.focus), let first = order.first { catalog.focus = first }
        if let anchor = pinned {
            if !order.contains(anchor) || order.count < 2 {
                pinned = nil
                zoom = false
            } else if catalog.focus == anchor {
                catalog.focus = order.first(where: { $0 != anchor })!
            }
        }
        if !working {
            do { try progress?.save(catalog) }
            catch { message = tr("Cannot save progress. Export before closing.", "进度保存失败，关闭前请导出。") }
        }
        let position = order.firstIndex(of:catalog.focus) ?? 0
        if order.isEmpty { zoom = false }
        let width = zoom || pinned != nil ? 1 : 3
        page = position / width
        controls["all"]?.title = tr("All ","全部 ") + "\(catalog.frames.count)"
        controls["all"]?.active = !catalog.pickedOnly && catalog.reference == nil
        controls["picked"]?.title = tr("Picks ","已选 ") + "\(catalog.selected.count)"
        controls["picked"]?.active = catalog.pickedOnly
        controls["similar"]?.active = catalog.reference != nil
        controls["similar"]?.title = catalog.reference == nil ? tr("Find similar","找相似") : tr("Clear sort","恢复顺序")
        controls["zoom"]?.title = zoom ? tr("Grid","返回网格") : tr("Inspect","看大图")
        controls["compare"]?.title = pinned == nil ? tr("Compare","并排对比") : tr("Exit compare","退出对比")
        controls["compare"]?.active = pinned != nil
        if pinned != nil {
            controls["zoom"]?.title = zoom ? tr("Fit","适应窗口") : tr("2× zoom","同步放大")
        }
        let chosen = catalog.selected.contains(catalog.focus)
        controls["keep"]?.title = chosen ? tr("✓  Picked", "✓  已选") : tr("＋  Pick","＋  选中")
        controls["keep"]?.active = chosen
        let unit = catalog.selected.count == 1 ? " pick" : " picks"
        controls["export"]?.title = tr("Export ", "导出 ") + "\(catalog.selected.count)" + tr(unit, " 张") + "  ↓"
        for (key,b) in controls {
            var enabled = !working
            switch key {
            case "export": enabled = enabled && !catalog.selected.isEmpty
            case "compare": enabled = enabled && order.count >= 2
            case "back": enabled = enabled && (pinned == nil ? page > 0 : order.count > 2)
            case "forward": enabled = enabled && (pinned == nil ? (page + 1) * width < order.count : order.count > 2)
            case "zoom","keep","similar": enabled = enabled && !order.isEmpty
            default: break
            }
            b.isEnabled = enabled
            b.setAccessibilityLabel(b.title)
            b.needsDisplay = true
        }
        search.isEnabled = !working
        updatePreviews()
        needsDisplay = true
    }

    private func updatePreviews() {
        previewVersion += 1
        decoding.cancelAllOperations()
        let targets = zoom ? [catalog.focus, pinned].compactMap { $0 } : []
        previews = previews.filter { targets.contains($0.key) }
        for index in targets where previews[index] == nil {
            guard let url = catalog.frames[index].source else { continue }
            let version = previewVersion
            decoding.addOperation { [weak self] in
                let image = Frame.decode(url, edge: 3000)
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.previewVersion == version else { return }
                    self.previews[index] = image
                    self.needsDisplay = true
                }
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let w = bounds.width, h = bounds.height
        block(bounds,ink)
        for i in 0..<3 {
            let bar = NSBezierPath()
            let x = 32 + CGFloat(i)*10
            let thickness: CGFloat = [4,6,9][i]
            bar.move(to:NSPoint(x:x+6,y:25))
            bar.relativeLine(to:NSPoint(x:thickness,y:0))
            bar.relativeLine(to:NSPoint(x:-6,y:25))
            bar.relativeLine(to:NSPoint(x:-thickness,y:0))
            bar.close()
            lime.setFill(); bar.fill()
        }
        label("Framepick",NSRect(x:77,y:17,width:170,height:42),24,.white,.bold)
        block(NSRect(x:0,y:75,width:w,height:1),hairline)
        label(message, NSRect(x:240,y:17,width:w-493,height:42),13,secondary)
        let order = catalog.order
        let count = pinned != nil ? 2 : zoom ? 1 : 3
        let start = page * count
        var progress = order.isEmpty ? "0 / 0" : "\(start+1)–\(min(start+count, order.count))  /  \(order.count)"
        var displayed = Array(order.dropFirst(start).prefix(count))
        if let anchor = pinned {
            displayed = [anchor, catalog.focus]
            progress = tr("Pinned ", "固定 ") + "\(anchor+1)   /   \(catalog.focus+1)"
        }
        label(progress,NSRect(x:355,y:96,width:w-731,height:36),12,secondary,.medium,.center,mono:true)
        cards.removeAll()
        visibleImages.removeAll()
        let width = (w-56-CGFloat(count-1)*16)/CGFloat(count)
        if order.isEmpty {
            label(tr("No matches. Drop a folder or choose All.","暂无匹配。可拖入文件夹或切回全部。"),bounds,21,secondary,.medium,.center)
        }
        for (slot,index) in displayed.enumerated() {
            let rect = NSRect(x:28 + CGFloat(slot)*(width+16),y:152,width:width,height:h-252)
            cards.append((rect,index))
            drawCard(catalog.frames[index], index, rect)
        }
        block(NSRect(x:28,y:h-94,width:w-56,height:1),hairline)
        let keys = quickLookKeys ? tr("← →  Move    P  Pick    Space  Zoom","← → 切换    P 选片    空格 放大") :
            tr("← →  Move    Space  Pick    ↵  Zoom","← → 切换    空格 选片    回车 放大")
        let note = pinned == nil ? tr("C  Compare    /    Local analysis", "C 并排对比    /    本机分析") :
            tr("Left pinned · Click detail · Esc exit", "固定左图 · 点击看细节 · Esc 退出")
        label(keys,NSRect(x:28,y:h-77,width:w-620,height:26),13,.white,.medium)
        label(note,NSRect(x:28,y:h-50,width:w-620,height:24),12,secondary)
        if drag { block(bounds.insetBy(dx:6,dy:6),lime.withAlphaComponent(0.1),14,stroke:lime,line:3) }
    }

    func drawCard(_ f: Frame, _ index: Int, _ r: NSRect) {
        let focused = index == catalog.focus
        let picked = catalog.selected.contains(index)
        let area = NSRect(x:r.minX,y:r.minY,width:r.width,height:r.height-76)
        block(r,plateColor,13)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect:r,xRadius:13,yRadius:13).addClip()
        block(area,NSColor(rgb:0x0d0f11))
        let image = previews[index] ?? f.thumb
        let size = NSSize(width:image.width,height:image.height)
        let picture = NSImage(cgImage:image,size:size)
        let magnified = pinned != nil && zoom
        let scale = min(area.width/size.width,area.height/size.height) * (magnified ? 2 : 1)
        func origin(_ midpoint: CGFloat, _ available: CGFloat, _ length: CGFloat, _ point: CGFloat) -> CGFloat {
            guard length > available else { return midpoint - length / 2 }
            return max(midpoint + available/2 - length, min(midpoint - available/2, midpoint - length * point))
        }
        let width = size.width*scale, height = size.height*scale
        let dest = NSRect(x:origin(area.midX,area.width,width,center.x),
                          y:origin(area.midY,area.height,height,center.y),width:width,height:height)
        visibleImages.append((area,dest))
        NSBezierPath(rect:area).addClip()
        picture.draw(in:dest,from:.zero,operation:.copy,fraction:1,respectFlipped:true,hints:nil)
        NSGraphicsContext.restoreGraphicsState()
        let shade = NSColor.black.withAlphaComponent(0.68)
        let id = NSRect(x:r.minX+14,y:r.minY+14,width:44,height:28)
        block(id,shade,7)
        label(String(format:"%02d",index+1),id,14,.white,.semibold,.center,mono:true)
        let mark = NSRect(x:r.maxX-47,y:r.minY+14,width:32,height:32)
        block(mark,picked ? lime : shade,16,stroke:picked ? lime : .white)
        label(picked ? "✓" : "+",mark,20,picked ? ink : .white,.semibold,.center)
        if index == catalog.top {
            let tag = NSRect(x:r.minX+14,y:area.maxY-43,width:110,height:30)
            block(tag,lime,7)
            label(tr("★  Top score","★  最高分"),tag,13,ink,.bold,.center)
        }
        label(f.name,NSRect(x:r.minX+16,y:area.maxY+9,width:r.width-104,height:28),15,.white,.semibold)
        label("\(f.stats.score)/100",NSRect(x:r.maxX-92,y:area.maxY+9,width:76,height:28),15,picked ? lime : .white,.semibold,.right,mono:true)
        let detail: String
        if let ref = catalog.reference {
            let distance = f.stats.distance(to: catalog.frames[ref].stats)
            detail = ref == index ? tr("Reference frame","相似搜索参考帧") : tr("Visual distance  ","画面距离  ") + String(format:"%.1f",distance)
        } else {
            detail = tr("Detail \(f.stats.detail)   ·   Light \(f.stats.mean)   ·   Clip \(f.stats.clipped)%",
                        "细节 \(f.stats.detail)   ·   亮度 \(f.stats.mean)   ·   剪切 \(f.stats.clipped)%")
        }
        label(detail,NSRect(x:r.minX+16,y:area.maxY+38,width:r.width-32,height:24),13,secondary)
        block(r,.clear,13,stroke:focused ? lime : hairline,line:focused ? 2 : 1)
    }

    override func mouseDown(with event: NSEvent) {
        guard !working else { return }
        let point = convert(event.locationInWindow,from:nil)
        window?.makeFirstResponder(self)
        guard let (box,i) = cards.first(where: { $0.0.contains(point) }) else { return }
        if pinned != nil {
            if point.x >= box.maxX-60 && point.y <= box.minY+60 {
                if !catalog.selected.insert(i).inserted { catalog.selected.remove(i) }
                refresh()
            } else if let (_,dest) = visibleImages.first(where: { $0.0.contains(point) && $0.1.contains(point) }) {
                center = NSPoint(x:(point.x-dest.minX)/dest.width,y:(point.y-dest.minY)/dest.height)
                zoom = true
                refresh()
            }
            return
        }
        catalog.focus = i
        if point.x >= box.maxX-60 && point.y <= box.minY+60 { keep() }
        else if event.clickCount == 2 { inspect() }
        else { refresh() }
    }
    func moveFocus(_ step: Int) {
        if pinned == nil {
            catalog.move(step)
        } else {
            let choices = catalog.order.filter { $0 != pinned }
            guard let position = choices.firstIndex(of:catalog.focus) else { return }
            catalog.focus = choices[(position + choices.count + step % choices.count) % choices.count]
        }
        refresh()
    }
    override func keyDown(with event: NSEvent) {
        guard !working else { return }
        guard event.modifierFlags.intersection([.command,.control,.option]).isEmpty else {
            super.keyDown(with:event)
            return
        }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "c": compare(); return
        case "p": keep(); return
        default: break
        }
        switch event.keyCode {
        case 123: moveFocus(-1)
        case 124: moveFocus(1)
        case 125,126:
            let direction = event.keyCode == 125 ? 1 : -1
            if zoom || pinned != nil { moveFocus(direction); return }
            let items = catalog.order
            guard let index = items.firstIndex(of:catalog.focus) else { return }
            let row = index / 3 + direction
            guard row >= 0, row * 3 < items.count else { return }
            catalog.focus = items[min(index+direction*3,items.count-1)]
            refresh()
        case 49: quickLookKeys ? inspect() : keep()
        case 36: inspect()
        case 53:
            if pinned != nil { compare() }
            else if zoom { inspect() }
            else { all() }
        default: super.keyDown(with:event)
        }
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        guard control === search, commandSelector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        window?.makeFirstResponder(self)
        return true
    }
    func controlTextDidChange(_ notification: Notification) {
        pinned = nil
        zoom = false
        catalog.query = search.stringValue
        refresh()
    }
    @objc func all() {
        pinned = nil
        catalog.query = ""; search.stringValue = ""
        catalog.pickedOnly = false; catalog.reference = nil; zoom = false
        refresh()
    }
    @objc func picks() {
        all()
        catalog.pickedOnly = true
        refresh()
    }
    @objc func similar() {
        let ref = catalog.reference == nil ? catalog.focus : nil
        all()
        catalog.reference = ref
        refresh()
    }
    @objc func previousPage() { pinned == nil ? go(page-1) : moveFocus(-1) }
    @objc func nextPage() { pinned == nil ? go(page+1) : moveFocus(1) }
    func go(_ number: Int) {
        let index = number * (zoom ? 1 : 3)
        let order = catalog.order
        if order.indices.contains(index) { catalog.focus = order[index]; refresh() }
    }
    @objc func toggleKeys(_ item: NSMenuItem) {
        quickLookKeys.toggle()
        UserDefaults.standard.set(quickLookKeys, forKey:"QuickLookKeys")
        item.state = quickLookKeys ? .on : .off
        needsDisplay = true
    }
    @objc func compare() {
        guard !working else { return }
        if pinned == nil {
            guard catalog.order.count > 1 else { return }
            pinned = catalog.focus
            catalog.move(1)
        } else { pinned = nil }
        center = NSPoint(x:0.5,y:0.5)
        zoom = false
        window?.makeFirstResponder(self)
        refresh()
    }
    @objc func inspect() {
        guard !catalog.order.isEmpty else { return }
        if !zoom { center = NSPoint(x:0.5,y:0.5) }
        window?.makeFirstResponder(self)
        zoom.toggle(); refresh()
    }
    @objc func keep() {
        guard !catalog.order.isEmpty else { return }
        catalog.toggle(); refresh()
    }
    @objc func samples() {
        guard !working else { return }
        progress = nil
        previews.removeAll()
        catalog = Catalog(Frame.examples())
        message = tr("AI sample photos  ·  Originals stay on your Mac", "AI 合成样片  ·  原图只在本机处理")
        all()
    }
    @objc func openFiles() {
        guard !working, let window else { return }
        let dialog = NSOpenPanel()
        dialog.canChooseFiles = true
        dialog.canChooseDirectories = true
        dialog.allowsMultipleSelection = true
        dialog.allowedContentTypes = [.image, .folder]
        dialog.message = tr("Choose one burst or folder. Up to 100 images replace the current set.",
                            "选择一组照片或文件夹。最多读取 100 张，将替换当前组。")
        dialog.beginSheetModal(for:window) { result in
            if result == .OK { self.load(dialog.urls) }
        }
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !working else { return [] }
        drag = true; needsDisplay = true; return .copy
    }
    override func draggingExited(_ sender: NSDraggingInfo?) { drag = false; needsDisplay = true }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        drag = false; needsDisplay = true
        guard !working, let urls = sender.draggingPasteboard.readObjects(forClasses:[NSURL.self],
            options:[.urlReadingFileURLsOnly:true]) as? [URL], !urls.isEmpty else { return false }
        load(urls)
        return true
    }
    func load(_ urls: [URL]) {
        guard !working else { return }
        working = true
        message = tr("Analysing locally…","正在本机分析…")
        refresh()
        DispatchQueue.global(qos:.userInitiated).async {
            let result = Frame.read(urls)
            DispatchQueue.main.async {
                self.working = false
                self.receive(result)
            }
        }
    }
    func receive(_ result: (frames:[Frame],skipped:Int)) {
        if result.frames.isEmpty {
            message = tr("No readable photos. Kept the previous set.","无可读照片，已保留上一组。")
            refresh()
        } else {
            previews.removeAll()
            catalog = Catalog(result.frames)
            progress = progressDirectory.flatMap { PickProgress(result.frames, directory:$0) }
            let restored = progress?.restore(into:&catalog) == true
            let skipped = result.skipped > 0 ? tr("  ·  \(result.skipped) skipped","  ·  跳过 \(result.skipped) 张") : ""
            let status = restored ? tr("Resumed \(catalog.selected.count) picks","已恢复选片进度 · 已选 \(catalog.selected.count) 张") :
                tr("Analysed on this Mac","已在本机分析")
            message = tr("\(result.frames.count) photos  ·  ","\(result.frames.count) 张  ·  ") + status + skipped
            window?.makeFirstResponder(self)
            all()
        }
    }
    @objc func save() {
        guard !working, !catalog.selected.isEmpty, let window else { return }
        let dialog = NSOpenPanel()
        dialog.canChooseDirectories = true
        dialog.canChooseFiles = false
        dialog.canCreateDirectories = true
        dialog.prompt = tr("Export","导出")
        dialog.message = tr("Save 5-star XMP sidecars and picks.json in a new folder.","将五星 XMP 与 picks.json 清单保存到新建子目录。")
        let copies = NSButton(checkboxWithTitle:tr("Include copies with original metadata","同时复制原图（保留原始元数据）"),target:nil,action:nil)
        copies.sizeToFit()
        dialog.accessoryView = copies
        dialog.beginSheetModal(for:window) { result in
            if result == .OK, let folder = dialog.url { self.write(folder, copies.state == .on) }
        }
    }
    func write(_ folder: URL, _ originals: Bool) {
        let snapshot = catalog
        working = true
        message = tr("Exporting…","正在导出…")
        refresh()
        DispatchQueue.global(qos:.userInitiated).async {
            let output = try? snapshot.export(to:folder,originals:originals)
            DispatchQueue.main.async {
                self.working = false
                if let output {
                    self.message = tr("Saved \(snapshot.selected.count) picks  ·  ","已保存 \(snapshot.selected.count) 张  ·  ") + output.lastPathComponent
                } else { self.message = tr("Export failed. Check access and space.","导出失败，请检查目录权限和可用空间。") }
                self.refresh()
            }
        }
    }
}
