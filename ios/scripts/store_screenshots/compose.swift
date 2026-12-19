// Composes the App Store screenshots: the layout of the Penpot boards "App Store / Light — <n> …"
// (page "App Store Screenshots"), drawn at each store size with the captured screens and the captions of
// `languages.json`.
//
//   xcrun swift compose.swift <captures dir> <output dir> [locale ...]
//
// <captures dir>/<locale>/AppStore/<State> — <Light|Dark>.png come from `fastlane store_screenshots`.
// Writes <output dir>/<locale>/<n>_<screen>_<width>x<height>.png, RGB without alpha.
// Fails, naming the locale and caption, when a capture or caption is missing or a line can't fit its box
// at the smallest allowed size. A headline that doesn't fit at the board's size is set smaller (printed).

import AppKit
import Foundation

// MARK: - Layout (board points, 402×874, as on the Penpot page)

struct Phone {
    let x: CGFloat
    let y: CGFloat
    let screenWidth: CGFloat
    let capture: String
}

struct Board {
    let number: Int
    let name: String
    let headlineKey: String
    let lineKey: String?
    let headlineSize: CGFloat
    let headlineBox: (x: CGFloat, width: CGFloat)
    let phones: [Phone]
    let syncArrows: Bool
}

let boardSize = CGSize(width: 402, height: 874)
let wholePhone = { (capture: String) in Phone(x: 47, y: 194, screenWidth: 290, capture: capture) }
let cutPhone = { (capture: String) in Phone(x: 16, y: 194, screenWidth: 348, capture: capture) }
let standardBox: (x: CGFloat, width: CGFloat) = (16, 370)

let boards: [Board] = [
    board(1, "add-expense", "addExpense", line: "addExpenseLine", phones: [wholePhone("Add Expense — Light")]),
    board(
        2,
        "shared",
        "shared",
        line: "sharedLine",
        phones: [
            Phone(x: 18, y: 200, screenWidth: 218, capture: "Transactions — Light"),
            Phone(x: 160, y: 400, screenWidth: 218, capture: "Transactions — Dark")
        ],
        syncArrows: true
    ),
    board(3, "voice", "voice", phones: [wholePhone("Voice — Light")]),
    board(4, "split", "split", phones: [wholePhone("Split — Light")]),
    board(5, "drafts", "drafts", line: "draftsLine", size: 34, box: (8, 386), phones: [cutPhone("Drafts — Light")]),
    board(6, "budget", "budget", phones: [cutPhone("Budget — Light")]),
    board(7, "overview", "overview", phones: [cutPhone("Overview — Light")])
]

func board(
    _ number: Int,
    _ name: String,
    _ headlineKey: String,
    line lineKey: String? = nil,
    size: CGFloat = 38,
    box: (x: CGFloat, width: CGFloat) = standardBox,
    phones: [Phone],
    syncArrows: Bool = false
) -> Board {
    Board(
        number: number,
        name: name,
        headlineKey: headlineKey,
        lineKey: lineKey,
        headlineSize: size,
        headlineBox: box,
        phones: phones,
        syncArrows: syncArrows
    )
}

/// App Store Connect sizes: 6.9" (iPhone 17 Pro Max) and 6.3" (iPhone 17).
let outputSizes = [CGSize(width: 1320, height: 2868), CGSize(width: 1206, height: 2622)]

enum Style {
    static let headlineY: CGFloat = 50
    static let lineY: CGFloat = 148
    static let lineSize: CGFloat = 17
    static let lineHeight: CGFloat = 1.12
    static let minimumHeadlineSize: CGFloat = 28
    static let minimumLineSize: CGFloat = 13
    static let maxHeadlineLines = 2
    static let headlineColor = NSColor.black
    static let lineColor = hex(0x6E6E73)
    static let backgroundTop = NSColor.white
    static let backgroundBottom = hex(0xF2F2F7)
    static let backgroundSolidUntil: CGFloat = 0.35
    static let frameColor = hex(0x1C1C1E)
    static let frameStroke = hex(0x6E6E73)
    static let buttonColor = hex(0x3A3A3C)
    static let screenPlaceholder = hex(0xE5E5EA)
    // The sync symbol of board 2 ("Sync arrows"): arrow.trianglehead.2.clockwise turned 90°, about 88×74 pt.
    static let syncSymbol = "arrow.trianglehead.2.clockwise"
    static let syncCenter = CGPoint(x: 309, y: 343)
    static let syncPointSize: CGFloat = 74
    static let syncWeight = NSFont.Weight.semibold
    static let syncColor = hex(0x31BBB0)
}

