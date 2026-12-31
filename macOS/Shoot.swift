import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Capture {
    let url: URL
    let time: Date?
    let camera: String
    let serial: String
    let raw: Bool
    let jpeg: Bool

    static let rawExtensions: Set<String> = [
        "cr2","cr3","crw","nef","nrw","arw","srf","sr2","raf","orf","rw2","pef",
        "dng","3fr","iiq","rwl","x3f","erf","mos","mrw","kdc","mef","dcr","fff"
    ]

    init?(_ url: URL, formatter: DateFormatter) {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache:false] as CFDictionary),
              let info = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString:Any] else { return nil }
        let exif = info[kCGImagePropertyExifDictionary] as? [String:Any] ?? [:]
        let tiff = info[kCGImagePropertyTIFFDictionary] as? [String:Any] ?? [:]
        let ext = url.pathExtension.lowercased()
        self.url = url
        raw = Self.rawExtensions.contains(ext)
        jpeg = ["jpeg","jpg","jpe"].contains(ext)
        camera = tiff["Model"] as? String ?? ""
        serial = exif["BodySerialNumber"] as? String ?? ""
        let dateText = (exif["DateTimeOriginal"] ?? exif["DateTimeDigitized"]) as? String
        let fraction = exif["SubsecTimeOriginal"] as? String ?? ""
        let sub = fraction.allSatisfy(\.isNumber) ? Double("0." + fraction) ?? 0 : 0
        time = dateText.flatMap { formatter.date(from:$0) }?.addingTimeInterval(sub)
    }

    func matches(_ other: Capture) -> Bool {
        if !camera.isEmpty && !other.camera.isEmpty && camera != other.camera { return false }
        if !serial.isEmpty && !other.serial.isEmpty && serial != other.serial { return false }
        if let a = time, let b = other.time { return abs(a.timeIntervalSince(b)) < 1 }
        return true
    }
}

private struct Stem: Hashable {
    let folder: URL
    let name: String
    init(_ url: URL) {
        folder = url.deletingLastPathComponent()
        name = url.deletingPathExtension().lastPathComponent.lowercased()
    }
}

struct Scan {
    var frames = [Frame]()
    var skipped = 0
    var files = 0
    var warnings = 0
}

extension Frame {
    static func read(_ urls: [URL], progress: Progress? = nil, update: ((String) -> Void)? = nil) -> Scan {
        let manager = FileManager.default
        var files = [URL]()
        var seen = Set<URL>()
        var result = Scan()
        func collect(_ file: URL) {
            let path = file.standardizedFileURL
            let ext = path.pathExtension.lowercased()
            guard !ext.isEmpty, Capture.rawExtensions.contains(ext) ||
                    UTType(filenameExtension:ext)?.conforms(to:.image) == true else { return }
            if seen.insert(path).inserted { files.append(path) }
        }
        for url in urls {
            if progress?.isCancelled == true { return Scan() }
            guard (try? url.resourceValues(forKeys:[.isDirectoryKey]))?.isDirectory == true else {
                collect(url)
                continue
            }
            let walker = manager.enumerator(at:url,includingPropertiesForKeys:[.isRegularFileKey,.isSymbolicLinkKey],
                                            options:[.skipsHiddenFiles,.skipsPackageDescendants]) { _,_ in
                result.warnings += 1
                return true
            }
            guard let walker else { result.warnings += 1; continue }
            var children = [URL]()
            for case let file as URL in walker {
                if progress?.isCancelled == true { return Scan() }
                let props = try? file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey])
                if props?.isRegularFile == true && props?.isSymbolicLink != true { children.append(file) }
            }
            children.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }.forEach(collect)
        }
        result.files = files.count
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT:0)
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        var matches = [Stem:[URL]]()
        for file in files { matches[Stem(file), default:[]].append(file) }
        var consumed = Set<URL>()
        for (i,url) in files.enumerated() {
            if progress?.isCancelled == true { return Scan() }
            if i % 25 == 0 {
                update?(tr("Indexing ","正在分析 ") + "\(i+1) / \(files.count)")
            }
            if consumed.contains(url) { continue }
            autoreleasepool {
                let candidates = matches[Stem(url)] ?? []
                let captures = (candidates.count == 2 ? candidates : [url]).compactMap { Capture($0, formatter:formatter) }
                let pair = captures.count == 2 && captures[0].matches(captures[1])
                let raw = captures.first(where:\.raw)
                let jpg = captures.first(where:\.jpeg)
                if pair, let raw, let jpg, let image = decode(jpg.url,edge:192) {
                    result.frames.append(Frame(image,name:jpg.url.lastPathComponent,source:jpg.url,partner:raw.url,
                                               capture:jpg.time == nil ? raw : jpg))
                    consumed.insert(raw.url)
                    consumed.insert(jpg.url)
                } else if let capture = captures.first(where:{ $0.url == url }), let image = decode(url,edge:192) {
                    result.frames.append(Frame(image,name:url.lastPathComponent,source:url,capture:capture))
                } else if let capture = captures.first(where:{ $0.url == url && $0.raw }),
                          let blank = CGContext(data:nil,width:8,height:8,bitsPerComponent:8,bytesPerRow:0,
                                                space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)?.makeImage() {
                    result.frames.append(Frame(blank,name:url.lastPathComponent,source:url,capture:capture,noPreview:true))
                } else {
                    result.skipped += 1
                }
            }
        }
        return result
    }
}

