import AppKit
import Photos
import UniformTypeIdentifiers

enum PhotosBridge {
    static var allowed: Bool {
        let status = PHPhotoLibrary.authorizationStatus(for:.readWrite)
        return status == .authorized || status == .limited
    }

    static func preview(_ asset:PHAsset, edge:Int) -> CGImage? {
        let opts = PHImageRequestOptions()
        opts.isNetworkAccessAllowed = false
        opts.isSynchronous = true
        opts.resizeMode = .fast
        opts.deliveryMode = .highQualityFormat
        var result: CGImage?
        PHImageManager.default().requestImage(for:asset,targetSize:NSSize(width:edge,height:edge),
                                             contentMode:.aspectFit,options:opts) { image,_ in
            result = image?.cgImage(forProposedRect:nil,context:nil,hints:nil)
        }
        return result
    }

    static func originals(_ asset:PHAsset) -> [PHAssetResource] {
        let resources = PHAssetResource.assetResources(for:asset)
        return resources.filter { $0.type == .photo || $0.type == .alternatePhoto }
    }

    static func export(_ asset:PHAsset, to folder:URL, base:String) throws -> [String] {
        let originals = originals(asset)
        guard !originals.isEmpty else { throw CocoaError(.fileReadNoSuchFile) }
        var copies = [String]()
        for resource in originals {
            let ext = (resource.originalFilename as NSString).pathExtension
            guard !ext.isEmpty, ext.allSatisfy({ $0.isLetter || $0.isNumber }) else { throw HandoffError.name }
            let name = base + "." + ext
            let dest = folder.appendingPathComponent(name)
            guard !FileManager.default.fileExists(atPath:dest.path) else { throw HandoffError.name }
            let done = DispatchSemaphore(value:0)
            let options = PHAssetResourceRequestOptions()
            options.isNetworkAccessAllowed = false
            var failure: Error?
            PHAssetResourceManager.default().writeData(for:resource,toFile:dest,options:options) { error in
                failure = error
                done.signal()
            }
            done.wait()
            if let failure { throw failure }
            copies.append(name)
        }
        return copies
    }

    static func scan(limit:Int, album:PHAssetCollection?, progress:Progress, update:(String)->Void) -> Scan {
        let opts = PHFetchOptions()
        opts.sortDescriptors = [NSSortDescriptor(key:"creationDate",ascending:false)]
        opts.predicate = NSPredicate(format:"mediaType == %d",PHAssetMediaType.image.rawValue)
        opts.includeAllBurstAssets = true
        opts.includeHiddenAssets = false
        opts.fetchLimit = limit
        let assets = album.map { PHAsset.fetchAssets(in:$0,options:opts) } ?? PHAsset.fetchAssets(with:opts)
        var scan = Scan()
        scan.files = assets.count
        for i in 0..<assets.count {
            if progress.isCancelled { return Scan() }
            if i % 20 == 0 { update(tr("Photos ","照片 ") + "\(i+1) / \(assets.count)") }
            autoreleasepool {
                let asset = assets.object(at:i)
                guard let image = preview(asset,edge:192) else { scan.skipped += 1; return }
                let name = originals(asset).first?.originalFilename ?? "Photo-\(i+1).jpg"
                scan.frames.append(Frame(image,name:name,asset:asset))
            }
        }
        return scan
    }

    static func albums() -> [PHAssetCollection] {
        let all = PHAssetCollection.fetchAssetCollections(with:.album,subtype:.albumRegular,options:nil)
        return (0..<all.count).map { all.object(at:$0) }
    }

    static let linksKey = "ImportedAssetIdentifiers-v1"

