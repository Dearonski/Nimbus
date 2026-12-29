#if DEBUG
import AppKit
import SwiftUI

struct CatalogFoundations: View {
    let page: CatalogPage.Foundation

    var body: some View {
        switch page {
        case .colors: CatalogColors()
        case .typography: CatalogTypography()
        case .shape: CatalogShape()
        case .motion: CatalogMotion()
        case .glass: CatalogGlass()
        case .metrics: CatalogMetrics()
        case .symbols: CatalogSymbols()
        case .brand: CatalogBrand()
        }
    }
}

private let inventoryNote = "Values come from the tools/ui-kit scanner, debug files excluded. “kit” means DesignSystem and Components."

private struct LiteralRow<Sample: View>: View {
    let literal: CatalogInventory.Literal
    @ViewBuilder let sample: Sample

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            sample.frame(minWidth: 200, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(literal.value).font(.system(.callout, design: .monospaced))
                    Text("×\(literal.count)").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                }
                Text(literal.surfaces.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }
}

private struct LiteralList<Sample: View>: View {
    let title: String
    let literals: [CatalogInventory.Literal]
    @ViewBuilder let sample: (CatalogInventory.Literal) -> Sample

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(title) — \(literals.count) values").font(.title3.bold()).padding(.bottom, 6)
            ForEach(literals, id: \.self) { literal in
                LiteralRow(literal: literal) { sample(literal) }
                Divider()
            }
        }
    }
}

private struct CatalogColors: View {
    var body: some View {
        CatalogSheet(title: "Colors", subtitle: inventoryNote) {
            Specimen(name: "Tokens", file: "DesignSystem/Brand/Theme.swift",
                     note: "Only three own colors. The rest are system styles and the literals below.", usageKey: ".scOrange") {
                HStack(spacing: 16) {
                    swatch(.scOrange, ".scOrange")
                    swatch(.nimbusInk, ".nimbusInk")
                    swatch(.nimbusBone, ".nimbusBone")
                }
            }
            Specimen(name: "SCGradient", file: "DesignSystem/Brand/SCGradient.swift",
                     note: "Placeholder for missing artwork: one of 12 pairs, picked by id.") {
                FlowRow(spacing: 10) {
                    ForEach(0..<12, id: \.self) { index in
                        SCGradient(index: index)
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(alignment: .bottomLeading) {
                                Text("\(index)").font(.caption2.bold()).foregroundStyle(.white).padding(4)
                            }
                    }
                }
            }
            LiteralList(title: "System and named", literals: CatalogInventory.namedColors) { literal in
                ColorChip(style: namedStyle(literal.value))
            }
            LiteralList(title: "Color(…) literals", literals: CatalogInventory.literalColors) { literal in
                ColorChip(style: literalColor(literal.value).map(AnyShapeStyle.init))
            }
        }
    }

    private func swatch(_ color: Color, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color)
                .frame(width: 120, height: 72)
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.separator))
            Text(name).font(.system(.callout, design: .monospaced))
        }
    }

    private func namedStyle(_ value: String) -> AnyShapeStyle? {
        if value.hasPrefix("NSColor.") {
            let name = String(value.dropFirst("NSColor.".count))
            return (NSColor.value(forKey: name) as? NSColor).map { AnyShapeStyle(Color(nsColor: $0)) }
        }
        let name = value.hasPrefix("Color.") ? String(value.dropFirst(6)) : String(value.dropFirst())
        let styles: [String: AnyShapeStyle] = [
            "primary": AnyShapeStyle(.primary), "secondary": AnyShapeStyle(.secondary),
            "tertiary": AnyShapeStyle(.tertiary), "quaternary": AnyShapeStyle(.quaternary),
            "tint": AnyShapeStyle(.tint), "white": AnyShapeStyle(.white), "black": AnyShapeStyle(.black),
            "red": AnyShapeStyle(.red), "green": AnyShapeStyle(.green), "orange": AnyShapeStyle(.orange),
            "yellow": AnyShapeStyle(.yellow), "blue": AnyShapeStyle(.blue), "pink": AnyShapeStyle(.pink),
            "purple": AnyShapeStyle(.purple), "gray": AnyShapeStyle(.gray), "clear": AnyShapeStyle(.clear),
            "accentColor": AnyShapeStyle(Color.accentColor), "scOrange": AnyShapeStyle(Color.scOrange),
            "nimbusInk": AnyShapeStyle(Color.nimbusInk), "nimbusBone": AnyShapeStyle(Color.nimbusBone),
            "separator": AnyShapeStyle(.separator),
        ]
        return styles[name]
    }

    private func literalColor(_ value: String) -> Color? {
        func number(_ key: String) -> Double? {
            guard let range = value.range(of: #"\#(key):\s*([0-9.]+)"#, options: .regularExpression) else { return nil }
            return Double(value[range].split(separator: ":").last!.trimmingCharacters(in: .whitespaces))
        }
        let opacity = number("opacity") ?? 1
        if let red = number("red"), let green = number("green"), let blue = number("blue") {
            return Color(red: red, green: green, blue: blue, opacity: opacity)
        }
        if let white = number("white") { return Color(white: white, opacity: opacity) }
        return nil
    }
}

