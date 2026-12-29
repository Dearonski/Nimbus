import SwiftUI
import Observation

enum CollectionScope: String, CaseIterable, Identifiable {
    case all = "All"
    case created = "Created"
    case liked = "Liked"
    case artist = "Artist"
    case track = "Track"

    var id: Self { self }
}

enum CollectionSort: String, CaseIterable, Identifiable {
    case recent = "Recently added"
    case title = "Title"
    case updated = "Recently updated"
    case tracks = "Most tracks"

    var id: Self { self }
}

// Where a set in the library came from, which is what its caption marks.
enum CollectionOrigin {
    case created, liked, madeForYou
}

// Shared by a collection page and the window's toolbar, which holds the controls.
@MainActor
@Observable
final class CollectionControls {
    let section: LibrarySection
    var layout: LibraryLayout {
        didSet { store(layout.rawValue, "layout") }
    }
    var sort: CollectionSort {
        didSet { store(sort.rawValue, "sort") }
    }
    var scope: CollectionScope = .all
    var query = ""

    @ObservationIgnored private let persists: Bool

    init(section: LibrarySection, persists: Bool = true) {
        self.section = section
        self.persists = persists
        let defaults = UserDefaults.standard
        let key = "\(section.rawValue.lowercased())."
        layout = persists ? defaults.string(forKey: key + "layout").flatMap(LibraryLayout.init) ?? .grid : .grid
        sort = persists ? defaults.string(forKey: key + "sort").flatMap(CollectionSort.init) ?? .recent : .recent
    }

    var scopes: [CollectionScope] {
        section == .stations ? [.all, .artist, .track] : [.all, .created, .liked]
    }

    private func store(_ value: String, _ name: String) {
        guard persists else { return }
        UserDefaults.standard.set(value, forKey: "\(section.rawValue.lowercased()).\(name)")
    }
}

// The compact rows, or the site's cards with the waveform.
enum HistoryLayout: String, CaseIterable, Identifiable {
    case rows, cards

    var id: Self { self }

    var title: String { rawValue.capitalized }

    var systemImage: String {
        switch self {
        case .rows: "list.bullet"
        case .cards: "rectangle.grid.1x2"
        }
    }
}

// History's own: it has no scope or sort, only how the tracks are drawn and a filter over them.
@MainActor
@Observable
final class HistoryControls {
    var layout: HistoryLayout {
        didSet { if persists { UserDefaults.standard.set(layout.rawValue, forKey: "history.layout") } }
    }
    var query = ""

    @ObservationIgnored private let persists: Bool

    init(persists: Bool = true) {
        self.persists = persists
        layout = persists ? UserDefaults.standard.string(forKey: "history.layout").flatMap(HistoryLayout.init) ?? .rows : .rows
    }
}

// Text tabs over the list, as the site shows them: the choice is the page's, not the window's.
struct ScopeTabs: View {
    let controls: CollectionControls

    var body: some View {
        HStack(spacing: 4) {
            ForEach(controls.scopes, id: \.self) { scope in
                let selected = controls.scope == scope
                Button { controls.scope = scope } label: {
                    Text(scope.rawValue)
                        .font(.system(size: 13, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Capsule().fill(.primary.opacity(selected ? 0.08 : 0)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
