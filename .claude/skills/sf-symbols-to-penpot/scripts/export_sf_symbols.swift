import AppKit
import SwiftUI

// Usage: swift export_sf_symbols.swift <names.txt> <outDir> <weights> [palette]
//   weights: comma-separated, any of ultralight,thin,light,regular,medium,semibold,bold,heavy,black
// Writes vector PDFs to <outDir>/<weight>/<name>.pdf at 64 pt, medium scale.
// Names that are not SF Symbols on this macOS are listed in <outDir>/skipped.txt.
//
// SwiftUI's ImageRenderer emits symbols as vector paths. NSImage.draw into a PDF context
// rasterizes them, so don't use it. "palette" mode draws layers as separate fills (primary black,
// secondary red, tertiary blue) so knockout symbols come out as paths instead of raster masks.

let args = CommandLine.arguments
guard args.count >= 4 else {
    print("usage: swift export_sf_symbols.swift <names.txt> <outDir> <weights> [palette]")
    exit(1)
}
let names = try String(contentsOfFile: args[1], encoding: .utf8)
    .split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
let outDir = URL(fileURLWithPath: args[2])
let isPalette = args.count > 4 && args[4] == "palette"

let knownWeights: [String: Font.Weight] = [
    "ultralight": .ultraLight, "thin": .thin, "light": .light, "regular": .regular, "medium": .medium,
    "semibold": .semibold, "bold": .bold, "heavy": .heavy, "black": .black
]
let weights: [(String, Font.Weight)] = args[3].split(separator: ",").map { raw in
    let key = raw.lowercased()
    guard let weight = knownWeights[key] else {
        print("unknown weight: \(key)")
        exit(1)
    }
    return (key, weight)
}

@MainActor
func exportPDF(symbol: String, weight: Font.Weight, to url: URL) {
    let base = Image(systemName: symbol)
        .font(.system(size: 64, weight: weight))
        .imageScale(.medium)
    let view = isPalette
        ? AnyView(base.symbolRenderingMode(.palette).foregroundStyle(.black, .red, .blue))
        : AnyView(base.foregroundStyle(.black))
    ImageRenderer(content: view).render { size, draw in
        var box = CGRect(origin: .zero, size: size)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
        ctx.beginPDFPage(nil)
        draw(ctx)
        ctx.endPDFPage()
        ctx.closePDF()
    }
}

MainActor.assumeIsolated {
    var exported = 0
    var skipped: [String] = []
    for name in names {
        guard NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil else {
            skipped.append(name)
            continue
        }
        for (weightName, weight) in weights {
            let dir = outDir.appendingPathComponent(weightName)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            exportPDF(symbol: name, weight: weight, to: dir.appendingPathComponent("\(name).pdf"))
            exported += 1
        }
    }
    try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    try? skipped.joined(separator: "\n").write(
        to: outDir.appendingPathComponent("skipped.txt"), atomically: true, encoding: .utf8
    )
    print("exported \(exported) PDFs for \(names.count - skipped.count) symbols")
    print("skipped (not SF Symbols): \(skipped.isEmpty ? "none" : skipped.joined(separator: ", "))")
}