    struct Addition {
        let title: String
        let album: PHAssetCollection?
        let assets: [PHAsset]
        let imports: [Frame]
    }
    static func plan(names:[String], catalog:Catalog) throws -> [Addition] {
        let albums = albums()
        let links = UserDefaults.standard.dictionary(forKey:linksKey) as? [String:String] ?? [:]
        let identifiers = catalog.routes.keys.compactMap { catalog.frames[$0].progressID.flatMap { links[$0] } }
        var known = [String:PHAsset]()
        if !identifiers.isEmpty {
            let photos = PHAsset.fetchAssets(withLocalIdentifiers:identifiers,options:nil)
            for i in 0..<photos.count {
                let asset = photos.object(at:i)
                known[asset.localIdentifier] = asset
            }
        }
        var result = [Addition]()
        for (route,name) in names.enumerated() {
            var members = [PHAsset]()
            var imports = [Frame]()
            for (index,bucket) in catalog.routes where bucket == route {
                let frame = catalog.frames[index]
                if let asset = frame.asset { members.append(asset); continue }
                guard let source = frame.source, let key = frame.progressID else { throw HandoffError.name }
                if let identifier = links[key] {
                    guard let asset = known[identifier] else { throw AlbumError.unavailable(frame.name) }
                    members.append(asset)
                } else {
                    guard frame.matchesOriginals() else { throw HandoffError.changed(source.lastPathComponent) }
                    imports.append(frame)
                }
            }
            if members.isEmpty && imports.isEmpty { continue }
            let matches = albums.filter { $0.localizedTitle?.localizedCaseInsensitiveCompare(name) == .orderedSame }
            guard matches.count <= 1 else { throw AlbumError.duplicate(name) }
            var existing = Set<String>()
            if let album = matches.first {
                guard album.canPerform(.addContent) else { throw AlbumError.locked(name) }
                let opts = PHFetchOptions()
                opts.includeAllBurstAssets = true
                let contents = PHAsset.fetchAssets(in:album,options:opts)
                for j in 0..<contents.count { existing.insert(contents.object(at:j).localIdentifier) }
            }
            let new = members.filter { existing.insert($0.localIdentifier).inserted }
            if !new.isEmpty || !imports.isEmpty {
                result.append(Addition(title:name,album:matches.first,assets:new,imports:imports))
            }
        }
        return result
    }

    enum AlbumError: LocalizedError {
        case duplicate(String), locked(String), unavailable(String)
        var errorDescription:String? {
            switch self {
            case .unavailable(let name): return tr("Previously imported photo unavailable: ","曾经导入的照片目前不可访问：") + name
            case .duplicate(let name): return tr("Ambiguous album. Rename: ","有同名相簿，请换名：") + name
            case .locked(let name): return tr("Cannot add to: ","不能写入：") + name
            }
        }
    }
}

extension Workspace {
    @objc func choosePhotos() {
        guard !working else { return }
        if PHPhotoLibrary.authorizationStatus(for:.readWrite) == .notDetermined {
            PHPhotoLibrary.requestAuthorization(for:.readWrite) { [weak self] _ in
                DispatchQueue.main.async { self?.choosePhotos() }
            }
            return
        }
        guard PhotosBridge.allowed else {
            message = tr("Allow Photos in System Settings → Privacy & Security.","请在系统设置 → 隐私与安全性 → 照片中允许访问。")
            needsDisplay = true
            return
        }
        guard let window else { return }
        let sheet = NSAlert()
        sheet.messageText = tr("Review Apple Photos","筛选苹果照片")
        sheet.informativeText = tr("Local previews only. Unavailable items are counted. Hidden photos are excluded.",
                                   "仅在本机读取预览。无法读取的项目会计数，隐藏照片不参与。")
        let choices = NSPopUpButton(frame:NSRect(x:0,y:0,width:320,height:28))
        let albums = PhotosBridge.albums()
        let limits = [500,5000,0]
        for title in [tr("Latest 500","最近 500 张"),tr("Latest 5,000","最近 5,000 张"),tr("All accessible photos","全部可访问照片")] +
            albums.map({ $0.localizedTitle ?? tr("Album","相簿") }) {
            choices.menu?.addItem(withTitle:title,action:nil,keyEquivalent:"")
        }
        choices.selectItem(at:0)
        sheet.accessoryView = choices
        sheet.addButton(withTitle:tr("Review","开始筛选"))
        sheet.addButton(withTitle:tr("Cancel","取消"))
        sheet.beginSheetModal(for:window) { response in
            guard response == .alertFirstButtonReturn else { return }
            let i = choices.indexOfSelectedItem
            guard i >= 0 else { return }
            let limit = i < limits.count ? limits[i] : 0
            let album = i < limits.count ? nil : albums[i-limits.count]
            self.startScan { task,update in
                PhotosBridge.scan(limit:limit,album:album,progress:task,update:update)
            }
        }
    }

