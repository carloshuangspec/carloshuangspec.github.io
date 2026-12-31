import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var board: Workspace!
    var queued: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let app = NSApplication.shared
        app.appearance = NSAppearance(named: .darkAqua)
        let frame = NSRect(x:0, y:0, width:1180, height:754)
        board = Workspace(frame:frame)
        window = NSWindow(contentRect:frame, styleMask:[.titled,.closable,.miniaturizable,.resizable], backing:.buffered, defer:false)
        window.title = "Framepick"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width:1020,height:704)
        window.contentView = board
        window.setFrameAutosaveName("FramepickWorkspace")
        window.center()
        let main = NSMenu()
        func menu(_ title: String) -> NSMenu {
            let item = NSMenuItem()
            main.addItem(item)
            let child = NSMenu(title:title)
            item.submenu = child
            return child
        }
        let info = menu("Framepick")
        info.addItem(withTitle:tr("About Framepick","关于 Framepick"), action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent:"")
        let keys = info.addItem(withTitle:tr("Use Space to preview, P to pick","空格预览，P 选片"),
                                action:#selector(Workspace.toggleKeys(_:)), keyEquivalent:"")
        keys.target = board
        keys.state = board.quickLookKeys ? .on : .off
        info.addItem(.separator())
        info.addItem(withTitle:tr("Quit Framepick","退出 Framepick"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file = menu(tr("File","文件"))
        file.addItem(withTitle:tr("Import…","导入…"),action:#selector(Workspace.openFiles),keyEquivalent:"o").target = board
        file.addItem(withTitle:tr("Export picks…","导出所选…"),action:#selector(Workspace.save),keyEquivalent:"e").target = board
        file.addItem(withTitle:tr("Show samples","使用样片"),action:#selector(Workspace.samples),keyEquivalent:"0").target = board
        file.addItem(withTitle:tr("Close","关闭"),action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        file.addItem(withTitle:tr("Apple Photos…","照片图库…"),action:#selector(Workspace.choosePhotos),keyEquivalent:"i").target = board
        let edit = menu(tr("Edit","编辑"))
        edit.addItem(withTitle:tr("Undo classification","撤销分类"),action:#selector(Workspace.undoChange),keyEquivalent:"z").target = board
        for (text,key,selector) in [(tr("Cut","剪切"),"x","cut:"),(tr("Copy","复制"),"c","copy:"),
                                    (tr("Paste","粘贴"),"v","paste:"),(tr("Select All","全选"),"a","selectAll:")] {
            edit.addItem(withTitle:text,action:Selector(selector),keyEquivalent:key)
        }
        app.mainMenu = main
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(board)
        if !queued.isEmpty { board.load(queued); queued.removeAll() }
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        if let board { board.load(urls.filter(\.isFileURL)) } else { queued += urls.filter(\.isFileURL) }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if board?.working == true { NSSound.beep(); return .terminateCancel }
        return .terminateNow
    }
}

let app = NSApplication.shared
#if RECORD
app.setActivationPolicy(.prohibited)
try recordDemo()
#else
let delegate = AppDelegate()
app.delegate = delegate
app.run()
#endif
