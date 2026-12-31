import AppKit
import Photos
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
    let soft: Bool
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
        var edges = 0, total = 0, outside = 0, squares = 0
        var gradients = 0
        var cells = [Double](repeating: 0, count: 144)
        for y in 0..<n {
            for x in 0..<n {
                let i = y * n + x
                let pixel = Int(bytes[i])
                total += pixel
                squares += pixel * pixel
                if pixel < 6 || pixel > 249 { outside += 1 }
                cells[(y / 16) * 12 + x / 16] += Double(pixel) / 256
                if x > 0 && x < n-1 && y > 0 && y < n-1 {
                    gradients += abs(Int(bytes[i+1]) - Int(bytes[i-1])) + abs(Int(bytes[i+n]) - Int(bytes[i-n]))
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
        let contrast = sqrt(max(0,Double(squares)/Double(n*n) - pow(Double(total)/Double(n*n),2)))
        let ratio = Double(edges) / Double(max(1, gradients))
        soft = contrast > 11 && clipped < 40 && strength < 5.0 && ratio < 0.38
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
    let noPreview: Bool
    let asset: PHAsset?
    let partner: URL?
    let taken: Date?
    let cameraKey: String
    let name: String
    let thumb: CGImage
    let stats: Metrics

    init(_ image: CGImage, name: String, source: URL? = nil, partner: URL? = nil, capture: Capture? = nil, asset: PHAsset? = nil, noPreview:Bool = false) {
        self.noPreview = noPreview
        self.asset = asset
        self.partner = partner
        taken = capture?.time ?? asset?.creationDate
        cameraKey = asset != nil ? "Photos" : [source?.deletingLastPathComponent().path ?? "", capture?.camera ?? "", capture?.serial ?? ""].joined(separator:"\0")
        self.source = source
        if let asset {
            progressID = fingerprint("photos:" + asset.localIdentifier)
        } else { progressID = Self.fileID(source,partner:partner) }
        self.name = name
        if source != nil || asset != nil, let context = CGContext(data:nil,width:48,height:48,bitsPerComponent:8,
               bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) {
            let scale = 48.0 / Double(max(image.width,image.height))
            let size = CGSize(width:max(1,Double(image.width)*scale), height:max(1,Double(image.height)*scale))
            let bounds = CGRect(origin:.zero,size:size).integral
            context.draw(image,in:bounds)
            self.thumb = context.makeImage()?.cropping(to:CGRect(x:0,y:48-bounds.height,width:bounds.width,height:bounds.height)) ?? image
        } else { self.thumb = image }
        self.stats = Metrics(image)
    }

    private static func fileID(_ source:URL?, partner:URL?) -> String? {
        guard let source else { return nil }
        var parts = [String]()
        for url in [source,partner].compactMap({$0}) {
            guard let meta = try? url.resourceValues(forKeys:[.fileSizeKey,.contentModificationDateKey]),
                  let size = meta.fileSize, let time = meta.contentModificationDate else { return nil }
            parts.append("\(url.standardizedFileURL.path)\0\(size)\0\(time.timeIntervalSince1970.bitPattern)")
        }
        return fingerprint(parts.joined(separator:"\0"))
    }

    func matchesOriginals() -> Bool {
        guard let url = source else { return true }
        guard let progressID else { return false }
        // Recheck fresh URL instances so a replaced source can't inherit a previous rating.
        return Self.fileID(URL(fileURLWithPath:url.path),partner:partner.map { URL(fileURLWithPath:$0.path) }) == progressID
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

}

private func fingerprint(_ value: String) -> String {
    SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
}

// A session is keyed by the unordered set. Never persist paths or thumbnails.
struct PickProgress {
    struct State: Codable, Equatable {
        let focus: String
        let picks: Set<String>
        var stars: [String:Int]?
        var routes: [String:Int]?
    }
    let file: URL
    private let ids: [String]
    private var saved: State?

    init?(_ frames: [Frame], directory: URL) {
        let keys = frames.compactMap(\.progressID)
        guard !keys.isEmpty, keys.count == frames.count, Set(keys).count == keys.count else { return nil }
        ids = keys
        file = directory.appendingPathComponent(fingerprint(keys.sorted().joined()) + ".json")
        if let data = try? Data(contentsOf: file), data.count < 16_777_216,
           let state = try? JSONDecoder().decode(State.self, from: data),
           keys.contains(state.focus), state.picks.isSubset(of: Set(keys)) {
            saved = state
        }
    }

    func restore(into catalog: inout Catalog) -> Bool {
        guard let saved, let index = ids.firstIndex(of: saved.focus) else { return false }
        catalog.focus = index
        catalog.selected = Set(ids.indices.filter { saved.picks.contains(ids[$0]) })
        for index in ids.indices {
            if let route = saved.routes?[ids[index]], (-1...3).contains(route) {
                catalog.routes[index] = route
                if route == 0 { catalog.selected.remove(index) }
            }
        }
        for index in catalog.selected {
            if let star = saved.stars?[ids[index]], (1...5).contains(star) {
                catalog.stars[index] = star
            }
        }
        return true
    }

    mutating func save(_ catalog: Catalog) throws {
        let stars = Dictionary(uniqueKeysWithValues:catalog.stars.map { (ids[$0.key],$0.value) })
        let routes = Dictionary(uniqueKeysWithValues:catalog.routes.map { (ids[$0.key],$0.value) })
        let state = State(focus: ids[catalog.focus], picks: Set(catalog.selected.map { ids[$0] }), stars:stars,routes:routes)
        guard state != saved else { return }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(state).write(to: file, options: .atomic)
        saved = state
    }
}

struct Catalog {
    let frames: [Frame]
    let groups: ShootGroups
    var group: Int?
    var stars = [Int:Int]()
    enum Review: Equatable { case all, suspects, good, album(Int) }
    var review = Review.all
    var routes = [Int:Int]()
    var selected = Set<Int>()
    var focus = 0
    var query = ""
    var reference: Int?
    var pickedOnly = false
    let overallTop: Int
    var top: Int { group.map { groups.best[$0] } ?? overallTop }
    var order: [Int] {
        var matches = group.map { groups.batches[$0] } ?? Array(frames.indices)
        switch review {
        case .all: break
        case .suspects: matches = matches.filter { groups.suspects.contains($0) && routes[$0] == nil && !selected.contains($0) }
        case .good: matches = matches.filter { routes[$0] != 0 && (!groups.suspects.contains($0) || routes[$0] != nil || selected.contains($0)) }
        case .album(let id): matches = matches.filter { routes[$0] == id }
        }
        if pickedOnly { matches = matches.filter(selected.contains) }
        if !query.isEmpty {
            matches = matches.filter { frames[$0].name.localizedCaseInsensitiveContains(query) ||
                frames[$0].partner?.lastPathComponent.localizedCaseInsensitiveContains(query) == true }
        }
        guard let ref = reference else { return matches }
        let base = frames[ref].stats
        let distances = frames.map { $0.stats.distance(to: base) }
        return matches.sorted { (distances[$0], $0 != ref ? 1 : 0, $0) < (distances[$1], $1 != ref ? 1 : 0, $1) }
    }
    init(_ frames: [Frame]) {
        self.frames = frames
        groups = ShootGroups(frames)
        overallTop = frames.indices.max { a,b in
            let x = frames[a].stats, y = frames[b].stats
            return (x.score,x.detail,-a) < (y.score,y.detail,-b)
        } ?? 0
        if !frames.isEmpty {
            focus = overallTop
            if frames.count <= 100 { if !groups.suspects.contains(focus) && frames[focus].asset == nil { selected = [focus] } }
            else { group = 0; focus = groups.best[0] }
        }
    }
    func rating(_ index:Int) -> Int {
        selected.contains(index) ? stars[index] ?? 5 : 0
    }
    mutating func rate(_ index:Int, _ value:Int) {
        guard frames.indices.contains(index), (0...5).contains(value) else { return }
        if value == 0 { selected.remove(index) } else { selected.insert(index) }
        if value > 0 && routes[index] == 0 { routes[index] = nil }
        stars[index] = (1...4).contains(value) ? value : nil
        if pickedOnly && !selected.contains(focus) { focus = order.first ?? focus }
    }
    mutating func classify(_ index:Int, as route:Int?) {
        guard frames.indices.contains(index) else { return }
        routes[index] = route
        if route == 0 { rate(index,0) }
    }
    mutating func toggle() {
        guard frames.indices.contains(focus) else { return }
        rate(focus,selected.contains(focus) ? 0 : 5)
    }
    mutating func move(_ step: Int) {
        let items = order
        if let i = items.firstIndex(of: focus) {
            focus = items[(i + step % items.count + items.count) % items.count]
        }
    }

}
