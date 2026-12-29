import Foundation

// usage: swift tools/ui-kit/main.swift [output.md]   (from anywhere; default docs/UI-KIT.md)

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let sourceRoot = root.appending(path: "Nimbus")
let outputPath = CommandLine.arguments.count > 1
    ? URL(fileURLWithPath: CommandLine.arguments[1], relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
    : root.appending(path: "docs/UI-KIT.md")

// MARK: - Source model

struct Token {
    enum Kind { case ident, number, punct }
    let kind: Kind
    let text: String
    let line: Int
    let offset: Int
}

struct SourceFile {
    let path: String
    let raw: [Character]
    let code: [Character]
    let lineStarts: [Int]
    let debugLines: Set<Int>
    let tokens: [Token]

    func line(at offset: Int) -> Int {
        var low = 0, high = lineStarts.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if lineStarts[mid] <= offset { low = mid } else { high = mid - 1 }
        }
        return low + 1
    }
}

// Blanks comments and string contents character for character, so offsets in `code` match `raw`.
func stripped(_ raw: [Character]) -> [Character] {
    enum Frame { case code(interpolation: Bool, parens: Int), text(multiline: Bool, hashes: Int) }
    var out = raw
    var stack: [Frame] = [.code(interpolation: false, parens: 0)]
    var i = 0
    func at(_ j: Int) -> Character? { j < raw.count ? raw[j] : nil }
    func blank(_ j: Int) { if raw[j] != "\n" { out[j] = " " } }
    func hashes(from j: Int) -> Int { var n = 0; while at(j + n) == "#" { n += 1 }; return n }
    while i < raw.count {
        switch stack[stack.count - 1] {
        case .code(let interpolation, let parens):
            let c = raw[i]
            if c == "/", at(i + 1) == "/" {
                while i < raw.count, raw[i] != "\n" { blank(i); i += 1 }
                continue
            }
            if c == "/", at(i + 1) == "*" {
                var depth = 0
                repeat {
                    if raw[i] == "/", at(i + 1) == "*" { depth += 1; blank(i); blank(i + 1); i += 2; continue }
                    if raw[i] == "*", at(i + 1) == "/" { depth -= 1; blank(i); blank(i + 1); i += 2; continue }
                    blank(i); i += 1
                } while i < raw.count && depth > 0
                continue
            }
            let h = c == "#" ? hashes(from: i) : 0
            if at(i + h) == "\"" {
                let multiline = at(i + h + 1) == "\"" && at(i + h + 2) == "\""
                i += h + (multiline ? 3 : 1)
                stack.append(.text(multiline: multiline, hashes: h))
                continue
            }
            if interpolation {
                if c == "(" { stack[stack.count - 1] = .code(interpolation: true, parens: parens + 1) }
                if c == ")" {
                    if parens == 0 { stack.removeLast(); i += 1; continue }
                    stack[stack.count - 1] = .code(interpolation: true, parens: parens - 1)
                }
            }
            i += 1
        case .text(let multiline, let h):
            let c = raw[i]
            if c == "\\" {
                if hashes(from: i + 1) == h {
                    if at(i + 1 + h) == "(" {
                        for j in i..<(i + 1 + h) { blank(j) }
                        i += h + 2
                        stack.append(.code(interpolation: true, parens: 0))
                        continue
                    }
                    for j in i..<min(raw.count, i + h + 2) { blank(j) }
                    i += h + 2
                    continue
                }
            }
            if c == "\"" {
                let quotes = multiline ? 3 : 1
                if (0..<quotes).allSatisfy({ at(i + $0) == "\"" }), hashes(from: i + quotes) >= h {
                    i += quotes + h
                    stack.removeLast()
                    continue
                }
            }
            blank(i)
            i += 1
        }
    }
    return out
}

func tokenize(_ code: [Character], lineOf: (Int) -> Int) -> [Token] {
    var tokens: [Token] = []
    var i = 0
    func isIdentStart(_ c: Character) -> Bool { c == "_" || c.isLetter }
    func isIdent(_ c: Character) -> Bool { c == "_" || c.isLetter || c.isNumber }
    while i < code.count {
        let c = code[i]
        if c.isWhitespace { i += 1; continue }
        if isIdentStart(c) || ((c == "#" || c == "@") && i + 1 < code.count && isIdentStart(code[i + 1])) {
            let start = i
            i += 1
            while i < code.count, isIdent(code[i]) { i += 1 }
            tokens.append(Token(kind: .ident, text: String(code[start..<i]), line: lineOf(start), offset: start))
            continue
        }
        if c.isNumber {
            let start = i
            while i < code.count, code[i].isNumber || code[i] == "." || code[i] == "_",
                  !(code[i] == "." && (i + 1 >= code.count || !code[i + 1].isNumber)) { i += 1 }
            tokens.append(Token(kind: .number, text: String(code[start..<i]), line: lineOf(start), offset: start))
            continue
        }
        tokens.append(Token(kind: .punct, text: String(c), line: lineOf(i), offset: i))
        i += 1
    }
    return tokens
}

