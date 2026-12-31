import AppKit

struct ReviewUndo {
    let index: Int
    let rating: Int
    let route: Int?
    let review: Catalog.Review
    let group: Int?
}

extension Workspace {
    static var names: [String] {
        if let names = UserDefaults.standard.stringArray(forKey:"AlbumTitles"), names.count == 4 { return names }
        return [tr("Framepick Blur","Framepick 糊片"),tr("Keep","精选"),tr("Edit","待修"),tr("Share","分享")]
    }

    @objc func editNames() {
        guard let window, !working else { return }
        let alert = NSAlert()
        alert.messageText = tr("Assign photos with one key","自定义分类相簿")
        alert.informativeText = tr("Match an existing album by its exact name, or type a new name. Changes also apply to pending picks. Only Photos imports can sync.",
                                   "填写已有相簿的准确名称，或输入新名字。更名也会应用到待同步分类。仅从「照片」导入的项目可同步。")
        let box = NSView(frame:NSRect(x:0,y:0,width:335,height:144))
        var fields = [NSTextField]()
        for i in albumNames.indices {
            let y = 109-i*36
            let tag = NSTextField(labelWithString:i == 0 ? tr("X · Blur","X · 糊片") : "\(i)")
            tag.frame = NSRect(x:0,y:y+3,width:70,height:22)
            box.addSubview(tag)
            let input = NSTextField(string:albumNames[i])
            input.frame = NSRect(x:72,y:y,width:256,height:27)
            fields.append(input)
            box.addSubview(input)
        }
        alert.accessoryView = box
        alert.addButton(withTitle:tr("Save","保存"))
        alert.addButton(withTitle:tr("Cancel","取消"))
        alert.beginSheetModal(for:window) { response in
            guard response == .alertFirstButtonReturn else { return }
            let values = fields.map { $0.stringValue.trimmingCharacters(in:.whitespacesAndNewlines) }
            guard values.allSatisfy({ !$0.isEmpty && $0.count <= 80 }), Set(values.map { $0.lowercased() }).count == 4 else {
                self.message = tr("Use four different names (1–80 characters).","请使用 4 个不同的名字（1–80 字）。")
                self.needsDisplay = true
                return
            }
            self.albumNames = values
            UserDefaults.standard.set(values,forKey:"AlbumTitles")
            self.refresh()
        }
    }

    @objc func filterReview(_ sender: NSButton) {
        let review: Catalog.Review = sender.tag == -2 ? .suspects : sender.tag == -1 ? .good : .album(sender.tag)
        let previous = catalog.review
        clearFilter()
        catalog.review = previous == review ? .all : review
        if let first = catalog.order.first { catalog.focus = first }
        window?.makeFirstResponder(self)
        refresh()
    }

    func clearFilter() {
        autoCompare = true
        pinned = nil
        catalog.query = ""; search.stringValue = ""
        catalog.review = .all
        catalog.group = nil
        catalog.pickedOnly = false
        catalog.reference = nil
        zoom = false
    }

    @objc func changeGroup(_ sender:NSButton) { stepGroup(sender.tag) }
    func stepGroup(_ step:Int) {
        guard !catalog.frames.isEmpty else { return }
        let old = catalog.group
        let which = old.map { $0 + step } ?? catalog.groups.membership[catalog.focus]
        guard catalog.groups.batches.indices.contains(which) else { return }
        clearFilter()
        catalog.group = which
        catalog.focus = catalog.top
        window?.makeFirstResponder(self)
        refresh()
    }

    func remember(_ index:Int) {
        history.append(ReviewUndo(index:index,rating:catalog.rating(index),route:catalog.routes[index],
                                  review:catalog.review,group:catalog.group))
        if history.count > 100 { history.removeFirst() }
    }

    @objc func undoChange() {
        guard !working, let change = history.popLast() else { return }
        clearFilter()
        catalog.rate(change.index,change.rating)
        catalog.classify(change.index,as:change.route)
        catalog.focus = change.index
        catalog.review = change.review
        catalog.group = change.group
        if !catalog.order.contains(change.index) { clearFilter() }
        window?.makeFirstResponder(self)
        refresh()
    }

    @objc func markSoft() { routeCurrent(0) }
    @objc func notSoft() { routeCurrent(-1) }
    func routeCurrent(_ route:Int) {
        autoCompare = true
        let order = catalog.order
        guard !working, let position = order.firstIndex(of:catalog.focus) else { return }
        let index = catalog.focus
        remember(index)
        let newRoute = catalog.routes[index] == route ? nil : route
        catalog.classify(index,as:newRoute)
        if route > 0 || route == -1, catalog.groups.suspects.contains(index), newRoute == nil {
            catalog.classify(index,as:-1)
        }
        pinned = nil
        zoom = false
        let remaining = catalog.order
        if position+1 < order.count, remaining.contains(order[position+1]) {
            catalog.focus = order[position+1]
        } else if !remaining.contains(index), let last = remaining.last {
            catalog.focus = last
        }
        message = newRoute == nil ? tr("Cleared","已取消分类") :
            (route < 0 ? tr("Kept in Good","已放入好片") : albumNames[route])
        if remaining.isEmpty && catalog.review == .suspects {
            catalog.review = .good
            catalog.focus = catalog.order.first ?? index
            message = tr("Blur review complete · Now showing good shots","已复核疑似糊片 · 现在开始分好片")
        }
        window?.makeFirstResponder(self)
        refresh()
    }

    func startScan(_ work: @escaping (Progress, @escaping (String)->Void)->Scan) {
        guard !working else { return }
        let task = Progress(totalUnitCount:-1)
        scanning = task
        working = true
        message = tr("Reading files…","正在读取…")
        refresh()
        DispatchQueue.global(qos:.userInitiated).async {
            let scan = work(task) { text in
                DispatchQueue.main.async {
                    if self.scanning === task { self.message = text; self.needsDisplay = true }
                }
            }
            DispatchQueue.main.async {
                self.working = false
                self.scanning = nil
                if task.isCancelled {
                    self.message = tr("Cancelled · Previous set kept","已取消 · 保留原选片")
                    self.refresh()
                    return
                }
                self.receive((scan.frames,scan.skipped))
                if scan.frames.isEmpty {
                    self.message = tr("No local previews. Unavailable: ","无本地预览，无法读取：") + "\(scan.skipped + scan.warnings)"
                } else if scan.warnings > 0 {
                    self.message += tr(" · Folder errors: "," · 文件夹错误：") + "\(scan.warnings)"
                }
            }
        }
    }

    @objc func cancelScan() { scanning?.cancel() }
}
