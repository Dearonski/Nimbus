#if DEBUG
import AppKit

// Real image files behind `file://` URLs, so covers go through Nuke, `scArtwork` and the palette exactly as live ones do.
nonisolated enum CatalogArt {
    static let count = 24
    static let folder = URL.temporaryDirectory.appending(path: "NimbusCatalog", directoryHint: .isDirectory)
    private static let variants = ["large", "t300x300", "t500x500", "original"]

    static func cover(_ index: Int) -> String { url("cover-\(index % count)") }
    static func avatar(_ index: Int) -> String { url("avatar-\(index % count)") }
    static func banner(_ index: Int) -> String { folder.appending(path: "banner-\(index % 4).png").absoluteString }

    private static func url(_ name: String) -> String {
        folder.appending(path: "\(name)-large.png").absoluteString
    }

    static func prepare() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for index in 0..<count {
            write("cover-\(index)", variants: variants, size: CGSize(width: 500, height: 500)) { drawCover(index, in: $0, $1) }
            write("avatar-\(index)", variants: variants, size: CGSize(width: 400, height: 400)) { drawAvatar(index, in: $0, $1) }
        }
        for index in 0..<4 {
            write("banner-\(index)", variants: nil, size: CGSize(width: 1240, height: 260)) { drawBanner(index, in: $0, $1) }
        }
    }

    private static func write(_ name: String, variants: [String]?, size: CGSize, draw: (CGContext, CGSize) -> Void) {
        let names = variants.map { $0.map { "\(name)-\($0).png" } } ?? ["\(name).png"]
        let urls = names.map { folder.appending(path: $0) }
        guard !urls.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) else { return }
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        draw(context, size)
        guard let image = context.makeImage(),
              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
        for url in urls { try? data.write(to: url) }
    }

    private static func color(_ hue: Double, _ saturation: Double, _ brightness: Double, _ alpha: Double = 1) -> CGColor {
        NSColor(hue: hue.truncatingRemainder(dividingBy: 1), saturation: saturation, brightness: brightness, alpha: alpha).cgColor
    }

    private static func hue(_ index: Int) -> Double {
        (Double(index) * 0.618).truncatingRemainder(dividingBy: 1)
    }

    private static func gradient(_ colors: [CGColor]) -> CGGradient {
        CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
    }

    private static func drawCover(_ index: Int, in context: CGContext, _ size: CGSize) {
        let h = hue(index)
        context.drawLinearGradient(gradient([color(h, 0.65, 0.9), color(h + 0.14, 0.85, 0.3)]),
                                   start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
        let light = color(h + 0.5, 0.25, 1, 0.85)
        switch index % 4 {
        case 0:
            context.setFillColor(light)
            context.fillEllipse(in: CGRect(x: size.width * 0.28, y: size.height * 0.22, width: size.width * 0.44, height: size.width * 0.44))
            context.setFillColor(color(h, 0.9, 0.2, 0.55))
            context.fill(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.3))
        case 1:
            for band in 0..<7 {
                context.setFillColor(color(h + Double(band) * 0.04, 0.5, 1, 0.1 + Double(band) * 0.06))
                context.fill(CGRect(x: 0, y: CGFloat(band) * size.height / 7, width: size.width, height: size.height / 14))
            }
        case 2:
            context.setStrokeColor(light)
            for ring in 1...6 {
                let radius = CGFloat(ring) * size.width * 0.07
                context.setLineWidth(CGFloat(7 - ring) * 2)
                context.strokeEllipse(in: CGRect(x: size.width / 2 - radius, y: size.height / 2 - radius, width: radius * 2, height: radius * 2))
            }
        default:
            context.setFillColor(light)
            context.move(to: CGPoint(x: 0, y: size.height * 0.1))
            context.addLine(to: CGPoint(x: size.width * 0.9, y: size.height))
            context.addLine(to: CGPoint(x: size.width * 0.55, y: size.height))
            context.addLine(to: CGPoint(x: 0, y: size.height * 0.45))
            context.fillPath()
            context.setFillColor(color(h + 0.3, 0.7, 0.95, 0.7))
            context.fillEllipse(in: CGRect(x: size.width * 0.62, y: size.height * 0.12, width: size.width * 0.22, height: size.width * 0.22))
        }
    }

    private static func drawAvatar(_ index: Int, in context: CGContext, _ size: CGSize) {
        let h = hue(index + 7)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        context.drawRadialGradient(gradient([color(h, 0.35, 0.95), color(h + 0.08, 0.75, 0.4)]),
                                   startCenter: center, startRadius: 0, endCenter: center, endRadius: size.width * 0.75,
                                   options: [.drawsAfterEndLocation])
        context.setFillColor(color(h, 0.2, 1, 0.55))
        context.fillEllipse(in: CGRect(x: size.width * 0.34, y: size.height * 0.46, width: size.width * 0.32, height: size.width * 0.32))
        context.fillEllipse(in: CGRect(x: size.width * 0.18, y: -size.height * 0.2, width: size.width * 0.64, height: size.height * 0.6))
    }

    private static func drawBanner(_ index: Int, in context: CGContext, _ size: CGSize) {
        let h = hue(index + 3)
        context.drawLinearGradient(gradient([color(h, 0.7, 0.35), color(h + 0.1, 0.55, 0.75), color(h + 0.2, 0.7, 0.3)]),
                                   start: .zero, end: CGPoint(x: size.width, y: 0), options: [])
        for blob in 0..<5 {
            let x = size.width * CGFloat(blob) / 5 + 60
            context.setFillColor(color(h + Double(blob) * 0.05, 0.3, 1, 0.12))
            context.fillEllipse(in: CGRect(x: x, y: -80, width: 320, height: 320))
        }
    }
}
#endif
