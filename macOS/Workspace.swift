import AppKit
import Photos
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
    var albumNames = Workspace.names
    var history = [ReviewUndo]()
    var scanning: Progress?
    var autoCompare = true
    private var previewZoom = false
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
        add("photos",tr("Photos","照片图库"),#selector(choosePhotos))
        add("cancel",tr("Cancel","取消"),#selector(cancelScan))
        add("undo",tr("Undo","撤销"),#selector(undoChange))
        add("settings",tr("Names","相簿名"),#selector(editNames))
        add("sync",tr("Add to Albums…","加入相簿…"),#selector(syncAlbums))
        for (i,key) in ["soft","good","blur","1","2","3"].enumerated() {
            add(key,"",#selector(filterReview(_:)))
            controls[key]?.tag = i-2
        }
        add("reject",tr("X   Blur","X   糊片"),#selector(markSoft))
        add("ok",tr("U   Not blurry","U   不糊"),#selector(notSoft))
        for (key,step) in [("prevGroup",-1),("nextGroup",1)] {
            add(key,step == -1 ? "‹" : "›",#selector(changeGroup(_:)))
            controls[key]?.tag = step
        }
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
        if !catalog.groups.suspects.isEmpty { catalog.review = .suspects }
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
        place("photos",w-346,19,101,38)
        place("cancel",w-237,19,82,38)
        let part = (w - 56 - 94 - 128 - 7*7)/6
        for (i,key) in ["soft","good","blur","1","2","3"].enumerated() {
            place(key,28 + CGFloat(i)*(part+7),143,part,34)
        }
        place("settings",w-257,143,94,34)
        place("sync",w-156,143,128,34)
        place("prevGroup",28,187,34,30)
        place("nextGroup",240,187,34,30)
        place("reject",w-350,186,110,32)
        place("ok",w-233,186,110,32)
        place("undo",w-116,186,88,32)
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
        if catalog.review == .suspects && !order.isEmpty && autoCompare && !catalog.frames.isEmpty {
            let batch = catalog.groups.batches[catalog.groups.membership[catalog.focus]]
            pinned = batch.filter { $0 != catalog.focus && catalog.routes[$0] != 0 }.max {
                catalog.frames[$0].stats.detail < catalog.frames[$1].stats.detail
            }
            if pinned == nil { zoom = true }
        }
        if let anchor = pinned, catalog.review != .suspects {
            if !order.contains(anchor) || order.count < 2 {
                pinned = nil
                zoom = false
            } else if catalog.focus == anchor {
                catalog.focus = order.first(where: { $0 != anchor })!
            }
        }
        if order.isEmpty { pinned = nil }
        if !working {
            do { try progress?.save(catalog) }
            catch { message = tr("Cannot save progress. Export before closing.", "进度保存失败，关闭前请导出。") }
        }
        let position = order.firstIndex(of:catalog.focus) ?? 0
        if order.isEmpty { zoom = false }
        let width = zoom || pinned != nil ? 1 : 3
        page = position / width
        controls["cancel"]?.isHidden = scanning == nil
        controls["sample"]?.isHidden = scanning != nil
        let counts = Dictionary(grouping:catalog.routes.values,by:{$0}).mapValues(\.count)
        let pending = catalog.groups.suspects.filter { catalog.routes[$0] == nil && !catalog.selected.contains($0) }.count
        controls["soft"]?.title = tr("Check blur ","疑似糊片 ") + "\(pending)"
        controls["good"]?.title = tr("Good ","好片 ") + "\(catalog.frames.count-pending-(counts[0] ?? 0))"
        controls["soft"]?.active = catalog.review == .suspects
        controls["good"]?.active = catalog.review == .good
        for (i,key) in ["blur","1","2","3"].enumerated() {
            let title = i == 0 ? tr("Blur","已确认糊片") : "\(i)  " + String(albumNames[i].prefix(8))
            controls[key]?.title = title + "  \(counts[i] ?? 0)"
            controls[key]?.toolTip = albumNames[i]
            controls[key]?.active = catalog.review == .album(i)
        }
        controls["all"]?.title = tr("All ","全部 ") + "\(catalog.frames.count)"
        controls["all"]?.active = !catalog.pickedOnly && catalog.reference == nil && catalog.group == nil && catalog.review == .all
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
            case "cancel": enabled = scanning != nil
            case "reject","ok": enabled = enabled && !order.isEmpty
            case "undo": enabled = enabled && !history.isEmpty
            case "sync": enabled = enabled && (catalog.frames.first?.asset != nil || catalog.frames.first?.source != nil) && catalog.routes.values.contains(where:{ $0 >= 0 })
            case "prevGroup": enabled = enabled && (catalog.group ?? 1) > 0
            case "nextGroup": enabled = enabled && (catalog.group ?? -1)+1 < catalog.groups.batches.count
            case "export": enabled = enabled && !catalog.selected.isEmpty
            case "compare": enabled = enabled && (catalog.review == .suspects ? !order.isEmpty && catalog.groups.batches[catalog.groups.membership[catalog.focus]].count > 1 : order.count >= 2)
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

    private var displayedFrames: [Int] {
        if let anchor = pinned { return [anchor,catalog.focus] }
        let count = zoom ? 1 : 3
        return Array(catalog.order.dropFirst(page*count).prefix(count))
    }

    private func updatePreviews() {
        previewVersion += 1
        decoding.cancelAllOperations()
        if previewZoom != zoom { previews.removeAll(); previewZoom = zoom }
        let targets = displayedFrames
        let resolution = zoom ? 3000 : 960
        previews = previews.filter { targets.contains($0.key) }
        for index in targets where previews[index] == nil {
            let frame = catalog.frames[index]
            guard frame.source != nil || frame.asset != nil else { continue }
            let version = previewVersion
            decoding.addOperation { [weak self] in
                let image = frame.source.flatMap { Frame.decode($0,edge:resolution) } ?? frame.asset.flatMap { PhotosBridge.preview($0,edge:resolution) }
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
        label(message, NSRect(x:240,y:17,width:w-600,height:42),13,secondary)
        let order = catalog.order
        let count = pinned != nil ? 2 : zoom ? 1 : min(3,max(1,order.count))
        let start = page * count
        var progress = order.isEmpty ? "0 / 0" : "\(start+1)–\(min(start+count, order.count))  /  \(order.count)"
        let displayed = displayedFrames
        let number = catalog.group ?? (catalog.groups.membership.indices.contains(catalog.focus) ? catalog.groups.membership[catalog.focus] : 0)
        let groupText = tr("Group ","分组 ") + "\(number+1) / \(catalog.groups.batches.count)"
        label(groupText,NSRect(x:63,y:186,width:175,height:32),13,catalog.group == nil ? secondary : lime,.medium,.center)
        label(tr("[ ] Groups    1 2 3 Sort    ⌥1–5 Stars","[ ] 切组    1 2 3 分类    ⌥1–5 星级"),NSRect(x:286,y:187,width:w-642,height:30),12,secondary)

        if let anchor = pinned {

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
            let rect = NSRect(x:28 + CGFloat(slot)*(width+16),y:229,width:width,height:h-329)
            cards.append((rect,index))
            drawCard(catalog.frames[index], index, rect)
        }
        block(NSRect(x:28,y:h-94,width:w-56,height:1),hairline)
        let keys = quickLookKeys ? tr("← →  Move    P  Pick    Space  Zoom","← → 切换    P 选片    空格 放大") :
            tr("← →  Move    Space  Pick    ↵  Zoom","← → 切换    空格 选片    回车 放大")
        let note = catalog.review == .suspects ? tr("X  Confirm blur    U  Not blurry    Z  Undo","X 确认糊片    U 不糊    Z 撤销") : pinned == nil ? tr("C  Compare    /    Local analysis", "C 并排对比    /    本机分析") :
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
        let id = NSRect(x:r.minX+14,y:r.minY+14,width:60,height:28)
        block(id,shade,7)
        label(String(format:"%02d",index+1),id,14,.white,.semibold,.center,mono:true)
        let mark = NSRect(x:r.maxX-47,y:r.minY+14,width:32,height:32)
        block(mark,picked ? lime : shade,16,stroke:picked ? lime : .white)
        label(picked ? "✓" : "+",mark,20,picked ? ink : .white,.semibold,.center)
        var tags = [String]()
        if f.partner != nil { tags.append("RAW + JPG") }
        if let route = catalog.routes[index] {
            if route == 0 { tags.append(tr("Blur","糊片")) }
            else if route > 0 { tags.append("\(route) · " + albumNames[route]) }
        } else if catalog.groups.suspects.contains(index) && !picked {
            tags.append(tr("Check focus","疑似糊片"))
        }
        if picked { tags.append("\(catalog.rating(index))★") }
        if !tags.isEmpty {
            let title = tags.joined(separator:"   ")
            let box = NSRect(x:r.minX+80,y:r.minY+14,width:min(r.width-138,CGFloat(title.count)*12+22),height:28)
            block(box,shade,7)
            label(title,box.insetBy(dx:5,dy:0),12,.white,.semibold,.center)
        }
        if f.noPreview {
            label(tr("RAW · No preview","RAW · 无可用预览"),area,16,secondary,.medium,.center)
        }
        if index == catalog.top && !f.noPreview && !catalog.groups.suspects.contains(index) && catalog.routes[index] != 0 {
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
                remember(i)
                catalog.rate(i, catalog.selected.contains(i) ? 0 : 5)
                if catalog.review == .suspects { pinned = nil; zoom = false }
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
        if event.modifierFlags.contains(.option), let value = [18:1,19:2,20:3,21:4,23:5,29:0][Int(event.keyCode)] {
            if !catalog.order.isEmpty {
                remember(catalog.focus)
                catalog.rate(catalog.focus,value)
                pinned = nil; zoom = false; refresh()
            }
            return
        }
        guard event.modifierFlags.intersection([.command,.control,.option]).isEmpty else {
            super.keyDown(with:event)
            return
        }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "1": routeCurrent(1); return
        case "2": routeCurrent(2); return
        case "3": routeCurrent(3); return
        case "[": stepGroup(-1); return
        case "]": stepGroup(1); return
        case "x": markSoft(); return
        case "u": notSoft(); return
        case "z": undoChange(); return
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
        clearFilter()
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
        if catalog.review == .suspects { autoCompare = pinned == nil }
        if pinned == nil && catalog.review == .suspects {
            guard !catalog.order.isEmpty else { return }
            let batch = catalog.groups.batches[catalog.groups.membership[catalog.focus]]
            pinned = batch.filter { $0 != catalog.focus }.max { catalog.frames[$0].stats.detail < catalog.frames[$1].stats.detail }
        } else if pinned == nil {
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
        remember(catalog.focus)
        catalog.toggle()
        if catalog.review == .suspects { pinned = nil; zoom = false }
        refresh()
    }
    @objc func samples() {
        guard !working else { return }
        progress = nil
        history.removeAll()
        previews.removeAll()
        catalog = Catalog(Frame.examples())
        message = tr("AI sample photos  ·  Originals stay on your Mac", "AI 合成样片  ·  原图只在本机处理")
        clearFilter()
        if !catalog.groups.suspects.isEmpty { catalog.review = .suspects }
        refresh()
    }
    @objc func openFiles() {
        guard !working, let window else { return }
        let dialog = NSOpenPanel()
        dialog.canChooseFiles = true
        dialog.canChooseDirectories = true
        dialog.allowsMultipleSelection = true
        dialog.allowedContentTypes = [.image, .folder]
        dialog.message = tr("Choose files or a folder. Subfolders are included.",
                            "选择一组照片或文件夹，会扫描其子目录。")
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
        startScan { task,update in Frame.read(urls,progress:task,update:update) }
    }
    func receive(_ result: (frames:[Frame],skipped:Int)) {
        if result.frames.isEmpty {
            message = tr("No readable photos. Kept the previous set.","无可读照片，已保留上一组。")
            refresh()
        } else {
            previews.removeAll()
            history.removeAll()
            clearFilter()
            catalog = Catalog(result.frames)
            progress = progressDirectory.flatMap { PickProgress(result.frames, directory:$0) }
            let restored = progress?.restore(into:&catalog) == true
            if restored { catalog.group = nil }
            if (!restored || catalog.routes.isEmpty || catalog.routes[catalog.focus] == nil), catalog.groups.suspects.contains(where:{ catalog.routes[$0] == nil && !catalog.selected.contains($0) }) {
                catalog.group = nil
                catalog.review = .suspects
            }
            let skipped = result.skipped > 0 ? tr("  ·  \(result.skipped) skipped","  ·  跳过 \(result.skipped) 张") : ""
            let status = restored ? tr("Resumed \(catalog.selected.count) picks","已恢复选片进度 · 已选 \(catalog.selected.count) 张") :
                tr("Analysed on this Mac","已在本机分析")
            message = tr("\(result.frames.count) photos  ·  ","\(result.frames.count) 张  ·  ") + status + skipped + (catalog.groups.pairs > 0 ? "  ·  \(catalog.groups.pairs) RAW+JPG" : "")
            window?.makeFirstResponder(self)
            refresh()
        }
    }
    @objc func save() {
        guard !working, !catalog.selected.isEmpty, let window else { return }
        let dialog = NSOpenPanel()
        dialog.canChooseDirectories = true
        dialog.canChooseFiles = false
        dialog.canCreateDirectories = true
        dialog.prompt = tr("Export","导出")
        dialog.message = tr("Save ratings and picks.json. Lightroom mode copies originals with metadata and includes the rating plug-in.","保存星级 XMP 和清单。Lightroom 模式会复制原图（保留元数据）并附带评级插件。")
        let copies = NSButton(checkboxWithTitle:tr("Lightroom Classic (beta) · Include original copies","Lightroom Classic（实验）· 包含原图副本"),target:nil,action:nil)
        copies.sizeToFit()
        dialog.accessoryView = copies
        dialog.beginSheetModal(for:window) { result in
            if result == .OK, let folder = dialog.url { self.write(folder, copies.state == .on, lightroom:copies.state == .on) }
        }
    }
    func write(_ folder: URL, _ originals: Bool, lightroom:Bool = false) {
        let snapshot = catalog
        working = true
        message = tr("Exporting…","正在导出…")
        refresh()
        DispatchQueue.global(qos:.userInitiated).async {
            let output = Result { try snapshot.export(to:folder,originals:originals,lightroom:lightroom) }
            DispatchQueue.main.async {
                self.working = false
                switch output {
                case .success(let output):
                    self.message = tr("Saved \(snapshot.selected.count) picks  ·  ","已保存 \(snapshot.selected.count) 张  ·  ") + output.lastPathComponent
                case .failure(let error): self.message = error.localizedDescription
                }
                self.refresh()
            }
        }
    }
}