struct ShootGroups {
    let batches: [[Int]]
    let membership: [Int]
    let best: [Int]
    let pairs: Int
    let suspects: Set<Int>

    init(_ frames: [Frame]) {
        pairs = frames.filter { $0.partner != nil }.count
        let sorted = frames.indices.sorted { a,b in
            let x = frames[a], y = frames[b]
            if x.cameraKey != y.cameraKey { return x.cameraKey < y.cameraKey }
            if x.taken != y.taken { return (x.taken ?? .distantFuture) < (y.taken ?? .distantFuture) }
            return a < b
        }
        var groups = [[Int]]()
        var membership = [Int](repeating:0,count:frames.count)
        for index in sorted {
            if let previous = groups.last?.last, frames[index].follows(frames[previous]) {
                groups[groups.count-1].append(index)
            } else {
                groups.append([index])
            }
            membership[index] = groups.count-1
        }
        batches = groups
        self.membership = membership
        let winners = groups.map { batch in
            batch.max { a,b in
                let x = frames[a].stats, y = frames[b].stats
                return (x.score,x.detail,-a) < (y.score,y.detail,-b)
            }!
        }
        best = winners
        suspects = Set(frames.indices.filter { index in
            let metrics = frames[index].stats
            let reference = frames[winners[membership[index]]].stats
            guard !frames[index].noPreview else { return false }
            return metrics.soft || (metrics.clipped < 40 && reference.detail >= 35 &&
                metrics.detail * 100 < reference.detail * 86 && metrics.distance(to:reference) < 26)
        })
    }
}

extension Frame {
    func follows(_ previous: Frame) -> Bool {
        guard cameraKey == previous.cameraKey else { return false }
        if let a = taken, let b = previous.taken {
            return (0...2).contains(a.timeIntervalSince(b))
        }
        // Without EXIF require both adjacent numbering and a similar luminance grid.
        guard taken == nil && previous.taken == nil else { return false }
        let a = (name as NSString).deletingPathExtension
        let b = (previous.name as NSString).deletingPathExtension
        let digits = a.reversed().prefix(while:\.isNumber).count
        guard digits > 0, digits < 16, b.count >= digits, a.dropLast(digits) == b.dropLast(digits),
              let x = Int(a.suffix(digits)), let y = Int(b.suffix(digits)) else { return false }
        return x == y+1 && stats.distance(to:previous.stats) < 22
    }
}