private struct ColorChip: View {
    let style: AnyShapeStyle?

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(style ?? AnyShapeStyle(.clear))
            .frame(width: 44, height: 28)
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.separator)
                if style == nil { Image(systemName: "questionmark").font(.caption).foregroundStyle(.tertiary) }
            }
    }
}

private struct CatalogTypography: View {
    var body: some View {
        CatalogSheet(title: "Typography",
                     subtitle: "No scale: sizes are inline numbers. The most frequent ones are token candidates. " + inventoryNote) {
            LiteralList(title: ".system(size:)", literals: CatalogInventory.fontSizes) { literal in
                Text("Polar Night 1:23").font(font(literal.value)).lineLimit(1)
            }
            LiteralList(title: "Text styles", literals: CatalogInventory.textStyles) { literal in
                Text("Polar Night 1:23").font(textStyle(literal.value)).lineLimit(1)
            }
        }
    }

    private func font(_ value: String) -> Font {
        let parts = value.split(separator: " ").map(String.init)
        let size = CGFloat(Double(parts.first ?? "13") ?? 13)
        let weight = parts.dropFirst().compactMap(Self.weights.index(forKey:)).first.map { Self.weights.values[$0] } ?? .regular
        let design = parts.dropFirst().compactMap(Self.designs.index(forKey:)).first.map { Self.designs.values[$0] } ?? .default
        return .system(size: size, weight: weight, design: design)
    }

    private func textStyle(_ value: String) -> Font {
        let parts = value.split(separator: " ").map(String.init)
        let styles: [String: Font] = [
            "largeTitle": .largeTitle, "title": .title, "title2": .title2, "title3": .title3, "headline": .headline,
            "subheadline": .subheadline, "body": .body, "callout": .callout, "footnote": .footnote,
            "caption": .caption, "caption2": .caption2,
        ]
        var font = styles[parts.first ?? "body"] ?? .body
        for part in parts.dropFirst() {
            if let weight = Self.weights[part] { font = font.weight(weight) }
            if part == "bold" { font = font.bold() }
            if part == "monospacedDigit" { font = font.monospacedDigit() }
        }
        return font
    }

    private static let weights: [String: Font.Weight] = [
        "ultraLight": .ultraLight, "thin": .thin, "light": .light, "regular": .regular, "medium": .medium,
        "semibold": .semibold, "bold": .bold, "heavy": .heavy, "black": .black,
    ]
    private static let designs: [String: Font.Design] = ["rounded": .rounded, "monospaced": .monospaced, "serif": .serif]
}

private struct CatalogShape: View {
    var body: some View {
        CatalogSheet(title: "Radii & Spacing", subtitle: inventoryNote) {
            LiteralList(title: "Radii cornerRadius:", literals: CatalogInventory.radii) { literal in
                RoundedRectangle(cornerRadius: CGFloat(Double(literal.value) ?? 0), style: .continuous)
                    .fill(.tint.opacity(0.25))
                    .overlay(RoundedRectangle(cornerRadius: CGFloat(Double(literal.value) ?? 0), style: .continuous).strokeBorder(.tint))
                    .frame(width: 72, height: 48)
            }
            LiteralList(title: "Spacing spacing:", literals: CatalogInventory.spacings) { literal in
                bar(literal.value)
            }
            LiteralList(title: "Padding .padding(…)", literals: CatalogInventory.paddings) { literal in
                bar(literal.value.split(separator: " ").last.map(String.init) ?? "0")
            }
            LiteralList(title: "Opacity .opacity(…)", literals: CatalogInventory.opacities) { literal in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(.primary.opacity(Double(literal.value) ?? 1)).frame(width: 32, height: 24)
                    RoundedRectangle(cornerRadius: 4).fill(Color.scOrange.opacity(Double(literal.value) ?? 1)).frame(width: 32, height: 24)
                }
            }
        }
    }

    private func bar(_ value: String) -> some View {
        Capsule().fill(.tint).frame(width: max(2, CGFloat(Double(value) ?? 0) * 3), height: 8)
    }
}

