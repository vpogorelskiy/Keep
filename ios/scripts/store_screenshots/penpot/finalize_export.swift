// Turns the raw Penpot board exports into App Store screenshots.
//
// Usage (from ios/): xcrun swift scripts/store_screenshots/penpot/finalize_export.swift <rawDir> <outDir> [locale...]
// In:  <rawDir>/<locale>/NN_<name>_<1206|1320>.png  (board.export at scale = width / board width)
// Out: <outDir>/<locale>/NN_<name>_<W>x<H>.png      (deliver's layout: fastlane/screenshots)
//
// Penpot pads an export to whole pixels (1-2 px), so the image is cropped: the padding evenly on the left and
// right, the same at the top, and the bottom down to the store height (6.9" is ~2 px shorter than the boards'
// aspect). The result is RGB without alpha. Each locale's old PNGs in <outDir> are replaced, and every locale
// must end up with 7 screenshots × 2 sizes; anything else fails.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let storeHeights: [Int: Int] = [1206: 2622, 1320: 2868]
let boards = 7
let args = CommandLine.arguments
guard args.count >= 3 else {
    FileHandle.standardError.write(Data("usage: finalize_export.swift <rawDir> <outDir> [locale...]\n".utf8))
    exit(2)
}
let raw = URL(fileURLWithPath: args[1])
let out = URL(fileURLWithPath: args[2])
let fm = FileManager.default
var failures: [String] = []
var written = 0

func isDirectory(_ url: URL) -> Bool {
    var isDir: ObjCBool = false
    return fm.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
}

func finalize(_ file: URL, locale: String, into outDir: URL) -> String? {
    let base = file.deletingPathExtension().lastPathComponent
    guard let widthPart = base.split(separator: "_").last, let width = Int(widthPart), let height = storeHeights[width] else {
        return "\(locale)/\(file.lastPathComponent): name must end in _1206 or _1320"
    }
    guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        return "\(locale)/\(file.lastPathComponent): not a readable image"
    }
    let pad = (image.width - width) / 2
    guard (0...3).contains(pad), image.height - pad >= height,
          let cropped = image.cropping(to: CGRect(x: pad, y: pad, width: width, height: height)) else {
        return "\(locale)/\(file.lastPathComponent): \(image.width)×\(image.height) can't become \(width)×\(height)"
    }
    guard let srgb = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(
              data: nil,
              width: width,
              height: height,
              bitsPerComponent: 8,
              bytesPerRow: 0,
              space: srgb,
              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
          ) else {
        return "\(locale)/\(file.lastPathComponent): no drawing context"
    }
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.draw(cropped, in: CGRect(x: 0, y: 0, width: width, height: height))
    let name = "\(base.dropLast(widthPart.count))\(width)x\(height).png"
    let destination = outDir.appendingPathComponent(name)
    guard let result = context.makeImage(),
          let writer = CGImageDestinationCreateWithURL(destination as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        return "\(locale)/\(name): can't create the PNG"
    }
    CGImageDestinationAddImage(writer, result, nil)
    return CGImageDestinationFinalize(writer) ? nil : "\(locale)/\(name): writing failed"
}

do {
    let requested = Array(args.dropFirst(3))
    let locales = requested.isEmpty
        ? try fm.contentsOfDirectory(atPath: raw.path).filter { isDirectory(raw.appendingPathComponent($0)) }.sorted()
        : requested
    guard !locales.isEmpty else {
        FileHandle.standardError.write(Data("no locale folders in \(raw.path)\n".utf8))
        exit(1)
    }
    for locale in locales {
        let rawDir = raw.appendingPathComponent(locale)
        guard isDirectory(rawDir) else {
            failures.append("\(locale): no exports in \(rawDir.path)")
            continue
        }
        let files = try fm.contentsOfDirectory(atPath: rawDir.path).filter { $0.hasSuffix(".png") }.sorted()
        guard files.count == boards * storeHeights.count else {
            failures.append("\(locale): \(files.count) exports, expected \(boards * storeHeights.count)")
            continue
        }
        let outDir = out.appendingPathComponent(locale)
        try fm.createDirectory(at: outDir, withIntermediateDirectories: true)
        for old in try fm.contentsOfDirectory(atPath: outDir.path) where old.hasSuffix(".png") {
            try fm.removeItem(at: outDir.appendingPathComponent(old))
        }
        for file in files {
            if let failure = finalize(rawDir.appendingPathComponent(file), locale: locale, into: outDir) {
                failures.append(failure)
            } else {
                written += 1
            }
        }
    }
    FileHandle.standardOutput.write(Data("\(written) screenshots → \(out.path)\n".utf8))
} catch {
    failures.append("file error: \(error.localizedDescription)")
}
if !failures.isEmpty {
    FileHandle.standardError.write(Data(("FAILED:\n" + failures.joined(separator: "\n") + "\n").utf8))
    exit(1)
}