    @objc func syncAlbums() {
        guard let window, !working else { return }
        if PHPhotoLibrary.authorizationStatus(for:.readWrite) == .notDetermined {
            PHPhotoLibrary.requestAuthorization(for:.readWrite) { [weak self] _ in
                DispatchQueue.main.async { self?.syncAlbums() }
            }
            return
        }
        guard PhotosBridge.allowed else {
            message = tr("Allow Photos access in System Settings.","请在系统设置中允许照片访问。")
            needsDisplay = true
            return
        }
        working = true
        message = tr("Checking albums…","正在核对相簿…")
        refresh()
        let snapshot = catalog, titles = albumNames
        DispatchQueue.global(qos:.userInitiated).async {
            let result = Result { try PhotosBridge.plan(names:titles,catalog:snapshot) }
            DispatchQueue.main.async {
                self.working = false
                self.refresh()
                switch result {
                case .failure(let error): self.message = error.localizedDescription
                case .success(let plan):
                    guard !plan.isEmpty else {
                        self.message = tr("No new album members.","所选照片均已在目标相簿。")
                        return
                    }
                    self.message = tr("Review additions","核对新增项目")
                    let confirm = NSAlert()
                    confirm.messageText = tr("Add to Apple Photos? (Beta)","加入苹果照片相簿？（实验）")
                    let lines = plan.map { ($0.album == nil ? tr("New · ","新建 · ") : "") + "\($0.title)    +\($0.assets.count + $0.imports.count)" }
                    confirm.informativeText = lines.joined(separator:"\n") + tr("\n\nOnly adds photos. Existing memberships stay in place.",
                                                                                "\n\n仅追加，不移除已有相簿成员，不删除原图。")
                    let count = plan.reduce(0) { $0 + $1.imports.count }
                    if count > 0 {
                        confirm.informativeText += tr("\n\nImport \(count) disk shots with metadata into Photos. iCloud Photos may upload them. Files previously imported outside Framepick can duplicate.",
                                                      "\n\n将从磁盘复制 \(count) 张照片（含元数据）进图库。若启用 iCloud 照片，会同步到云端。其他软件已导入的照片可能重复。")
                    }
                    confirm.addButton(withTitle:count > 0 ? tr("Import and add","导入并加入") : tr("Add","确认加入"))
                    confirm.addButton(withTitle:tr("Cancel","取消"))
                    confirm.beginSheetModal(for:window) { response in
                        if response == .alertFirstButtonReturn { self.applyAlbums(plan) }
                    }
                }
            }
        }
    }

    private func applyAlbums(_ plan:[PhotosBridge.Addition]) {
        working = true
        message = tr("Adding to albums…","正在加入相簿…")
        refresh()
        let names = albumNames, snapshot = catalog
        DispatchQueue.global(qos:.userInitiated).async {
            do {
                var links = UserDefaults.standard.dictionary(forKey:PhotosBridge.linksKey) as? [String:String] ?? [:]
                try PHPhotoLibrary.shared().performChangesAndWait {
                    for item in plan {
                        let request: PHAssetCollectionChangeRequest?
                        if let album = item.album { request = PHAssetCollectionChangeRequest(for:album) }
                        else { request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle:item.title) }
                        guard let request else { continue }
                        var assets: [PHObject] = item.assets
                        for frame in item.imports {
                            guard let file = frame.source, let key = frame.progressID else { continue }
                            let addition = PHAssetCreationRequest.forAsset()
                            addition.addResource(with:.photo,fileURL:file,options:nil)
                            if let raw = frame.partner {
                                addition.addResource(with:.alternatePhoto,fileURL:raw,options:nil)
                            }
                            if let placeholder = addition.placeholderForCreatedAsset {
                                assets.append(placeholder)
                                links[key] = placeholder.localIdentifier
                            }
                        }
                        request.addAssets(assets as NSArray)
                    }
                }
                UserDefaults.standard.set(links,forKey:PhotosBridge.linksKey)
                let pending = try PhotosBridge.plan(names:names,catalog:snapshot)
                DispatchQueue.main.async {
                    self.working = false
                    self.message = pending.isEmpty ? tr("Album membership verified","已核对相簿成员") :
                        tr("Some items not confirmed. Check Photos.","部分项目未确认，请核对照片图库。")
                    self.refresh()
                }
            } catch {
                DispatchQueue.main.async {
                    self.working = false
                    self.message = error.localizedDescription
                    self.refresh()
                }
            }
        }
    }
}
