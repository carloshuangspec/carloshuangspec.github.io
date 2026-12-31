import AppKit
import CryptoKit
import ImageIO
import UniformTypeIdentifiers

let english = !(Locale.preferredLanguages.first ?? "en").hasPrefix("zh")
func tr(_ en: String, _ zh: String) -> String { english ? en : zh }

struct Metrics {
    let detail: Int
    let mean: Int
    let clipped: Int
    let score: Int
    let signature: [Double]

    init(_ photo: CGImage) {
        let n = 192
        var bytes = [UInt8](repeating: 0, count: n * n)
        bytes.withUnsafeMutableBytes { ptr in
            let ctx = CGContext(data: ptr.baseAddress, width: n, height: n, bitsPerComponent: 8,
                                bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
            ctx.interpolationQuality = .high
            ctx.draw(photo, in: CGRect(x: 0, y: 0, width: n, height: n))
        }
        var edges = 0, total = 0, outside = 0
        var cells = [Double](repeating: 0, count: 144)
        for y in 0..<n {
            for x in 0..<n {
                let i = y * n + x
                let pixel = Int(bytes[i])
                total += pixel
                if pixel < 6 || pixel > 249 { outside += 1 }
                cells[(y / 16) * 12 + x / 16] += Double(pixel) / 256
                if x > 0 && x < n-1 && y > 0 && y < n-1 {
                    let horizontal = Int(bytes[i-1]) + Int(bytes[i+1])
                    let vertical = Int(bytes[i-n]) + Int(bytes[i+n])
                    edges += min(100, abs(4 * pixel - horizontal - vertical))
                }
            }
        }
        signature = cells
        mean = Int((Double(total) / Double(n*n)).rounded())
        clipped = Int((Double(outside) * 100 / Double(n*n)).rounded())
        let strength = Double(edges) / Double((n-2)*(n-2))
        detail = Int((100 * (1 - exp(-strength / 12))).rounded())
        let exposure = max(0, 100 - Double(abs(mean - 128)) * 0.65 - Double(clipped) * 1.4)
        score = Int((0.7 * Double(detail) + 0.3 * exposure).rounded())
    }

    func distance(to other: Metrics) -> Double {
        zip(signature, other.signature).reduce(0.0) { $0 + abs($1.0 - $1.1) } / 144
    }
}

struct Frame {
    let source: URL?
    let progressID: String?
    let name: String
    let thumb: CGImage
    let stats: Metrics

    init(_ image: CGImage, name: String, source: URL? = nil) {
        self.source = source
        if let url = source,
           let attributes = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
           let bytes = attributes.fileSize, let modified = attributes.contentModificationDate {
            let key = "\(url.standardizedFileURL.path)\0\(bytes)\0\(modified.timeIntervalSince1970.bitPattern)"
            progressID = fingerprint(key)
        } else {
            progressID = nil
        }
        self.name = name
        self.thumb = image
        self.stats = Metrics(image)
    }

    static func decode(_ url: URL, edge: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                                        kCGImageSourceCreateThumbnailWithTransform:true,
                                        kCGImageSourceThumbnailMaxPixelSize:edge,
                                        kCGImageSourceShouldCacheImmediately:true]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
    }

    static func examples() -> [Frame] {
        guard let url = Bundle.main.url(forResource: "burst", withExtension: "webp"),
              let image = decode(url, edge: 2500) else { return [] }
        let w = image.width / 3
        return (0..<3).compactMap { i in
            guard let crop = image.cropping(to: CGRect(x: i*w, y: 0, width: w, height: image.height)) else { return nil }
            return Frame(crop, name: "COAST_00\(i+1).png")
        }
    }

    static func read(_ urls: [URL]) -> (frames: [Frame], skipped: Int) {
        let manager = FileManager.default
        var files = [URL]()
        for url in urls {
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                let entries = (try? manager.contentsOfDirectory(at: url, includingPropertiesForKeys: nil,
                                                                options: .skipsHiddenFiles)) ?? []
                files += entries.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            } else { files.append(url) }
        }
        var seen = Set<URL>()
        let supported = files.filter { url in
            guard let type = UTType(filenameExtension: url.pathExtension), type.conforms(to: .image) else { return false }
            return seen.insert(url.standardizedFileURL).inserted
        }
        var frames = [Frame]()
        for url in supported.prefix(100) {
            autoreleasepool {
                if let image = decode(url, edge: 896) {
                    frames.append(Frame(image, name: url.lastPathComponent, source: url))
                }
            }
        }
        return (frames, supported.count - frames.count)
    }
}

private func fingerprint(_ value: String) -> String {
    SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
}

// A session is keyed by the unordered set. Never persist paths or thumbnails.
struct PickProgress {
    struct State: Codable, Equatable {
        let focus: String
        let picks: Set<String>
    }
    let file: URL
    private let ids: [String]
    private var saved: State?