private struct CatalogMotion: View {
    @State private var flipped = false

    var body: some View {
        CatalogSheet(title: "Motion",
                     subtitle: "Press Play to run every curve at once. Previews can’t verify animation: check by eye or from a screen recording.") {
            Button(flipped ? "Back" : "Play") { flipped.toggle() }
                .glassButton(.prominent)
            LiteralList(title: "Animations", literals: CatalogInventory.animations) { literal in
                Capsule().fill(.quaternary).frame(width: 180, height: 14)
                    .overlay(alignment: flipped ? .trailing : .leading) {
                        Circle().fill(.tint).frame(width: 14, height: 14)
                    }
                    .animation(animation(literal.value), value: flipped)
            }
        }
    }

    private func animation(_ value: String) -> Animation {
        let parts = value.split(separator: " ")
        let duration = parts.count > 1 ? Double(parts[1].dropLast()) : nil
        switch parts.first {
        case "snappy": return duration.map { .snappy(duration: $0) } ?? .snappy
        case "smooth": return duration.map { .smooth(duration: $0) } ?? .smooth
        case "bouncy": return duration.map { .bouncy(duration: $0) } ?? .bouncy
        case "spring": return duration.map { .spring(duration: $0) } ?? .spring
        case "interactiveSpring": return .interactiveSpring
        case "easeIn": return .easeIn(duration: duration ?? 0.35)
        case "easeOut": return .easeOut(duration: duration ?? 0.35)
        case "easeInOut": return .easeInOut(duration: duration ?? 0.35)
        case "linear": return .linear(duration: duration ?? 0.35)
        default: return .default
        }
    }
}

private struct CatalogGlass: View {
    @State private var tab = CatalogTab.all