func hex(_ value: Int) -> NSColor {
    NSColor(
        srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
        green: CGFloat((value >> 8) & 0xFF) / 255,
        blue: CGFloat(value & 0xFF) / 255,
        alpha: 1
    )
}

// MARK: - Errors

struct ComposeError: Error, CustomStringConvertible {
    let description: String
}

// MARK: - Text

func font(size: CGFloat, weight: NSFont.Weight) -> NSFont {
    NSFont.systemFont(ofSize: size, weight: weight)
}

func width(of line: String, font: NSFont) -> CGFloat {
    (line as NSString).size(withAttributes: [.font: font]).width
}

/// The largest size from `preferred` down to `minimum` (in 0.5 pt steps) at which every line fits `boxWidth`.
func fittingSize(lines: [String], preferred: CGFloat, minimum: CGFloat, boxWidth: CGFloat, weight: NSFont.Weight) -> CGFloat? {
    var size = preferred
    while size >= minimum {
        let candidate = font(size: size, weight: weight)
        if lines.allSatisfy({ width(of: $0, font: candidate) <= boxWidth }) {
            return size
        }
        size -= 0.5
    }
    return nil
}

struct TextBlock {
    let lines: [String]
    let size: CGFloat
    let weight: NSFont.Weight
    let color: NSColor
    /// Board points: the box's left edge and the first line box's top.
    let origin: CGPoint
    let width: CGFloat
}

/// Centred lines, each in a line box of `size × lineHeight`, like Penpot's text with line height 1.12.
func draw(_ block: TextBlock) {
    let textFont = font(size: block.size, weight: block.weight)
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    let attributes: [NSAttributedString.Key: Any] = [.font: textFont, .foregroundColor: block.color, .paragraphStyle: paragraph]
    let lineBox = block.size * Style.lineHeight
    let textHeight = textFont.ascender - textFont.descender
    for (index, line) in block.lines.enumerated() {
        let top = block.origin.y + CGFloat(index) * lineBox + (lineBox - textHeight) / 2
        let rect = CGRect(x: block.origin.x, y: top, width: block.width, height: textHeight)
        NSAttributedString(string: line, attributes: attributes).draw(with: rect, options: [.usesLineFragmentOrigin])
    }
}

// MARK: - Shapes

func fill(_ rect: CGRect, radius: CGFloat, color: NSColor) {
    color.setFill()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
}

func drawBackground() {
    let gradient = NSGradient(
        colors: [Style.backgroundTop, Style.backgroundTop, Style.backgroundBottom],
        atLocations: [0, Style.backgroundSolidUntil, 1],
        colorSpace: .sRGB
    )
    // Flipped context: angle 90 runs from the top edge down.
    gradient?.draw(in: CGRect(origin: .zero, size: boardSize), angle: 90)
}

/// Penpot's generic phone (`storage.phone` on the page).
///
/// Buttons, a dark body with an inner stroke and a soft shadow, the screen with rounded corners, the Dynamic
/// Island.
func drawPhone(_ phone: Phone, screen: NSImage) {
    let scale = phone.screenWidth / boardSize.width
    let screenHeight = (boardSize.height * scale).rounded()
    let bezel = max(7, (phone.screenWidth * 0.031).rounded())
    let origin = CGPoint(x: phone.x, y: phone.y)
    let button = { (left: CGFloat, top: CGFloat, height: CGFloat) in
        fill(CGRect(x: left, y: origin.y + top * scale, width: 4, height: height * scale), radius: 2, color: Style.buttonColor)
    }
    button(origin.x - 3, 130, 34)
    button(origin.x - 3, 185, 62)
    button(origin.x - 3, 260, 62)
    button(origin.x + phone.screenWidth + 2 * bezel - 1, 215, 96)

    drawBody(
        CGRect(x: origin.x, y: origin.y, width: phone.screenWidth + 2 * bezel, height: screenHeight + 2 * bezel),
        radius: 62 * scale + bezel
    )

    let screenRect = CGRect(x: origin.x + bezel, y: origin.y + bezel, width: phone.screenWidth, height: screenHeight)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: screenRect, xRadius: 62 * scale, yRadius: 62 * scale).addClip()
    Style.screenPlaceholder.setFill()
    screenRect.fill()
    screen.draw(
        in: screenRect,
        from: .zero,
        operation: .sourceOver,
        fraction: 1,
        respectFlipped: true,
        hints: [.interpolation: NSImageInterpolation.high]
    )
    NSGraphicsContext.restoreGraphicsState()

    let island = CGRect(
        x: screenRect.minX + (phone.screenWidth - 125 * scale) / 2,
        y: screenRect.minY + 14 * scale,
        width: 125 * scale,
        height: 37 * scale
    )
    fill(island, radius: 19 * scale, color: .black)
}