    init?(_ frames: [Frame], directory: URL) {
        let keys = frames.compactMap(\.progressID)
        guard !keys.isEmpty, keys.count == frames.count, Set(keys).count == keys.count else { return nil }
        ids = keys
        file = directory.appendingPathComponent(fingerprint(keys.sorted().joined()) + ".json")
        if let data = try? Data(contentsOf: file), data.count < 16384,
           let state = try? JSONDecoder().decode(State.self, from: data),
           keys.contains(state.focus), state.picks.isSubset(of: Set(keys)) {
            saved = state
        }
    }

    func restore(into catalog: inout Catalog) -> Bool {
        guard let saved, let index = ids.firstIndex(of: saved.focus) else { return false }
        catalog.focus = index
        catalog.selected = Set(ids.indices.filter { saved.picks.contains(ids[$0]) })
        return true
    }

    mutating func save(_ catalog: Catalog) throws {
        let state = State(focus: ids[catalog.focus], picks: Set(catalog.selected.map { ids[$0] }))
        guard state != saved else { return }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(state).write(to: file, options: .atomic)
        saved = state
    }
}

struct Catalog {
    var frames: [Frame]
    var selected = Set<Int>()
    var focus = 0
    var query = ""
    var reference: Int?
    var pickedOnly = false
    var top: Int {
        frames.indices.max {
            let a = frames[$0].stats, b = frames[$1].stats
            return (a.score, a.detail, -$0) < (b.score, b.detail, -$1)
        } ?? 0
    }
    var order: [Int] {
        let matches = frames.indices.filter { i in
            (!pickedOnly || selected.contains(i)) && (query.isEmpty || frames[i].name.localizedCaseInsensitiveContains(query))
        }
        guard let ref = reference else { return matches }
        let base = frames[ref].stats
        let distances = frames.map { $0.stats.distance(to: base) }
        return matches.sorted { (distances[$0], $0 != ref ? 1 : 0, $0) < (distances[$1], $1 != ref ? 1 : 0, $1) }
    }
    init(_ frames: [Frame]) {
        self.frames = frames
        if !frames.isEmpty { focus = top; selected = [focus] }
    }
    mutating func toggle() {
        guard frames.indices.contains(focus) else { return }
        if !selected.insert(focus).inserted { selected.remove(focus) }
        if pickedOnly && !selected.contains(focus) { focus = order.first ?? focus }
    }
    mutating func move(_ step: Int) {
        let items = order
        if let i = items.firstIndex(of: focus) {
            focus = items[(i + step + items.count) % items.count]
        }
    }

    func export(to folder: URL, originals: Bool) throws -> URL {
        guard !selected.isEmpty else { throw CocoaError(.fileWriteUnknown) }
        let fm = FileManager.default
        let suffix = UUID().uuidString.prefix(8)
        let stage = folder.appendingPathComponent(".framepick-\(suffix)")
        let target = folder.appendingPathComponent("Framepick-\(suffix)")
        try fm.createDirectory(at: stage, withIntermediateDirectories: false)
        do {
            var used = Set<String>()
            var report = [[String:Any]]()
            for index in selected.sorted() {
                let frame = frames[index]
                let path = frame.name as NSString
                var base = path.deletingPathExtension
                var number = 1
                while !used.insert(base.precomposedStringWithCanonicalMapping.lowercased()).inserted {
                    number += 1
                    base = "\(path.deletingPathExtension)-\(number)"
                }
                let xml = """
                <x:xmpmeta xmlns:x="adobe:ns:meta/">
                 <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
                  <rdf:Description rdf:about="" xmlns:xmp="http://ns.adobe.com/xap/1.0/" xmp:Rating="5"/>
                 </rdf:RDF>
                </x:xmpmeta>
                """
                try xml.write(to: stage.appendingPathComponent(base + ".xmp"), atomically: true, encoding: .utf8)
                let output = base + "." + path.pathExtension
                if originals {
                    let dest = stage.appendingPathComponent(output)
                    if let url = frame.source {
                        try fm.copyItem(at: url.resolvingSymlinksInPath(), to: dest)
                    } else {
                        guard let data = NSBitmapImageRep(cgImage: frame.thumb).representation(using: .png, properties: [:])
                        else { throw CocoaError(.fileWriteUnknown) }
                        try data.write(to: dest)
                    }
                }
                report.append(["source":frame.name, "sidecar":base + ".xmp", "rating":5, "score":frame.stats.score])
            }
            let json = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            try json.write(to: stage.appendingPathComponent("picks.json"))
            try fm.moveItem(at: stage, to: target)
            return target
        } catch {
            try? fm.removeItem(at: stage)
            throw error
        }
    }
}
