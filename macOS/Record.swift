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
    precondition(board.catalog.order == [2])
    print("AppKit offscreen import, inspect, similarity, selection, export, invalid inputs and search passed")
}

private func clickAndInspect(board:Workspace,click:(String)->Void,snap:(String)throws->Void) throws {
    click("zoom")
    precondition(board.zoom)
    try snap("inspect")
    click("zoom")
}