/// The dark body with a soft shadow and a 1.5 pt inner stroke.
func drawBody(_ body: CGRect, radius: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.16)
    // Flipped context: a positive height moves the shadow down.
    shadow.shadowOffset = NSSize(width: 0, height: 12)
    shadow.shadowBlurRadius = 32
    shadow.set()
    fill(body, radius: radius, color: Style.frameColor)
    NSGraphicsContext.restoreGraphicsState()
    let stroke = NSBezierPath(roundedRect: body.insetBy(dx: 0.75, dy: 0.75), xRadius: radius - 0.75, yRadius: radius - 0.75)
    stroke.lineWidth = 1.5
    Style.frameStroke.setStroke()
    stroke.stroke()
}

func drawSyncArrows() throws {
    let configuration = NSImage.SymbolConfiguration(pointSize: Style.syncPointSize, weight: Style.syncWeight)
        .applying(NSImage.SymbolConfiguration(paletteColors: [Style.syncColor]))
    guard let symbol = NSImage(systemSymbolName: Style.syncSymbol, accessibilityDescription: nil)?
        .withSymbolConfiguration(configuration),
          let context = NSGraphicsContext.current?.cgContext else {
        throw ComposeError(description: "SF Symbol \(Style.syncSymbol) is not available on this Mac")
    }
    let size = symbol.size
    context.saveGState()
    context.translateBy(x: Style.syncCenter.x, y: Style.syncCenter.y)
    context.rotate(by: .pi / 2)
    let rect = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
    symbol.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    context.restoreGState()
}

// MARK: - Composition

struct Captions {
    let headline: TextBlock
    let line: TextBlock?
}

func captions(for board: Board, locale: String, texts: [String: String]) throws -> Captions {
    guard let headline = texts[board.headlineKey], !headline.isEmpty else {
        throw ComposeError(description: "caption '\(board.headlineKey)' is missing")
    }
    let lines = headline.components(separatedBy: "\n")
    guard lines.count <= Style.maxHeadlineLines else {
        throw ComposeError(description: "caption '\(board.headlineKey)' has more than \(Style.maxHeadlineLines) lines")
    }
    guard let size = fittingSize(
        lines: lines,
        preferred: board.headlineSize,
        minimum: Style.minimumHeadlineSize,
        boxWidth: board.headlineBox.width,
        weight: .bold
    ) else {
        throw ComposeError(description: "caption '\(board.headlineKey)' doesn't fit at \(Style.minimumHeadlineSize) pt: \(headline)")
    }
    let headlineBlock = TextBlock(
        lines: lines,
        size: size,
        weight: .bold,
        color: Style.headlineColor,
        origin: CGPoint(x: board.headlineBox.x, y: Style.headlineY),
        width: board.headlineBox.width
    )
    return Captions(headline: headlineBlock, line: try board.lineKey.map { try smallLine(key: $0, texts: texts) })
}

func smallLine(key: String, texts: [String: String]) throws -> TextBlock {
    guard let text = texts[key], !text.isEmpty else {
        throw ComposeError(description: "caption '\(key)' is missing")
    }
    guard let lineSize = fittingSize(
        lines: [text],
        preferred: Style.lineSize,
        minimum: Style.minimumLineSize,
        boxWidth: standardBox.width,
        weight: .regular
    ) else {
        throw ComposeError(description: "caption '\(key)' doesn't fit at \(Style.minimumLineSize) pt: \(text)")
    }
    return TextBlock(
        lines: [text],
        size: lineSize,
        weight: .regular,
        color: Style.lineColor,
        origin: CGPoint(x: standardBox.x, y: Style.lineY),
        width: standardBox.width
    )
}

