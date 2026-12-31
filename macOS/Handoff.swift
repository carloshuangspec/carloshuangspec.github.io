import AppKit

enum HandoffError: LocalizedError {
    case invalidXMP(String)
    case changed(String)
    case noPlugin
    case name
    var errorDescription: String? {
        switch self {
        case .invalidXMP(let file): return tr("Check XMP: ","请检查 XMP：") + file
        case .changed(let file): return tr("File changed. Reimport: ","文件已变更，请重新导入：") + file
        case .noPlugin: return tr("Lightroom plug-in missing","缺少 Lightroom 插件")
        case .name: return tr("Unsupported file name","文件名含不支持的字符")
        }
    }
}

enum Sidecar {
    static let rdf = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
    static let xmp = "http://ns.adobe.com/xap/1.0/"

    static func rated(_ original: URL?, stars:Int) throws -> Data {
        let template = """
        <x:xmpmeta xmlns:x="adobe:ns:meta/">
          <rdf:RDF xmlns:rdf="\(rdf)">
            <rdf:Description rdf:about="" xmlns:xmp="\(xmp)" xmp:Rating="\(stars)"/>
          </rdf:RDF>
        </x:xmpmeta>
        """
        guard let original else { return Data(template.utf8) }
        let invalid = HandoffError.invalidXMP(original.lastPathComponent)
        let meta = try original.resourceValues(forKeys:[.isSymbolicLinkKey,.isRegularFileKey,.fileSizeKey])
        guard meta.isRegularFile == true, meta.isSymbolicLink == false, (meta.fileSize ?? Int.max) < 32_000_000,
              let data = try? Data(contentsOf:original), let text = String(data:data,encoding:.utf8),
              !text.contains("<!DOCTYPE"), !text.contains("<!ENTITY"),
              let doc = try? XMLDocument(data:data,options:[.nodeLoadExternalEntitiesNever,.nodePreserveAll]) else {
            throw invalid
        }
        func descriptionsIn(_ document:XMLDocument) throws -> [XMLElement] {
            try document.nodes(forXPath:"//*[local-name()='RDF']/*[local-name()='Description']").compactMap { node in
                guard node.uri == rdf, node.parent?.uri == rdf else { return nil }
                return node as? XMLElement
            }
        }
        let descriptions = try descriptionsIn(doc)
        guard let first = descriptions.first else { throw invalid }
        var changed = false
        for description in descriptions {
            let nodes = (description.attributes ?? []) + (description.children ?? [])
            for node in nodes where node.localName == "Rating" && node.uri == xmp {
                guard node.childCount <= 1 else { throw invalid }
                node.stringValue = String(stars)
                changed = true
            }
        }
        if !changed {
            let rating = XMLElement(name:"xmp:Rating")
            rating.addNamespace(XMLNode.namespace(withName:"xmp",stringValue:xmp) as! XMLNode)
            rating.stringValue = String(stars)
            first.addChild(rating)
        }
        let output = doc.xmlData(options:[.nodePreserveAll])
        guard let check = try? XMLDocument(data:output,options:.nodeLoadExternalEntitiesNever),
              try descriptionsIn(check).contains(where:{ element in
                  ((element.attributes ?? []) + (element.children ?? [])).contains {
                      $0.localName == "Rating" && $0.uri == xmp && $0.stringValue == String(stars)
                  }
              }) else { throw invalid }
        return output
    }
}

extension Catalog {
    func export(to folder: URL, originals: Bool, lightroom: Bool = false) throws -> URL {
        guard !selected.isEmpty else { throw CocoaError(.fileWriteUnknown) }
        let fm = FileManager.default
        let suffix = UUID().uuidString.prefix(8)
        let stage = folder.appendingPathComponent(".framepick-\(suffix)")
        let target = folder.appendingPathComponent("Framepick-\(suffix)")
        try fm.createDirectory(at:stage,withIntermediateDirectories:false)
        var used = Set<String>()
        var report = [[String:Any]]()
        var ratings = ["Framepick-v1"]
        var sidecars = [URL:[String:[URL]]]()
        do {
            for index in selected.sorted() {
                try autoreleasepool {
                    let frame = frames[index]
                    guard frame.matchesOriginals() else { throw HandoffError.changed(frame.name) }
                    let rating = rating(index)
                    let source = frame.partner ?? frame.source
                    let stem = ((source?.lastPathComponent ?? frame.name) as NSString).deletingPathExtension
                    var base = stem
                    var number = 1
                    while !used.insert(base.precomposedStringWithCanonicalMapping.lowercased()).inserted {
                        number += 1
                        base = "\(stem)-\(number)"
                    }
                    guard !base.isEmpty, !base.contains("/"), !base.contains("\\"),
                          base.rangeOfCharacter(from:.controlCharacters) == nil else { throw HandoffError.name }
                    var existing: URL?
                    if let directory = source?.deletingLastPathComponent() {
                        if sidecars[directory] == nil {
                            let entries = try fm.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil)
                            sidecars[directory] = Dictionary(grouping:entries.filter { $0.pathExtension.lowercased() == "xmp" },
                                                              by:{ $0.deletingPathExtension().lastPathComponent.lowercased() })
                        }
                        let found = sidecars[directory]?[stem.lowercased()] ?? []
                        guard found.count < 2 else { throw HandoffError.invalidXMP(stem) }
                        existing = found.first
                    }
                    let xml = try Sidecar.rated(existing,stars:rating)
                    try xml.write(to:stage.appendingPathComponent(base + ".xmp"),options:.atomic)
                    var copies = [String]()
                    if originals || lightroom {
                        let sources = [frame.partner,frame.source].compactMap { $0 }
                        for file in sources {
                            let name = base + "." + file.pathExtension
                            let dest = stage.appendingPathComponent(name)
                            try fm.copyItem(at:file.resolvingSymlinksInPath(),to:dest)
                            copies.append(name)
                        }
                        if let asset = frame.asset {
                            copies = try PhotosBridge.export(asset,to:stage,base:base)
                        } else if sources.isEmpty {
                            let name = base + ".png"
                            guard let png = NSBitmapImageRep(cgImage:frame.thumb).representation(using:.png,properties:[:])
                            else { throw CocoaError(.fileWriteUnknown) }
                            try png.write(to:stage.appendingPathComponent(name))
                            copies.append(name)
                        }
                    }
                    if lightroom { ratings += copies.map { "\(rating)\t\($0)" } }
                    var entry: [String:Any] = ["source":frame.name,"sidecar":base+".xmp","rating":rating,
                                               "score":frame.stats.score,"copies":copies]
                    entry["raw"] = frame.partner?.lastPathComponent
                    entry["category"] = routes[index]
                    report.append(entry)
                }
            }
            if lightroom {
                guard let plugin = Bundle.main.url(forResource:"Framepick",withExtension:"lrplugin") else {
                    throw HandoffError.noPlugin
                }
                try fm.copyItem(at:plugin,to:stage.appendingPathComponent("Framepick.lrplugin"))
                try ratings.joined(separator:"\n").write(to:stage.appendingPathComponent("Framepick.tsv"),atomically:true,encoding:.utf8)
            }
            let data = try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys])
            try data.write(to:stage.appendingPathComponent("picks.json"),options:.atomic)
            try fm.moveItem(at:stage,to:target)
            return target
        } catch {
            try? fm.removeItem(at:stage)
            throw error
        }
    }
}
