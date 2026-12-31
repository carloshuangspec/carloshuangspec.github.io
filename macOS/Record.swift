// Test-only target. Exercise the production AppKit view offscreen with synthetic fixtures.
import AppKit

func recordDemo() throws {
    let fm = FileManager.default
    let output = URL(fileURLWithPath: CommandLine.arguments[1],isDirectory:true)
    let input = output.appendingPathComponent("incoming")
    let dest = output.appendingPathComponent("exports")
    try fm.createDirectory(at: input, withIntermediateDirectories:true)
    try fm.createDirectory(at: dest, withIntermediateDirectories:false)
    NSApp.appearance = NSAppearance(named:.darkAqua)
    let board = Workspace(frame:NSRect(x:0,y:0,width:1280,height:824))
    board.progressDirectory = output.appendingPathComponent("test-progress")
    let window = NSWindow(contentRect: board.frame, styleMask:[.borderless], backing:.buffered, defer:false)
    window.contentView = board
    window.appearance = NSAppearance(named:.darkAqua)
    board.layoutSubtreeIfNeeded()
    func settle() {
        let deadline = Date().addingTimeInterval(12)
        repeat {
            RunLoop.current.run(until:Date().addingTimeInterval(0.035))
        } while board.working && Date() < deadline
        precondition(!board.working && !window.isVisible)
    }
    func snap(_ name: String) throws {
        settle()
        board.layoutSubtreeIfNeeded()
        let rep = board.bitmapImageRepForCachingDisplay(in:board.bounds)!
        board.cacheDisplay(in:board.bounds,to:rep)
        let png = rep.representation(using:.png,properties:[:])!
        try png.write(to:output.appendingPathComponent(name + ".png"))
    }
    func click(_ id: String) {
        let control = board.controls[id]!
        precondition(control.isEnabled)
        control.performClick(nil)
        settle()
    }
    precondition(board.catalog.frames.count == 3)
    try snap("samples")
    for f in board.catalog.frames {
        let data = NSBitmapImageRep(cgImage:f.thumb).representation(using:.png,properties:[:])!
        try data.write(to:input.appendingPathComponent(f.name))
    }
    board.load([input])
    settle()
    precondition(board.catalog.frames.count == 3 && board.catalog.frames.allSatisfy { $0.source != nil })
    print("metrics",board.catalog.frames.map { [$0.stats.detail,$0.stats.mean,$0.stats.clipped,$0.stats.score] })
    print("suspects",board.catalog.groups.suspects.sorted())
    if board.catalog.review == .suspects {
        try snap("review")
        precondition(board.pinned != nil)
        try snap("compareBlur")
        click("compare")
        click("all")
        board.catalog.focus = board.catalog.top
        board.refresh()
    }
    try snap("imported")
    let series = Array(repeating:board.catalog.frames[2], count:39) + [board.catalog.frames[1]]
    let spaced = (0..<8).map { $0 * (series.count-1) / 7 }
    let firstScore = series.prefix(8).map { $0.stats.detail }.max()!
    let spreadScore = spaced.map { series[$0].stats.detail }.max()!
    print("40-frame synthetic case: first eight vs spread",firstScore,spreadScore,spaced)
    try clickAndInspect(board:board, click:click, snap:snap)
    click("similar")
    precondition(board.catalog.order.first == board.catalog.focus)
    try snap("similar")
    click("similar")
    if board.catalog.focus > 0 { board.catalog.move(-1) } else { board.catalog.move(1) }
    board.refresh()
    try snap("second")
    click("keep")
    precondition(board.catalog.selected.count == 2)
    try snap("pair")
    click("picked")
    precondition(board.catalog.order.count == 2)
    try snap("selected")
    func press(_ code: UInt16, _ chars: String = "") {
        let key = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:0,
                                  windowNumber:window.windowNumber,context:nil,characters:chars,
                                  charactersIgnoringModifiers:chars,isARepeat:false,keyCode:code)!
        board.keyDown(with:key)
        settle()
    }
    board.quickLookKeys = true
    let picks = board.catalog.selected
    press(49," ")
    precondition(board.zoom && board.catalog.selected == picks)
    press(53)
    precondition(!board.zoom && board.catalog.order.count == 2)
    click("compare")
    let fixed = board.pinned!
    let right = board.catalog.focus
    precondition(fixed != right)
    press(124)
    precondition(board.catalog.focus == right)
    try snap("compare")
    let point = NSPoint(x:board.cards[0].0.midX,y:board.cards[0].0.minY+155)
    let down = NSEvent.mouseEvent(with:.leftMouseDown,location:board.convert(point,to:nil),modifierFlags:[],
                                 timestamp:0,windowNumber:window.windowNumber,context:nil,eventNumber:10,
                                 clickCount:1,pressure:1)!
    board.mouseDown(with:down)
    precondition(board.zoom && board.center.y < 0.5)
    try snap("detail")
    press(35,"p")
    precondition(board.pinned == nil && board.catalog.selected == [fixed])
    click("all")
    board.catalog.focus = right
    board.refresh()
    press(35,"p")
    precondition(board.catalog.selected == picks)
    press(8,"c")
    let anchor = board.pinned!
    let candidate = board.catalog.focus
    press(124)
    precondition(board.pinned == anchor && board.catalog.focus != anchor && board.catalog.focus != candidate)
    press(53)
    precondition(!board.zoom && board.pinned == nil)
    board.catalog.focus = right
    board.refresh()
    let current = board.catalog.frames[board.catalog.focus].name
    let savedNames = Set(board.catalog.selected.map { board.catalog.frames[$0].name })
    let reversed = board.catalog.frames.compactMap(\.source).reversed()
    click("sample")
    board.load(Array(reversed))
    settle()
    if board.catalog.review == .all { precondition(board.catalog.frames[board.catalog.focus].name == current) }
    precondition(Set(board.catalog.selected.map { board.catalog.frames[$0].name }) == savedNames)
    click("all")
    let file = PickProgress(board.catalog.frames, directory:board.progressDirectory!)!.file
    let json = try String(contentsOf:file,encoding:.utf8)
    precondition(!json.contains("COAST") && !json.contains(input.path))
    try snap("resumed")
    print("PASS: Quick Look keys, pinned comparison, shared zoom, order-independent private progress")
    board.write(dest,true)
    settle()
    let dirs = try fm.contentsOfDirectory(at:dest,includingPropertiesForKeys:nil)
    precondition(dirs.count == 1)
    let files = try fm.contentsOfDirectory(at:dirs[0],includingPropertiesForKeys:nil)
    precondition(files.filter { $0.pathExtension == "xmp" }.count == 2 && files.count == 5)
    try snap("exported")
    print("exported",files.map(\.lastPathComponent).sorted())
    let invalid = input.appendingPathComponent("bad.jpg")
    try Data([0,1]).write(to:invalid)
    precondition(Frame.read([invalid]).frames.isEmpty)
    precondition(Frame.read([input]).skipped == 1)
    click("all")
    board.search.stringValue = "003"
    board.controlTextDidChange(Notification(name:NSSearchField.textDidChangeNotification))
    precondition(board.catalog.order.map { board.catalog.frames[$0].name } == ["COAST_003.png"])
    window.makeFirstResponder(board.search)
    let fieldEditor = board.search.currentEditor() as! NSTextView
    precondition(board.control(board.search, textView:fieldEditor, doCommandBy:#selector(NSResponder.cancelOperation(_:))))
    precondition(window.firstResponder === board && board.search.stringValue == "003")
    click("all")
    let original = board.catalog.frames
    board.catalog.focus = 0
    board.refresh()
    press(7,"x")
    precondition(board.catalog.routes[0] == 0 && board.catalog.rating(0) == 0)
    press(6,"z")
    precondition(board.catalog.routes[0] == nil)
    press(18,"1")
    press(19,"2")
    press(20,"3")
    precondition(board.catalog.routes == [0:1,1:2,2:3])
    try snap("albums")
    board.load(Array(reversed))
    settle()
    precondition(board.catalog.routes == [0:1,1:2,2:3])
    board.catalog.rate(0,3)
    board.catalog.classify(0,as:0)
    precondition(board.catalog.rating(0) == 0)
    board.catalog.rate(0,4)
    precondition(board.catalog.routes[0] == nil && board.catalog.rating(0) == 4)
    board.catalog.rate(0,0)
    print("PASS: X / undo, 1-3 routing, auto-advance, resume, rating exclusion")
    board.catalog.selected = []
    board.refresh()
    board.load(Array(reversed))
    settle()
    precondition(board.catalog.selected.isEmpty)
    try Data("{}".utf8).write(to:file,options:.atomic)
    board.load(Array(reversed))
    settle()
    precondition(board.catalog.selected == [board.catalog.top])
    board.receive((frames:Array(original.prefix(1)),skipped:0))
    precondition(board.controls["compare"]?.isEnabled == false)
    board.receive((frames:original+Frame.examples(),skipped:0))
    click("all")
    board.catalog.focus = 1
    board.refresh()
    press(125)
    precondition(board.catalog.focus == 4)
    press(126)
    precondition(board.catalog.focus == 1)
    board.quickLookKeys = false
    let initial = board.catalog.selected
    press(49," ")
    precondition(!board.zoom && board.catalog.selected != initial)
    print("PASS: empty picks, invalid progress, single frame, row navigation and classic keys")
    if ProcessInfo.processInfo.environment["FP_BENCH"] != nil {
        try runBatchTests(output:output)
    }
    print("AppKit offscreen import, inspect, similarity, selection, export, invalid inputs and search passed")
}

private func clickAndInspect(board:Workspace,click:(String)->Void,snap:(String)throws->Void) throws {
    click("zoom")
    precondition(board.zoom)
    try snap("inspect")
    click("zoom")
}

private func runBatchTests(output:URL) throws {
    let root = URL(fileURLWithPath:ProcessInfo.processInfo.environment["FP_BENCH"]!,isDirectory:true)
    let pairs = Frame.read([root.appendingPathComponent("pairs")])
    print("pairs read",pairs.files,pairs.frames.count,pairs.skipped,pairs.frames.map { ($0.name,$0.partner != nil) })
    var catalog = Catalog(pairs.frames)
    let paired = pairs.frames.indices.filter { pairs.frames[$0].partner != nil }
    precondition(paired.count == 2 && pairs.frames.count + paired.count + pairs.skipped == 7)
    catalog.selected = []
    for (j,i) in paired.enumerated() { catalog.rate(i, j+3) }
    let target = try catalog.export(to:output,originals:true,lightroom:true)
    let files = try FileManager.default.contentsOfDirectory(atPath:target.path)
    precondition(files.count == 9)
    print("handoff",target.lastPathComponent,files.sorted())
    let begin = Date()
    let batch = Frame.read([root.appendingPathComponent("batch")])
    var all = Catalog(batch.frames)
    let elapsed = Date().timeIntervalSince(begin)
    let groups = all.groups
    let expected = Set(batch.frames.indices.filter { $0 % 10 == 2 })
    print("BATCH photos",batch.frames.count,"skipped",batch.skipped,"groups",groups.batches.count,
          "unique",Set(groups.batches.flatMap { $0 }).count,"seconds",elapsed)
    print("blur test positives",groups.suspects.count,"expected",expected.count,"matched",groups.suspects.intersection(expected).count)
    precondition(batch.frames.count == 3200 && batch.skipped == 0 && groups.batches.count == 320)
    precondition(groups.batches.allSatisfy { $0.count == 10 } && Set(groups.batches.flatMap{$0}).count == 3200)
    precondition(groups.suspects == expected)
    for i in batch.frames.indices {
        if expected.contains(i) { all.classify(i,as:0) }
        else { all.classify(i,as:1+i%3); all.rate(i,1+i%5) }
    }
    let dir = output.appendingPathComponent("batch-progress")
    var progress = PickProgress(batch.frames,directory:dir)!
    try progress.save(all)
    var copy = Catalog(batch.frames)
    let reload = PickProgress(copy.frames,directory:dir)!
    precondition(reload.restore(into:&copy) && copy.selected == all.selected && copy.routes == all.routes && copy.stars == all.stars)
    print("PASS 3200 restored, selected",copy.selected.count)
}