func render(board: Board, captions: Captions, screens: [String: NSImage], size: CGSize) throws -> Data {
    // RGB with no alpha channel, which App Store Connect requires.
    guard let context = CGContext(
        data: nil,
        width: Int(size.width),
        height: Int(size.height),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else {
        throw ComposeError(description: "can't create a \(Int(size.width))×\(Int(size.height)) bitmap")
    }
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    // Board points with a top-left origin. 6.9" is 2 px shorter than the board's aspect: its bottom edge is cut.
    let scale = size.width / boardSize.width
    context.translateBy(x: 0, y: size.height)
    context.scaleBy(x: scale, y: -scale)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)

    drawBackground()
    draw(captions.headline)
    if let line = captions.line {
        draw(line)
    }
    for phone in board.phones {
        guard let screen = screens[phone.capture] else {
            throw ComposeError(description: "capture '\(phone.capture)' is missing")
        }
        drawPhone(phone, screen: screen)
    }
    if board.syncArrows {
        try drawSyncArrows()
    }
    return try pngData(context)
}

func pngData(_ context: CGContext) throws -> Data {
    let png = NSMutableData()
    guard let image = context.makeImage(),
          let destination = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil) else {
        throw ComposeError(description: "can't encode the PNG")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw ComposeError(description: "can't encode the PNG")
    }
    return png as Data
}

// MARK: - Main

/// Command-line output (this is a script, not app code).
func say(_ text: String) {
    FileHandle.standardOutput.write(Data((text + "\n").utf8))
}

func loadCaptures(in directory: URL) -> [String: NSImage] {
    var screens: [String: NSImage] = [:]
    for capture in Set(boards.flatMap { $0.phones.map(\.capture) }) {
        if let image = NSImage(contentsOf: directory.appendingPathComponent("\(capture).png")) {
            screens[capture] = image
        }
    }
    return screens
}

/// Composes one language; returns its problems (the others still run).
func compose(locale: String, texts: [String: String], captures: URL, output: URL) throws -> [String] {
    let screens = loadCaptures(in: captures.appendingPathComponent(locale).appendingPathComponent("AppStore"))
    let directory = output.appendingPathComponent(locale)
    if FileManager.default.fileExists(atPath: directory.path) {
        try FileManager.default.removeItem(at: directory)
    }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var problems: [String] = []
    for board in boards {
        do {
            let caption = try captions(for: board, locale: locale, texts: texts)
            if caption.headline.size < board.headlineSize {
                say("\(locale) #\(board.number): headline at \(caption.headline.size) pt (board: \(board.headlineSize))")
            }
            if let line = caption.line, line.size < Style.lineSize {
                say("\(locale) #\(board.number): small line at \(line.size) pt")
            }
            for size in outputSizes {
                let png = try render(board: board, captions: caption, screens: screens, size: size)
                let name = String(format: "%02d_%@_%dx%d.png", board.number, board.name, Int(size.width), Int(size.height))
                try png.write(to: directory.appendingPathComponent(name))
            }
        } catch let error as ComposeError {
            problems.append("\(locale) #\(board.number): \(error.description)")
        }
    }
    return problems
}

func run() throws {
    let arguments = CommandLine.arguments
    guard arguments.count >= 3 else {
        throw ComposeError(description: "Usage: xcrun swift compose.swift <captures dir> <output dir> [locale ...]")
    }
    let languagesFile = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("languages.json")
    guard let root = try JSONSerialization.jsonObject(with: Data(contentsOf: languagesFile)) as? [String: Any],
          let languages = root["languages"] as? [String: [String: Any]] else {
        throw ComposeError(description: "can't read \(languagesFile.path)")
    }
    let locales = arguments.count > 3 ? Array(arguments[3...]) : languages.keys.sorted()
    var problems: [String] = []
    for locale in locales {
        guard let texts = languages[locale]?["captions"] as? [String: String] else {
            problems.append("\(locale): not in languages.json")
            continue
        }
        problems += try compose(
            locale: locale,
            texts: texts,
            captures: URL(fileURLWithPath: arguments[1], isDirectory: true),
            output: URL(fileURLWithPath: arguments[2], isDirectory: true)
        )
    }
    guard problems.isEmpty else {
        throw ComposeError(description: problems.joined(separator: "\n"))
    }
    say("Composed \(locales.count) language(s) into \(arguments[2])")
}

do {
    try run()
} catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
