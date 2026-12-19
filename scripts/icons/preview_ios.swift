// Renders generated glyph catalogs next to the SF Symbols they replace, at Dynamic Type sizes and
// weights, so a glyph format can be judged without building the app (KEEP-115).
//
// Usage (macOS; compile the catalog first, see design/icons/README.md):
//   swift scripts/icons/preview_ios.swift <out.png> <label>=<Assets.car> [<label>=<Assets.car> ...] -- <sf>=<glyph> ...
// Each column set shows: SF Symbol | every catalog, at body 17 pt regular, body semibold and the largest
// accessibility size (53 pt), each beside a text label to show baseline alignment.
import AppKit
import SwiftUI

struct Catalog { let label: String; let bundle: Bundle }

func makeBundle(car: String) -> Bundle {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bundle")
    let res = dir.appendingPathComponent("Contents/Resources")
    try! FileManager.default.createDirectory(at: res, withIntermediateDirectories: true)
    try! FileManager.default.copyItem(atPath: car, toPath: res.appendingPathComponent("Assets.car").path)
    let plist = ["CFBundleIdentifier": "keep.glyph.preview." + UUID().uuidString, "CFBundlePackageType": "BNDL"]
    (plist as NSDictionary).write(to: dir.appendingPathComponent("Contents/Info.plist"), atomically: true)
    return Bundle(url: dir)!
}

let args = Array(CommandLine.arguments.dropFirst())
guard let sep = args.firstIndex(of: "--"), args.count > sep + 1 else {
    FileHandle.standardError.write("usage: preview_ios.swift <out.png> <label>=<Assets.car>... -- <sf>=<glyph>...\n".data(using: .utf8)!)
    exit(2)
}
let output = args[0]
let catalogs = args[1..<sep].map { pair -> Catalog in
    let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
    return Catalog(label: parts[0], bundle: makeBundle(car: parts[1]))
}
let rows = args[(sep + 1)...].map { pair -> (String, String) in
    let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
    return (parts[0], parts[1])
}
let styles: [(String, CGFloat, Font.Weight)] = [("17 regular", 17, .regular), ("17 semibold", 17, .semibold), ("53 regular (AX5)", 53, .regular)]

struct Cell: View {
    let image: Image
    let size: CGFloat
    let weight: Font.Weight
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            image
            Text("Ag").foregroundStyle(.secondary)
        }
        .font(.system(size: size, weight: weight))
        .frame(width: size * 3.4, height: size * 1.9)
        .background(Color(white: 0.96))
    }
}

struct Sheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Text("").frame(width: 170)
                ForEach(styles, id: \.0) { style in
                    HStack(spacing: 6) {
                        Text("SF").frame(width: style.1 * 3.4)
                        ForEach(catalogs, id: \.label) { Text($0.label).frame(width: style.1 * 3.4) }
                    }
                    .font(.system(size: 12, weight: .semibold))
                }
            }
            ForEach(rows, id: \.1) { row in
                HStack(spacing: 14) {
                    VStack(alignment: .leading) {
                        Text(row.1).font(.system(size: 12, weight: .semibold))
                        Text(row.0).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    .frame(width: 170, alignment: .leading)
                    ForEach(styles, id: \.0) { style in
                        HStack(spacing: 6) {
                            Cell(image: Image(systemName: row.0), size: style.1, weight: style.2)
                            ForEach(catalogs, id: \.label) { c in
                                Cell(image: Image(row.1, bundle: c.bundle), size: style.1, weight: style.2)
                            }
                        }
                    }
                }
            }
            HStack(spacing: 14) {
                Text("").frame(width: 170)
                ForEach(styles, id: \.0) { Text($0.0).font(.system(size: 11)).foregroundStyle(.secondary) }
            }
        }
        .padding(16)
        .background(Color.white)
        .foregroundStyle(Color.black)
    }
}

MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Sheet())
    renderer.scale = 2
    guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
          let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
        FileHandle.standardError.write("render failed\n".data(using: .utf8)!)
        exit(1)
    }
    try! png.write(to: URL(fileURLWithPath: output))
    print("wrote \(output)")
}