    var body: some View {
        CatalogSheet(title: "Glass", subtitle: "Wrappers from DesignSystem/Controls. Only the search suggestions panel bypasses them.") {
            ForEach([false, true], id: \.self) { busy in
                StateCaption(busy ? "On a busy background" : "On the window background") {
                    glassSet
                        .padding(20)
                        .background {
                            if busy {
                                Image(nsImage: NSImage(contentsOf: CatalogArt.folder.appending(path: "banner-1.png")) ?? NSImage())
                                    .resizable().aspectRatio(contentMode: .fill)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var glassSet: some View {
        VStack(alignment: .leading, spacing: 18) {
            Specimen(name: ".glassButton()", file: "DesignSystem/Controls/GlassButton.swift",
                     note: "neutral · prominent · icon, in every control size") {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach([ControlSize.small, .regular, .large], id: \.self) { size in
                        HStack(spacing: 8) {
                            Button("Play", systemImage: "play.fill") {}.glassButton(.prominent)
                            Button("Shuffle", systemImage: "shuffle") {}.glassButton()
                            Button("Follow") {}.glassButton()
                            Button("More", systemImage: "ellipsis") {}.labelStyle(.iconOnly).glassButton(.icon)
                            Text("height \(Int(GlassMetrics.height(size)))").font(.caption).foregroundStyle(.secondary)
                        }
                        .controlSize(size)
                    }
                }
            }
            Specimen(name: ".glassButtonRow()", note: "Adjacent glass merges into one strip") {
                HStack(spacing: 8) {
                    Button("Like", systemImage: "heart") {}.glassButton()
                    Button("Repost", systemImage: "arrow.2.squarepath") {}.glassButton()
                    Button("Share", systemImage: "square.and.arrow.up") {}.labelStyle(.iconOnly).glassButton(.icon)
                }
                .glassButtonRow()
            }
            Specimen(name: "GlassTabBar", file: "DesignSystem/Controls/GlassTabBar.swift") {
                GlassTabBar(tabs: CatalogTab.allCases, title: \.rawValue, selection: $tab)
            }
            HStack(spacing: 18) {
                Specimen(name: ".glassCapsule()") {
                    Text("Go+ · 2h ago").font(.callout).padding(.horizontal, 12).padding(.vertical, 6).glassCapsule()
                }
                Specimen(name: ".glassPlayCircle()") {
                    Image(systemName: "play.fill").font(.title2).foregroundStyle(.white)
                        .frame(width: 52, height: 52).glassPlayCircle()
                }
                Specimen(name: ".glassPanel()") {
                    Text("Player bar").padding(.horizontal, 24).padding(.vertical, 14)
                        .glassPanel(in: Capsule())
                }
            }
        }
    }
}

enum CatalogTab: String, CaseIterable, Identifiable {
    case all = "All"
    case tracks = "Tracks"
    case albums = "Albums"
    case playlists = "Playlists"

    var id: Self { self }
}

private struct CatalogMetrics: View {
    private let widths: [CGFloat] = [700, 868, 1000, 1188, 1440, 1800]

    var body: some View {
        CatalogSheet(title: "Layout Metrics",
                     subtitle: "ContentMetrics sizes things from the column width minus the gutters (gutter = \(Int(gutter))). Values at typical widths below.") {
            Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 8) {
                GridRow {
                    Text("Column").bold()
                    ForEach(["card", "wideCard", "hero", "shelfAvatar", "tile", "rowGrid", "rowArtwork"], id: \.self) {
                        Text($0).font(.system(.callout, design: .monospaced)).bold()
                    }
                }
                Divider()
                ForEach(widths, id: \.self) { width in
                    let metrics = ContentMetrics(usable: width - gutter * 2)
                    GridRow {
                        Text("\(Int(width))")
                        Text(points(metrics.card))
                        Text("\(points(metrics.wideCard.width))×\(points(metrics.wideCard.height))")
                        Text(points(metrics.hero))
                        Text(points(metrics.shelfAvatar))
                        Text(points(metrics.tile))
                        Text(points(metrics.rowGrid))
                        Text(points(metrics.rowArtwork))
                    }
                    .monospacedDigit()
                }
            }
            Specimen(name: "Card at 868 and 1188", usageKey: "ContentMetrics") {
                HStack(alignment: .bottom, spacing: 24) {
                    ForEach([868, 1188] as [CGFloat], id: \.self) { width in
                        let side = ContentMetrics(usable: width - gutter * 2).card
                        VStack(spacing: 6) {
                            Artwork(url: URL(string: CatalogArt.cover(3))).frame(width: side, height: side)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            Text("\(Int(width)) → \(points(side))").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func points(_ value: CGFloat) -> String { String(Int(value.rounded())) }
}

private struct CatalogSymbols: View {
    private let columns = [GridItem(.adaptive(minimum: 132), spacing: 10)]

    var body: some View {
        CatalogSheet(title: "SF Symbols — \(CatalogInventory.symbols.count)",
                     subtitle: "Literals only; names built in code are missed. Sorted by number of screens. " + inventoryNote) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(CatalogInventory.symbols, id: \.self) { symbol in
                    VStack(spacing: 6) {
                        Image(systemName: symbol.value).font(.system(size: 22)).frame(height: 30)
                        Text(symbol.value).font(.caption2).lineLimit(2).multilineTextAlignment(.center)
                        Text("×\(symbol.count) · \(symbol.surfaces.count) screens").font(.caption2).foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 96)
                    .padding(6)
                    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .help(symbol.surfaces.joined(separator: " · "))
                }
            }
        }
    }
}

private struct CatalogBrand: View {
    var body: some View {
        CatalogSheet(title: "Brand") {
            Specimen(name: "MarkTile", file: "DesignSystem/Brand/NimbusMark.swift") {
                HStack(alignment: .bottom, spacing: 20) {
                    MarkTile(size: 128, cornerRadius: 28)
                    MarkTile(size: 64, cornerRadius: 14)
                    MarkTile(size: 32, cornerRadius: 7)
                    MarkTile(size: 64, cornerRadius: 14, ground: .nimbusBone, letter: .nimbusInk)
                }
            }
            Specimen(name: "NimbusMark") {
                HStack(spacing: 20) {
                    NimbusMark().frame(width: 64, height: 64).padding(10).background(Color.nimbusInk)
                    NimbusMark(letter: .primary).frame(width: 64, height: 64)
                    NimbusMark(letter: .primary, knob: .primary).frame(width: 32, height: 32)
                }
            }
            Specimen(name: "FaderLoader", file: "DesignSystem/Feedback/FaderLoader.swift", note: "Loader made from the mark’s faders") {
                HStack(spacing: 24) {
                    ForEach([0.0, 0.33, 0.66], id: \.self) { phase in FaderLoader(size: 28, phaseOverride: phase) }
                    FaderLoader(size: 28)
                    FaderLoader(size: 16)
                }
            }
        }
    }
}
#endif