func debugLines(_ code: [Character]) -> Set<Int> {
    var result = Set<Int>()
    var frames: [Bool] = []
    let lines = String(code).split(separator: "\n", omittingEmptySubsequences: false)
    for (index, line) in lines.enumerated() {
        let text = line.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#if") {
            frames.append(text.contains("DEBUG") && !text.contains("!DEBUG"))
        } else if text.hasPrefix("#elseif") || text.hasPrefix("#else") {
            if !frames.isEmpty { frames[frames.count - 1] = text.hasPrefix("#elseif") && text.contains("DEBUG") }
        } else if text.hasPrefix("#endif") {
            _ = frames.popLast()
        }
        if frames.contains(true) { result.insert(index + 1) }
    }
    return result
}

func load(_ url: URL) -> SourceFile {
    let raw = Array((try? String(contentsOf: url, encoding: .utf8)) ?? "")
    var starts = [0]
    for (index, c) in raw.enumerated() where c == "\n" { starts.append(index + 1) }
    let code = stripped(raw)
    let path = String(url.path.dropFirst(root.path.count + 1))
    let lineOf: (Int) -> Int = { offset in
        var low = 0, high = starts.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if starts[mid] <= offset { low = mid } else { high = mid - 1 }
        }
        return low + 1
    }
    return SourceFile(path: path, raw: raw, code: code, lineStarts: starts, debugLines: debugLines(code),
                      tokens: tokenize(code, lineOf: lineOf))
}

// MARK: - Declarations and references

enum ItemKind: String {
    case view = "View", appKitBridge = "AppKit bridge", appKitView = "AppKit view", controller = "AppKit controller"
    case buttonStyle = "Button style", style = "Style", modifier = "Modifier", shape = "Shape"
    case viewModifierFunc = "View modifier", token = "Token", environment = "Environment"
    case function = "Function", constant = "Constant", support = "Support"
}

struct Declaration: Hashable {
    let name: String
    let file: String
    let line: Int
    let isPrivate: Bool
    let kind: ItemKind
    let isMember: Bool
    let generic: Bool

    var host = ""

    var key: String { isMember ? ".\(name)" : name }
    var id: String { "\(file)#\(key)" }
    var display: String {
        guard isMember else { return name }
        if !host.isEmpty { return "\(host).\(name)" }
        return ".\(name)" + (kind == .viewModifierFunc ? "()" : "")
    }
}

struct Reference {
    let file: String
    let owner: String?
    let ownerIsExtension: Bool
    let line: Int
    let isDebug: Bool
}

let typeKeywords: Set<String> = ["struct", "class", "enum", "protocol", "actor", "extension"]
let modifierWords: Set<String> = ["private", "fileprivate", "public", "internal", "open", "final", "nonisolated",
                                  "static", "override", "indirect", "isolated", "lazy", "weak", "unowned", "dynamic",
                                  "mutating", "nonmutating", "convenience", "required"]
let memberExtensionKinds: [String: ItemKind] = [
    "Color": .token, "ShapeStyle": .token, "Font": .token, "Animation": .token, "CGFloat": .token,
    "ButtonStyle": .buttonStyle, "PrimitiveButtonStyle": .buttonStyle, "LabelStyle": .style,
    "ToggleStyle": .style, "EnvironmentValues": .environment, "View": .viewModifierFunc,
]

func kind(forConformance conformance: String, keyword: String) -> ItemKind {
    let parts = Set(conformance.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
    if parts.contains("NSViewRepresentable") || parts.contains("NSViewControllerRepresentable") { return .appKitBridge }
    if parts.contains("ButtonStyle") || parts.contains("PrimitiveButtonStyle") { return .buttonStyle }
    if parts.contains("LabelStyle") || parts.contains("ToggleStyle") || parts.contains("MenuStyle") { return .style }
    if parts.contains("ViewModifier") { return .modifier }
    if parts.contains("Shape") || parts.contains("InsettableShape") { return .shape }
    if parts.contains("View") { return .view }
    if parts.contains(where: { $0.hasSuffix("Controller") && $0.hasPrefix("NS") }) || parts.contains("NSCollectionViewItem") {
        return .controller
    }
    if parts.contains(where: { $0.hasPrefix("NS") && ($0.hasSuffix("View") || $0.hasSuffix("Panel") || $0.hasSuffix("Window") || $0.hasSuffix("Button") || $0.hasSuffix("Layer")) })
        || parts.contains(where: { $0.hasPrefix("NSHostingView") || $0.hasPrefix("CA") && $0.hasSuffix("Layer") }) {
        return .appKitView
    }
    return .support
}

var kitTypeNames: Set<String> = []
var declarations: [Declaration] = []
var typeRefs: [String: [Reference]] = [:]
var memberRefs: [String: [Reference]] = [:]
var files: [SourceFile] = []

func scan(_ file: SourceFile) {
    let t = file.tokens
    var depth = 0
    var nesting = 0
    var owner: String?
    var ownerIsDebug = false
    var ownerKeyword = ""
    var extendedType = ""
    var awaitingBody = false
    var ownerDepthOpen = false
    var memberOwner: String?
    var lastLine = 0
    let inKit = file.path.hasPrefix("Nimbus/DesignSystem/") || file.path.hasPrefix("Nimbus/Components/")

    func modifiers(before index: Int) -> [String] {
        var words: [String] = []
        var j = index - 1
        while j >= 0 {
            let tok = t[j]
            if tok.kind == .ident, modifierWords.contains(tok.text) || tok.text.hasPrefix("@") {
                words.append(tok.text)
                j -= 1
                if j >= 0, t[j].text == ")" {
                    var parens = 0
                    while j >= 0 {
                        if t[j].text == ")" { parens += 1 }
                        if t[j].text == "(" { parens -= 1; if parens == 0 { j -= 1; break } }
                        j -= 1
                    }
                }
                continue
            }
            if tok.text == "(" || tok.text == ")" { j -= 1; continue }
            break
        }
        return words
    }

    func conformance(after index: Int) -> (String, Bool) {
        var j = index + 1
        var generic = false
        if j < t.count, t[j].text == "<" {
            generic = true
            var angle = 0
            while j < t.count {
                if t[j].text == "<" { angle += 1 }
                if t[j].text == ">" { angle -= 1; if angle == 0 { j += 1; break } }
                j += 1
            }
        }
        guard j < t.count, t[j].text == ":" else { return ("", generic) }
        var words: [String] = []
        var angle = 0
        j += 1
        while j < t.count, t[j].text != "{", !(t[j].text == "where" && angle == 0) {
            if t[j].text == "<" { angle += 1 }
            if t[j].text == ">" { angle -= 1 }
            words.append(t[j].text)
            j += 1
        }
        return (words.joined(separator: " "), generic)
    }

    var i = 0
    while i < t.count {
        let tok = t[i]
        if tok.line != lastLine {
            if owner != nil, !awaitingBody, nesting == 0, depth == 0, !ownerDepthOpen { owner = nil }
            lastLine = tok.line
        }
        let isDebugHere = file.debugLines.contains(tok.line) || ownerIsDebug
        switch tok.text {
        case "{":
            depth += 1; nesting += 1
            if depth == 1, awaitingBody { awaitingBody = false; ownerDepthOpen = true }
        case "}":
            depth -= 1; nesting -= 1
            if depth == 0, ownerDepthOpen { ownerDepthOpen = false; owner = nil; ownerIsDebug = false; memberOwner = nil }
        case "(", "[":
            nesting += 1
        case ")", "]":
            nesting -= 1
        default:
            break
        }
        guard tok.kind == .ident else { i += 1; continue }
        let previous = i > 0 ? t[i - 1].text : ""
        let next = i + 1 < t.count ? t[i + 1] : nil

        if depth == 0, owner == nil || !ownerDepthOpen, !awaitingBody {
            if typeKeywords.contains(tok.text), let name = next, name.kind == .ident {
                let mods = modifiers(before: i)
                let (conf, generic) = conformance(after: i + 1)
                owner = name.text
                ownerKeyword = tok.text
                extendedType = tok.text == "extension" ? name.text : ""
                ownerIsDebug = file.debugLines.contains(tok.line)
                awaitingBody = true
                if tok.text != "extension" {
                    let isPrivate = mods.contains("private") || mods.contains("fileprivate")
                    declarations.append(Declaration(name: name.text, file: file.path, line: name.line, isPrivate: isPrivate,
                                                    kind: kind(forConformance: conf, keyword: tok.text),
                                                    isMember: false, generic: generic))
                }
                i += 2
                continue
            }
            if tok.text == "func" || tok.text == "let" || tok.text == "var", let name = next, name.kind == .ident {
                let mods = modifiers(before: i)
                owner = name.text
                ownerKeyword = tok.text
                ownerIsDebug = file.debugLines.contains(tok.line)
                awaitingBody = tok.text == "func"
                declarations.append(Declaration(name: name.text, file: file.path, line: name.line,
                                                isPrivate: mods.contains("private") || mods.contains("fileprivate"),
                                                kind: tok.text == "func" ? .function : .constant,
                                                isMember: false, generic: false))
                i += 2
                continue
            }
            if tok.text == "#Preview" {
                owner = "#Preview"
                ownerKeyword = "preview"
                ownerIsDebug = true
                awaitingBody = true
                i += 1
                continue
            }
        }

        if depth == 1, ownerKeyword == "extension", tok.text == "func" || tok.text == "var" || tok.text == "let",
           let name = next, name.kind == .ident {
            memberOwner = nil
            let foreign = inKit && memberExtensionKinds[extendedType] == nil && !kitTypeNames.contains(extendedType)
            if let memberKind = memberExtensionKinds[extendedType] ?? (foreign ? .support : nil) {
                let mods = modifiers(before: i)
                let isStatic = mods.contains("static")
                let counts = foreign ? true
                    : memberKind == .viewModifierFunc ? tok.text == "func" && !isStatic
                    : memberKind == .environment ? !isStatic
                    : isStatic
                let isPrivate = mods.contains("private") || mods.contains("fileprivate")
                if counts {
                    var decl = Declaration(name: name.text, file: file.path, line: name.line, isPrivate: isPrivate,
                                           kind: memberKind, isMember: true, generic: false)
                    if foreign { decl.host = extendedType }
                    declarations.append(decl)
                    if !isPrivate { memberOwner = "." + name.text }
                }
            }
        }

        if previous == "extension" { i += 1; continue }
        let reference = Reference(file: file.path, owner: memberOwner ?? owner,
                                  ownerIsExtension: memberOwner == nil && ownerKeyword == "extension",
                                  line: tok.line, isDebug: isDebugHere)
        if previous == "." {
            memberRefs[tok.text, default: []].append(reference)
        } else if let first = tok.text.first, first.isUppercase {
            typeRefs[tok.text, default: []].append(reference)
        } else {
            typeRefs[tok.text, default: []].append(reference)
        }
        i += 1
    }
}

let enumerator = FileManager.default.enumerator(at: sourceRoot, includingPropertiesForKeys: nil)!
var urls: [URL] = []
for case let url as URL in enumerator where url.pathExtension == "swift" { urls.append(url) }
urls.sort { $0.path < $1.path }
files = urls.map(load)
for file in files where file.path.hasPrefix("Nimbus/DesignSystem/") || file.path.hasPrefix("Nimbus/Components/") {
    for (index, tok) in file.tokens.enumerated() where ["struct", "class", "enum", "protocol", "actor"].contains(tok.text) {
        if index + 1 < file.tokens.count { kitTypeNames.insert(file.tokens[index + 1].text) }
    }
}
files.forEach(scan)

// MARK: - Layers and surfaces

func isKit(_ path: String) -> Bool {
    path.hasPrefix("Nimbus/DesignSystem/") || path.hasPrefix("Nimbus/Components/")
}

func isDebugOnlyFile(_ path: String) -> Bool {
    path.hasPrefix("Nimbus/App/DesignPreview") || path.hasPrefix("Nimbus/App/Catalog/")
}

func surface(of path: String) -> String? {
    let name = (path as NSString).lastPathComponent.replacingOccurrences(of: ".swift", with: "")
    let parts = path.split(separator: "/").map(String.init)
    guard parts.count >= 2 else { return nil }
    switch parts[1] {
    case "Features":
        let feature = parts[2]
        switch (feature, name) {
        case ("Feed", "FollowingView"): return "Following"
        case ("Playlist", "PlaylistCollection"): return "Library collections"
        case ("Playlist", "PlaylistEditing"): return "Playlist editing"
        case ("Profile", "ProfileListView"): return "Profile lists"
        default: return feature
        }
    case "Player":
        switch name {
        case "PlayerPill", "PlayheadFill": return "Player pill"
        case "QueuePanel": return "Queue"
        case "FullPlayer", "FullPlayerComments", "VinylRecord": return "Full player"
        case "SpeedControl": return "Speed control"
        case "OutputPicker": return "Output picker"
        default: return name
        }
    case "App":
        if isDebugOnlyFile(path) { return nil }
        if parts.count > 3, parts[2] == "Shell" { return name == "Sidebar" ? "Sidebar" : "Window shell" }
        switch name {
        case "SettingsView": return "Settings"
        case "NimbusApp": return "Menus"
        default: return nil
        }
    case "SoundCloud":
        return name == "CaptchaChallenge" || name == "LoginWebView" ? "Sign-in & captcha" : nil
    default:
        return nil
    }
}

let fileByPath = Dictionary(uniqueKeysWithValues: files.map { ($0.path, $0) })
let kitItems = declarations.filter { isKit($0.file) && !$0.isPrivate && !$0.file.hasSuffix("Previews.swift") }
let allNonPrivate = declarations.filter { !$0.isPrivate }

struct Use: Hashable {
    let file: String
    let owner: String
    let ownerIsExtension: Bool
}

func references(to item: Declaration) -> [Reference] {
    let pool = item.isMember ? memberRefs[item.name] ?? [] : typeRefs[item.name] ?? []
    return pool.filter { ref in
        if ref.file == item.file && ref.owner == item.key { return false }
        if item.isPrivate { return ref.file == item.file }
        let shadowing = declarations.contains { $0.isPrivate && $0.name == item.name && $0.file == ref.file && $0.file != item.file }
        return !shadowing
    }
}

func declaration(named name: String?, in file: String) -> Declaration? {
    guard let name else { return nil }
    return declarations.first { $0.file == file && $0.name == name && !$0.isMember }
        ?? declarations.first { $0.name == name && !$0.isMember && !$0.isPrivate }
}

var directUses: [String: Set<Use>] = [:]
var debugUses: [String: Set<String>] = [:]
for item in kitItems {
    for ref in references(to: item) {
        if ref.isDebug || isDebugOnlyFile(ref.file) {
            debugUses[item.id, default: []].insert(ref.file)
        } else {
            directUses[item.id, default: []].insert(Use(file: ref.file, owner: ref.owner ?? "(file scope)",
                                                       ownerIsExtension: ref.ownerIsExtension))
        }
    }
}

let kitByKey: [String: Declaration] = {
    var map: [String: Declaration] = [:]
    for item in kitItems { map[item.id] = item }
    return map
}()

func kitOwner(of use: Use) -> Declaration? {
    if let hit = kitByKey["\(use.file)#\(use.owner)"] { return hit }
    guard isKit(use.file) else { return nil }
    return declaration(named: use.owner, in: use.file).flatMap { $0.isPrivate ? kitHostOfPrivate($0) : nil }
}

// A private helper in a kit file stands in for the public items of that file that use it.
func kitHostOfPrivate(_ decl: Declaration) -> Declaration? {
    let refs = (typeRefs[decl.name] ?? []).filter { $0.file == decl.file && $0.owner != decl.name && !$0.isDebug }
    for ref in refs {
        if let host = kitByKey["\(ref.file)#\(ref.owner ?? "")"] { return host }
        if let owner = ref.owner, owner.hasPrefix("."), let host = kitByKey["\(ref.file)#\(owner)"] { return host }
    }
    return nil
}

var surfaceMemo: [String: [String: String]] = [:]
func surfaces(of item: Declaration, visiting: Set<String> = []) -> [String: String] {
    if let memo = surfaceMemo[item.id] { return memo }
    if visiting.contains(item.id) { return [:] }
    var result: [String: String] = [:]
    for use in directUses[item.id] ?? [] {
        if let host = kitOwner(of: use) {
            if host.id == item.id { continue }
            for (surface, via) in surfaces(of: host, visiting: visiting.union([item.id])) where result[surface] == nil {
                result[surface] = via.isEmpty ? host.display : via
            }
        } else if let surface = surface(of: use.file) {
            result[surface] = ""
        }
    }
    if visiting.isEmpty { surfaceMemo[item.id] = result }
    return result
}

// MARK: - Literal inventory

func matches(_ pattern: String, in file: SourceFile) -> [(groups: [String], line: Int, offset: Int)] {
    let regex = try! NSRegularExpression(pattern: pattern)
    let code = String(file.code)
    let ns = code as NSString
    let utf16ToChar: [Int] = {
        var map = [Int](repeating: 0, count: ns.length + 1)
        var u = 0
        for (index, ch) in file.code.enumerated() {
            let width = String(ch).utf16.count
            for k in 0..<width { map[u + k] = index }
            u += width
        }
        map[ns.length] = file.code.count
        return map
    }()
    return regex.matches(in: code, range: NSRange(location: 0, length: ns.length)).map { match in
        let groups = (1..<match.numberOfRanges).map { index -> String in
            let range = match.range(at: index)
            return range.location == NSNotFound ? "" : ns.substring(with: range)
        }
        let offset = utf16ToChar[match.range.location]
        return (groups, file.line(at: offset), offset)
    }
}

func stringLiteral(in file: SourceFile, after offset: Int) -> String {
    var i = offset
    while i < file.raw.count, file.raw[i] != "\"" { i += 1 }
    i += 1
    var out = ""
    while i < file.raw.count, file.raw[i] != "\"" { out.append(file.raw[i]); i += 1 }
    return out
}

struct Tally {
    var count = 0
    var surfaces = Set<String>()
    var files = Set<String>()
}

let uiFiles = files.filter { (isKit($0.path) || surface(of: $0.path) != nil) }

func tally(_ pattern: String, key: ([String]) -> String?, includeKit: Bool = true) -> [(String, Tally)] {
    var result: [String: Tally] = [:]
    for file in uiFiles where includeKit || !isKit(file.path) {
        for hit in matches(pattern, in: file) where !file.debugLines.contains(hit.line) {
            guard let value = key(hit.groups) else { continue }
            result[value, default: Tally()].count += 1
            result[value, default: Tally()].files.insert(file.path)
            result[value, default: Tally()].surfaces.insert(surface(of: file.path) ?? "kit")
        }
    }
    return result.sorted { $0.value.count != $1.value.count ? $0.value.count > $1.value.count : $0.key < $1.key }
}

// MARK: - Report

func git(_ args: [String]) -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    process.arguments = ["-C", root.path] + args
    let pipe = Pipe()
    process.standardOutput = pipe
    try? process.run()
    process.waitUntilExit()
    return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

func link(_ decl: Declaration) -> String {
    "[\((decl.file as NSString).lastPathComponent):\(decl.line)](../\(decl.file)#L\(decl.line))"
}

func cell(_ text: String) -> String { text.isEmpty ? "—" : text.replacingOccurrences(of: "|", with: "\\|") }

let allSurfaces = Set(files.compactMap { surface(of: $0.path) }).sorted()
var out = ""
func w(_ line: String = "") { out += line + "\n" }

let commit = git(["rev-parse", "--short", "HEAD"])
let dirty = git(["status", "--porcelain", "--", "Nimbus"]).isEmpty ? "" : " + незакоммиченные правки"
let formatter = DateFormatter()
formatter.dateFormat = "dd.MM.yyyy"

w("# UI-kit Nimbus: что где используется")
w()
w("Сгенерировано `swift tools/ui-kit/main.swift` \(formatter.string(from: .now)) по `\(commit)`\(dirty). Не править руками — перезапустить скрипт.")
w()
w("Как читать: **kit** — всё непубличное-не-`private` в `DesignSystem/` и `Components/`. **Экран** — поверхность приложения, собранная из файлов `Features/`, `Player/`, `App/Shell/` и т. п. (раскладка — функция `surface(of:)` в скрипте). Ссылка из `#if DEBUG` или `#Preview` не считается использованием. Охват экранов транзитивный: `TrackRow` в `TrackTable` в `Likes` — значит, `TrackRow` на экране `Likes` «через TrackTable».")
w()
w("Ограничения: разбор лексический, без типов. Одноимённые члены (`.card`, `.glass`) могут совпасть с системными — такие строки помечены ⚠︎. Перегрузки и вызовы через `some View`-обёртки не различаются.")
w()

let reachable = kitItems.filter { !surfaces(of: $0).isEmpty }
let unused = kitItems.filter { surfaces(of: $0).isEmpty }
w("## Сводка")
w()
w("| | |")
w("|---|---|")
w("| Элементов kit | \(kitItems.count) (DesignSystem — \(kitItems.filter { $0.file.contains("/DesignSystem/") }.count), Components — \(kitItems.filter { $0.file.contains("/Components/") }.count)) |")
w("| Из них видны хотя бы на одном экране | \(reachable.count) |")
w("| Не видны ни на одном экране | \(unused.count) |")
w("| Экранов | \(allSurfaces.count) |")
w()

let systemCollisions: Set<String> = ["card", "glass", "plain", "bordered", "primary", "secondary", "accent", "title", "body",
                                     "shadow", "padding", "frame", "background", "overlay", "opacity", "font", "tint", "mask",
                                     "border", "offset", "clipShape"]

let groups = Dictionary(grouping: kitItems) { ($0.file as NSString).deletingLastPathComponent }
w("## Компоненты → экраны")
w()
for folder in groups.keys.sorted() {
    w("### \(folder.replacingOccurrences(of: "Nimbus/", with: ""))")
    w()
    w("| Элемент | Вид | Где объявлен | Используют напрямую | Экраны |")
    w("|---|---|---|---|---|")
    for item in groups[folder]!.sorted(by: { ($0.file, $0.line) < ($1.file, $1.line) }) {
        let direct = (directUses[item.id] ?? []).map { use -> String in
            if let host = kitOwner(of: use) { return host.display }
            if use.owner == "(file scope)" { return (use.file as NSString).lastPathComponent }
            return use.ownerIsExtension ? "ext. \(use.owner)" : use.owner
        }
        let directText = Set(direct).filter { $0 != item.display }.sorted().joined(separator: ", ")
        let reached = surfaces(of: item).sorted { $0.key < $1.key }.map { surface, via in
            via.isEmpty ? surface : "\(surface) _(через \(via))_"
        }.joined(separator: ", ")
        var name = "`\(item.display)`"
        if item.isMember, systemCollisions.contains(item.name) { name += " ⚠︎" }
        let onlyPreview = reached.isEmpty && debugUses[item.id] != nil ? "только превью" : ""
        w("| \(name) | \(item.kind.rawValue) | \(link(item)) | \(cell(directText)) | \(cell(reached.isEmpty ? onlyPreview : reached)) |")
    }
    w()
}

w("## Экраны → компоненты")
w()
w("Прямые зависимости каждого экрана от kit. В скобках — сколько ещё элементов kit приходит транзитивно.")
w()
w("| Экран | Файлы | Kit напрямую | + транзитивно |")
w("|---|---|---|---|")
for surfaceName in allSurfaces {
    let surfaceFiles = files.filter { surface(of: $0.path) == surfaceName }.map { ($0.path as NSString).lastPathComponent }
    let direct = kitItems.filter { item in
        (directUses[item.id] ?? []).contains { kitOwner(of: $0) == nil && surface(of: $0.file) == surfaceName }
    }
    let transitive = kitItems.filter { item in
        surfaces(of: item)[surfaceName] != nil && !direct.contains(item)
    }
    w("| **\(surfaceName)** | \(surfaceFiles.joined(separator: ", ")) | \(cell(direct.map { "`\($0.display)`" }.sorted().joined(separator: ", "))) | \(transitive.count) |")
}
w()

w("## Не используется ни на одном экране")
w()
if unused.isEmpty {
    w("Ничего.")
} else {
    w("| Элемент | Где | Почему не виден |")
    w("|---|---|---|")
    for item in unused.sorted(by: { ($0.file, $0.line) < ($1.file, $1.line) }) {
        let uses = directUses[item.id] ?? []
        let reason: String
        if !uses.isEmpty {
            let hosts = Set(uses.map { kitOwner(of: $0)?.display ?? $0.owner }).sorted().joined(separator: ", ")
            reason = "нужен только \(hosts), а тот не дошёл до экрана"
        } else if let debug = debugUses[item.id] {
            reason = "только в отладке: " + debug.map { ($0 as NSString).lastPathComponent }.sorted().joined(separator: ", ")
        } else {
            reason = "ссылок нет"
        }
        w("| `\(item.display)` | \(link(item)) | \(reason) |")
    }
}
w()

w("## Общее, но живёт не в kit")
w()
w("Не-`private` вью, стили и функции из файлов экранов, которые использует другой экран. Маршрутизация (оболочка окна и меню собирают страницы) не считается. Кандидаты в `Components/` или осознанные исключения из `docs/STRUCTURE.md`; ссылка из kit на экран — нарушение слоёв.")
w()
w("| Объявление | Вид | Где | Кто ещё использует |")
w("|---|---|---|---|")
let compositionRoots: Set<String> = ["Window shell", "Menus"]
let uiKinds: Set<ItemKind> = [.view, .buttonStyle, .style, .modifier, .shape, .appKitBridge, .appKitView, .function]
func sharesAcrossSurfaces(_ ref: Reference, home: String) -> Bool {
    guard !ref.isDebug, !isDebugOnlyFile(ref.file) else { return false }
    if isKit(ref.file) { return true }
    guard let other = surface(of: ref.file) else { return false }
    return other != home && !compositionRoots.contains(other)
}
let crossSurface = allNonPrivate.filter { decl in
    guard !isKit(decl.file), let home = surface(of: decl.file), !decl.isMember, uiKinds.contains(decl.kind) else { return false }
    return references(to: decl).contains { sharesAcrossSurfaces($0, home: home) }
}
for decl in crossSurface.sorted(by: { ($0.file, $0.line) < ($1.file, $1.line) }) {
    let home = surface(of: decl.file)
    let others = Set(references(to: decl).filter { sharesAcrossSurfaces($0, home: home ?? "") }.compactMap { ref -> String? in
        if isKit(ref.file) { return "**kit: " + (ref.owner ?? (ref.file as NSString).lastPathComponent) + "**" }
        return surface(of: ref.file)
    }).sorted()
    w("| `\(decl.name)` | \(decl.kind.rawValue) | \(link(decl)) | \(others.joined(separator: ", ")) |")
}
w()

w("## Локальные вью экранов")
w()
w("Вью, стили и модификаторы, объявленные внутри экранов и нигде больше не используемые. Похожие имена в разных экранах — повод проверить на дубли.")
w()
w("| Экран | Локальные типы |")
w("|---|---|")
let crossIDs = Set(crossSurface.map(\.id))
for surfaceName in allSurfaces {
    let local = declarations.filter {
        surface(of: $0.file) == surfaceName && !$0.isMember && !crossIDs.contains($0.id)
            && [.view, .buttonStyle, .style, .modifier, .shape, .appKitBridge, .appKitView].contains($0.kind)
            && !$0.file.hasSuffix("DesignPreview.swift")
    }
    guard !local.isEmpty else { continue }
    w("| \(surfaceName) | \(local.map { "`\($0.name)`" }.sorted().joined(separator: ", ")) |")
}
w()

w("## Живые значения: что фактически служит токенами")
w()
w("Литералы в продуктовом коде UI (kit + экраны, без DEBUG). Это то, что сейчас размазано по файлам вместо токенов; частые значения — кандидаты в именованные.")
w()

func writeTally(_ title: String, _ rows: [(String, Tally)], limit: Int = 40) {
    w("### \(title)")
    w()
    w("| Значение | Раз | Файлов | Где |")
    w("|---|---|---|---|")
    for (value, tally) in rows.prefix(limit) {
        let surfacesText = tally.surfaces.sorted().joined(separator: ", ")
        w("| `\(value)` | \(tally.count) | \(tally.files.count) | \(surfacesText) |")
    }
    if rows.count > limit { w("| … ещё \(rows.count - limit) | | | |") }
    w()
}

let fontSizes = tally(#"\.system\(\s*size:\s*([0-9.]+)(?:\s*,\s*weight:\s*\.(\w+))?(?:\s*,\s*design:\s*\.(\w+))?"#) { g in
    [g[0], g[1].isEmpty ? nil : g[1], g[2].isEmpty ? nil : g[2]].compactMap { $0 }.joined(separator: " ")
}
let textStyles = tally(#"\.font\(\s*\.(largeTitle|title|title2|title3|headline|subheadline|body|callout|footnote|caption|caption2)\b(?:\.(?:weight\(\.(\w+)\)|(bold)\(\)|(monospacedDigit)\(\)))?"#) { g in
    [g[0], g[1].isEmpty ? nil : g[1], g[2].isEmpty ? nil : "bold", g[3].isEmpty ? nil : "monospacedDigit"].compactMap { $0 }.joined(separator: " ")
}
let weights = tally(#"\.(?:fontWeight|weight)\(\s*\.(\w+)\s*\)"#) { $0[0] }
let radii = tally(#"cornerRadius:\s*([0-9.]+)"#) { $0[0] }
let literalColors: [(String, Tally)] = {
    var result: [String: Tally] = [:]
    for file in uiFiles {
        for hit in matches(#"(Color\(\s*(?:red|white|hue)\s*:[^)]*\))"#, in: file) where !file.debugLines.contains(hit.line) {
            let value = hit.groups[0].replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            result[value, default: Tally()].count += 1
            result[value, default: Tally()].files.insert(file.path)
            result[value, default: Tally()].surfaces.insert(surface(of: file.path) ?? "kit")
        }
    }
    return result.sorted { $0.value.count != $1.value.count ? $0.value.count > $1.value.count : $0.key < $1.key }
}()
let namedColors = tally(#"(?:Color\(\s*nsColor:\s*\.(\w+)\s*\)|Color\.(\w+)\b|\.foregroundStyle\(\s*\.(\w+)\b|\.(scOrange|nimbusInk|nimbusBone)\b)"#) { g in
    if !g[0].isEmpty { return "NSColor.\(g[0])" }
    if !g[1].isEmpty { return ["opacity", "resolve", "init", "mix"].contains(g[1]) ? nil : "Color.\(g[1])" }
    if !g[2].isEmpty { return ".\(g[2])" }
    return g[3].isEmpty ? nil : ".\(g[3])"
}
let opacities = tally(#"\.opacity\(\s*([0-9.]+)\s*\)"#) { $0[0] }
let paddings = tally(#"\.padding\(\s*(?:(\.\w+|\[[^\]]*\])\s*,\s*)?([0-9.]+)\s*\)"#) { g in
    g[0].isEmpty ? g[1] : "\(g[0]), \(g[1])"
}
let spacings = tally(#"spacing:\s*([0-9.]+)"#) { $0[0] }
let animations = tally(#"(?:withAnimation|\.animation)\(\s*\.(\w+)(?:\(\s*duration:\s*([0-9.]+))?"#) { g in
    g[1].isEmpty ? g[0] : "\(g[0]) \(g[1])s"
}
let glass = tally(#"(\.glassEffect\b|GlassEffectContainer|\.buttonStyle\(\s*\.glass(?:Prominent)?\b|\.glassEffectID\b|\.glassEffectTransition\b|NSGlassEffectView|backgroundExtensionEffect)"#) { $0[0].replacingOccurrences(of: " ", with: "") }

var symbolTally: [String: Tally] = [:]
for file in uiFiles {
    for hit in matches(#"(?:systemImage|systemName|systemSymbolName)\s*:\s*""#, in: file) where !file.debugLines.contains(hit.line) {
        let name = stringLiteral(in: file, after: hit.offset)
        guard !name.isEmpty, !name.contains("\\(") else { continue }
        symbolTally[name, default: Tally()].count += 1
        symbolTally[name, default: Tally()].files.insert(file.path)
        symbolTally[name, default: Tally()].surfaces.insert(surface(of: file.path) ?? "kit")
    }
}
let symbols = symbolTally.sorted {
    $0.value.surfaces.count != $1.value.surfaces.count ? $0.value.surfaces.count > $1.value.surfaces.count : $0.key < $1.key
}

writeTally("Шрифты: `.system(size:)`", fontSizes)
writeTally("Шрифты: текстовые стили", textStyles)
writeTally("Насыщенность `.fontWeight` / `.weight`", weights)
writeTally("Радиусы скругления", radii)
writeTally("Цвета: литералы", literalColors)
writeTally("Цвета: системные и именованные", namedColors)
writeTally("Прозрачность `.opacity(...)`", opacities, limit: 25)
writeTally("Отступы `.padding(...)`", paddings, limit: 30)
writeTally("Интервалы `spacing:`", spacings, limit: 30)
writeTally("Анимации", animations, limit: 25)
writeTally("Стекло", glass)
writeTally("SF Symbols (литералы; вычисляемые имена не попадают)", symbols, limit: 400)

// MARK: - Inventory for the in-app catalog

func swiftString(_ text: String) -> String {
    "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
}

func swiftLiterals(_ rows: [(String, Tally)]) -> String {
    rows.map { value, tally in
        "        Literal(value: \(swiftString(value)), count: \(tally.count), surfaces: [\(tally.surfaces.sorted().map(swiftString).joined(separator: ", "))]),"
    }.joined(separator: "\n")
}

var usage: [String: [String]] = [:]
for item in kitItems { usage[item.display] = surfaces(of: item).keys.sorted() }
for decl in declarations where !isKit(decl.file) && !decl.isMember && !decl.isPrivate {
    guard let home = surface(of: decl.file), uiKinds.contains(decl.kind) else { continue }
    var reached = Set([home])
    for ref in references(to: decl) where sharesAcrossSurfaces(ref, home: home) {
        if let other = surface(of: ref.file) { reached.insert(other) }
    }
    usage[decl.name] = reached.sorted()
}

var inventory = """
// Generated by `swift tools/ui-kit/main.swift` from the same scan as docs/UI-KIT.md; run it again rather than editing.
#if DEBUG
enum CatalogInventory {
    struct Literal: Hashable {
        let value: String
        let count: Int
        let surfaces: [String]
    }

    static let stamp = \(swiftString(formatter.string(from: .now) + " · " + commit))

    static let surfaces: [String: [String]] = [

"""
for key in usage.keys.sorted() {
    inventory += "        \(swiftString(key)): [\(usage[key]!.map(swiftString).joined(separator: ", "))],\n"
}
inventory += "    ]\n"
for (name, rows) in [("fontSizes", fontSizes), ("textStyles", textStyles), ("radii", radii), ("namedColors", namedColors),
                     ("literalColors", literalColors), ("opacities", opacities), ("paddings", paddings),
                     ("spacings", spacings), ("animations", animations), ("symbols", symbols)] {
    inventory += "\n    static let \(name): [Literal] = [\n\(swiftLiterals(rows))\n    ]\n"
}
inventory += "}\n#endif\n"
let inventoryURL = sourceRoot.appending(path: "App/Catalog/CatalogInventory.swift")
try? FileManager.default.createDirectory(at: inventoryURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try! inventory.write(to: inventoryURL, atomically: true, encoding: .utf8)

try! out.write(to: outputPath, atomically: true, encoding: .utf8)
print("wrote \(outputPath.path) and \(inventoryURL.path): \(kitItems.count) kit items, \(allSurfaces.count) surfaces, \(unused.count) unused")
