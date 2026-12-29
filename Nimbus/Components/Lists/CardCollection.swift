import AppKit
import SwiftUI

/// A one-column list of SwiftUI cards scrolled by AppKit. A `LazyVStack` re-runs layout and
/// redraws on every scroll frame; here a frame only moves layers, and a recycled cell swaps its
/// root view instead of building a card from nothing.
struct CardCollection<Item: Identifiable, Card: View>: NSViewRepresentable {
    /// How the rows get their heights. A key names the rows that share one, so each is measured
    /// once per width; a token is anything besides the width that changes them.
    enum Rows {
        case measured(by: (Item) -> AnyHashable, token: AnyHashable = 0)
        /// For rows that are each their own height and change it themselves — a comment, its replies
        /// arriving. A row stands at `estimate` until it is on screen and reports its real one; the
        /// key then only names the row the height is remembered for.
        case selfSizing(by: (Item) -> AnyHashable, estimate: CGFloat)
        /// Cards in columns rather than one to a row, all one height: as many as fit at this width.
        case grid(CardGrid, token: AnyHashable = 0)
    }

    let items: [Item]
    let rows: Rows
    var insets = NSEdgeInsets(top: 16, left: 24, bottom: 16, right: 24)
    var spacing: CGFloat = 20
    /// Room kept under the last row for whatever floats over the list.
    var bottomReserve: CGFloat = 0
    /// A bar pinned over the list's top below the toolbar, which the rows scroll under as well.
    var topBar: CGFloat = 0
    /// A new value means a different list: the old scroll offset is meaningless.
    var topToken: String = ""
    /// The footer under the last row, and what reaching the end asks for.
    var paging: ListPaging? = nil
    var chrome = CardCollectionChrome()
    /// How far a row reaches past the column's edges, for a highlight that bleeds out of it.
    var rowOutset: CGFloat = 0
    var onClick: () -> Void = {}
    /// The rows next in the direction of travel, handed over before they are on screen.
    var onPrefetch: ([Item]) -> Void = { _ in }
    @ViewBuilder let card: (Item) -> Card

    func makeCoordinator() -> CardCollectionCoordinator { CardCollectionCoordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        context.coordinator.makeScrollView()
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: CardCollectionCoordinator) {
        coordinator.tearDown()
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let environment = context.environment
        let byID = Dictionary(items.map { (AnyHashable($0.id), $0) }, uniquingKeysWith: { first, _ in first })
        let card = card
        let loadMore = paging?.loadMore
        let heightKey: (Item) -> AnyHashable
        let sizing: CardCollectionCoordinator.Sizing
        switch rows {
        case .measured(let key, let token):
            heightKey = key
            sizing = .measured(token: token)
        case .selfSizing(let key, let estimate):
            heightKey = key
            sizing = .selfSizing(estimate: estimate)
        case .grid(let grid, let token):
            heightKey = { _ in 0 }
            sizing = .grid(grid, token: token)
        }
        var chrome = chrome
        chrome.header = chrome.header.map { AnyView($0.environment(\.self, environment)) }
        chrome.lead = chrome.lead.map { AnyView($0.environment(\.self, environment)) }
        if var side = chrome.side {
            side.content = AnyView(side.content.environment(\.self, environment))
            chrome.side = side
        }
        let onPrefetch = onPrefetch
        context.coordinator.update(CardCollectionCoordinator.Input(
            ids: items.map { AnyHashable($0.id) },
            content: { id in byID[id].map { AnyView(card($0).environment(\.self, environment)) } },
            heightKey: { id in byID[id].map(heightKey) ?? AnyHashable(0) },
            footer: AnyView(paging?.footer.environment(\.self, environment)),
            chrome: chrome, sizing: sizing, rowOutset: rowOutset,
            insets: insets, spacing: spacing,
            bottomReserve: bottomReserve, topBar: topBar, topToken: topToken,
            footerHeight: paging?.height ?? 0, footerStandsForRows: paging?.standsForRows ?? false,
            canPage: paging?.canPage ?? false,
            onNearEnd: { if let loadMore { Task { await loadMore() } } }, onClick: onClick,
            onPrefetch: { ids in onPrefetch(ids.compactMap { byID[$0] }) }))
    }
}

/// What a page puts around its rows: a hero above them, a lead opening their column, and a column
/// beside them — each sizes itself.
struct CardCollectionChrome {
    /// A page's hero, the full width above the rows.
    var header: AnyView? = nil
    /// What opens the rows' own column, under the header and beside the side column.
    var lead: AnyView? = nil
    var side: CardCollectionSide? = nil
    /// How far down the header its title ends; nil for the header's bottom less its last row.
    var titleEdge: CGFloat? = nil
    /// Told when the header's title goes under the toolbar and when it comes back.
    var onTitleCollapse: ((Bool) -> Void)? = nil
}

struct CardGrid: Equatable {
    var minimum: CGFloat
    var spacing: CGFloat
}

/// A column that stands beside the rows while there is room and under the last of them when there is not.
struct CardCollectionSide {
    var width: CGFloat
    var spacing: CGFloat
    var spacingBelow: CGFloat = 26
    var isBeside: Bool
    /// Held in view while the rows scroll past it, instead of leaving with the header.
    var pins = false
    var topInset: CGFloat = 16
    var bottomInset: CGFloat = 16
    var content: AnyView
}

@MainActor
final class CardCollectionCoordinator: NSObject, NSCollectionViewDataSource, NSCollectionViewDelegateFlowLayout {
    enum Sizing {
        case measured(token: AnyHashable)
        case selfSizing(estimate: CGFloat)
        case grid(CardGrid, token: AnyHashable)
    }

    struct Input {
        var ids: [AnyHashable] = []
        var content: (AnyHashable) -> AnyView? = { _ in nil }
        var heightKey: (AnyHashable) -> AnyHashable = { _ in 0 }
        var footer = AnyView(EmptyView())
        var chrome = CardCollectionChrome()
        var sizing = Sizing.measured(token: 0)
        var rowOutset: CGFloat = 0
        var insets = NSEdgeInsets()
        var spacing: CGFloat = 0
        var bottomReserve: CGFloat = 0
        var topBar: CGFloat = 0
        var topToken = ""
        var footerHeight: CGFloat = 0
        var footerStandsForRows = false
        var canPage = false
        var onNearEnd: () -> Void = {}
        var onClick: () -> Void = {}
        var onPrefetch: ([AnyHashable]) -> Void = { _ in }

        var header: AnyView? { chrome.header }
        var lead: AnyView? { chrome.lead }
        var side: CardCollectionSide? { chrome.side }
        var titleEdge: CGFloat? { chrome.titleEdge }
        var onTitleCollapse: ((Bool) -> Void)? { chrome.onTitleCollapse }
        var selfSizing: Bool { if case .selfSizing = sizing { true } else { false } }
        var estimatedHeight: CGFloat { if case .selfSizing(let estimate) = sizing { estimate } else { 80 } }
        var grid: CardGrid? { if case .grid(let grid, _) = sizing { grid } else { nil } }
        var layoutToken: AnyHashable {
            switch sizing {
            case .measured(let token), .grid(_, let token): token
            case .selfSizing: 0
            }
        }
    }

    private var input = Input()
    private let scrollView = TitlebarAwareScrollView()
    private let collectionView = CardCollectionView()
    private let layout = CardFlowLayout()
    private var headerHost: ScrollAwareHostingView<AnyView>?
    private var sideHost: ScrollAwareHostingView<AnyView>?
    private var leadHost: ScrollAwareHostingView<AnyView>?
    private var headerHeight: CGFloat = 0
    private var leadHeight: CGFloat = 0
    private var sideHeight: CGFloat = 0
    /// What the rows are laid out under; it follows `leadHeight` a frame at a time when that grows by itself.
    private var shownLeadHeight: CGFloat = 0
    private var leadWidth: CGFloat = 0
    private var leadMotion: Motion?
    private var displayLink: CADisplayLink?

    private struct Motion {
        let spring: Spring
        let from: CGFloat
        let to: CGFloat
        let start = CACurrentMediaTime()

        /// Nil once it has settled.
        func value(at time: CFTimeInterval) -> CGFloat? {
            let elapsed = time - start
            guard elapsed < spring.settlingDuration else { return nil }
            return from + spring.value(target: to - from, time: elapsed)
        }
    }
    private let prototype = NSHostingController(rootView: AnyView(EmptyView()))
    private let sideEdge = CAGradientLayer()
    private var heights: [AnyHashable: CGFloat] = [:]
    // One per row, so a layout pass over thousands of rows is an array read, not a key and a lookup each.
    private var rowHeights: [CGFloat] = []
    private var measuredWidth: CGFloat = 0
    private var rowIndex: [AnyHashable: Int] = [:]
    private var reportedAreStale = false
    /// How much rows above the window have grown since the last layout; the scroll offset follows, or the page jumps.
    private var pendingShift: CGFloat = 0
    private var clipWidth: CGFloat = 0
    private var hasContent = false
    private var isLiveScrolling = false
    private var visibleAreStale = false
    private var lastDisplayed = 0
    private let probe = ScrollProbe.isEnabled ? ScrollProbe() : nil
    private static let prefetchWindow = 12
    /// A fast flick covers about forty rows a second and a page takes a quarter of one to arrive:
    /// asked for eight rows out, the list reached its end first in twelve pages out of fifteen.
    private static let runwayScreens: CGFloat = 3
    /// The row count the next page was last asked for at, so a scroll frame asks once, not sixty times a second.
    private var askedAt = -1
    /// Nil until first said: a rebuilt page must tell the shell it is at the top, whatever the last one left.
    private var titleCollapsed: Bool?

    private static let cellID = NSUserInterfaceItemIdentifier("card")
    private static let footerID = NSUserInterfaceItemIdentifier("footer")

    func makeScrollView() -> NSScrollView {
        layout.scrollDirection = .vertical
        layout.minimumInteritemSpacing = 0
        collectionView.collectionViewLayout = layout
        collectionView.backgroundColors = [.clear]
        collectionView.isSelectable = false
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(CardCell.self, forItemWithIdentifier: Self.cellID)
        collectionView.register(CardFooterView.self,
                                forSupplementaryViewOfKind: NSCollectionView.elementKindSectionFooter,
                                withIdentifier: Self.footerID)

        let click = NSClickGestureRecognizer(target: self, action: #selector(clicked))
        // The cards underneath keep their own clicks; this only tells the page one happened.
        click.delaysPrimaryMouseButtonEvents = false
        collectionView.addGestureRecognizer(click)

        // The first page usually lands before the list has a frame, when there is no runway to measure.
        collectionView.onLaidOut = { [weak self] in
            // Only after a fresh `prepare`: the collection also lays itself out on every scroll frame to tile.
            guard let self, layout.isFreshlyPrepared else { return }
            layout.isFreshlyPrepared = false
            positionAccessories()
            askIfNearEnd()
        }
        scrollView.documentView = collectionView
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.contentView.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(clipFrameChanged),
                                               name: NSView.frameDidChangeNotification,
                                               object: scrollView.contentView)
        NotificationCenter.default.addObserver(self, selector: #selector(liveScrollBegan),
                                               name: NSScrollView.willStartLiveScrollNotification, object: scrollView)
        NotificationCenter.default.addObserver(self, selector: #selector(liveScrollEnded),
                                               name: NSScrollView.didEndLiveScrollNotification, object: scrollView)
        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(clipScrolled),
                                               name: NSView.boundsDidChangeNotification,
                                               object: scrollView.contentView)
        probe?.attach(to: scrollView)
        return scrollView
    }

    func update(_ new: Input) {
        let old = input
        input = new

        // Scrollers already follow `contentInsets`; an inset of their own on top stopped the bar twice as high.
        scrollView.contentInsets.bottom = new.bottomReserve
        scrollView.topBar = new.topBar
        layout.minimumLineSpacing = new.spacing
        layout.minimumInteritemSpacing = new.grid?.spacing ?? 0
        if old.grid != new.grid { layout.invalidateLayout() }
        let sideMoves = old.side != nil && new.side != nil && old.side?.isBeside != new.side?.isBeside
        showAccessories()
        if sideMoves { fadeSideIn() }

        if new.selfSizing, old.ids != new.ids {
            rowIndex = Dictionary(new.ids.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        }

        let remeasure = old.layoutToken != new.layoutToken
        if remeasure {
            heights.removeAll()
            rowHeights.removeAll()
        }

        if !hasContent {
            hasContent = true
            collectionView.reloadData()
        } else if old.ids != new.ids {
            // A page landing at the end is the common case by far, and the one that arrives mid-scroll:
            // reloading for it rebuilt every visible card and re-measured every row, 100 ms and more.
            // Only onto rows it really holds: with a reload still pending it already counts the new rows,
            // and inserting on top threw an inconsistency exception through SwiftUI's update.
            if new.ids.count > old.ids.count, new.ids.starts(with: old.ids),
               collectionView.numberOfItems(inSection: 0) == old.ids.count {
                let added = (old.ids.count..<new.ids.count).map { IndexPath(item: $0, section: 0) }
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0
                    collectionView.insertItems(at: Set(added))
                }
                visibleAreStale = true
            } else {
                rowHeights.removeAll()
                collectionView.reloadData()
            }
        } else if remeasure || old.footerHeight != new.footerHeight
                    || old.footerStandsForRows != new.footerStandsForRows || old.spacing != new.spacing {
            layout.invalidateLayout()
            visibleAreStale = visibleAreStale || remeasure
        } else {
            // Nothing about the rows changed, but what a card captures may have — a filter's queue, the theme.
            visibleAreStale = true
        }
        refreshVisibleIfIdle()

        // Paging opening up asks again too: rows shown from a cache already used up the ask for their count.
        if old.ids != new.ids || new.canPage && !old.canPage {
            // A different list of the same length would otherwise count as already asked.
            askedAt = -1
            // A page that lands without filling the runway asks for the next one without waiting for a scroll.
            DispatchQueue.main.async { [weak self] in self?.askIfNearEnd() }
        }

        let footerPath = IndexPath(item: 0, section: 0)
        (collectionView.supplementaryView(forElementKind: NSCollectionView.elementKindSectionFooter,
                                          at: footerPath) as? CardFooterView)?.show(new.footer)

        if old.topToken != new.topToken, !old.ids.isEmpty {
            scrollView.scrollToTop()
        }
    }

    /// Cards on screen take their new inputs once the list is at rest: eight root views swapped in
    /// the middle of a fling is two frames gone for something nobody can see change.
    private func refreshVisibleIfIdle() {
        guard visibleAreStale, !isLiveScrolling else { return }
        visibleAreStale = false
        for indexPath in collectionView.indexPathsForVisibleItems() {
            guard indexPath.item < input.ids.count,
                  let cell = collectionView.item(at: indexPath) as? CardCell,
                  let content = content(at: indexPath.item) else { continue }
            cell.show(content)
        }
    }

    @objc private func liveScrollBegan() { isLiveScrolling = true }

    @objc private func liveScrollEnded() {
        isLiveScrolling = false
        refreshVisibleIfIdle()
    }

    func numberOfSections(in collectionView: NSCollectionView) -> Int { 1 }

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        input.ids.count
    }

    func collectionView(_ collectionView: NSCollectionView,
                        itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let item = collectionView.makeItem(withIdentifier: Self.cellID, for: indexPath)
        guard indexPath.item < input.ids.count, let cell = item as? CardCell,
              let content = content(at: indexPath.item) else { return item }
        let start = CACurrentMediaTime()
        cell.show(content)
        if let probe {
            // Only while measuring: brings the card's update forward so it can be timed.
            cell.view.layoutSubtreeIfNeeded()
            probe.swapped(ms: (CACurrentMediaTime() - start) * 1000)
        }
        return item
    }

    func collectionView(_ collectionView: NSCollectionView,
                        viewForSupplementaryElementOfKind kind: NSCollectionView.SupplementaryElementKind,
                        at indexPath: IndexPath) -> NSView {
        let view = collectionView.makeSupplementaryView(ofKind: kind, withIdentifier: Self.footerID, for: indexPath)
        (view as? CardFooterView)?.show(input.footer)
        return view
    }

    private func content(at index: Int) -> AnyView? {
        let id = input.ids[index]
        guard let content = input.content(id) else { return nil }
        guard input.selfSizing else { return content }
        return AnyView(SelfMeasured(content: content, width: nil) { [weak self] in self?.rowMeasured(id, $0) })
    }

    private func rowMeasured(_ id: AnyHashable, _ height: CGFloat) {
        let key = input.heightKey(id)
        guard height > 0, abs((heights[key] ?? -1) - height) > 0.5 else { return }
        heights[key] = height
        guard let index = rowIndex[id], index < rowHeights.count else { return }
        let first = collectionView.indexPathsForVisibleItems().map(\.item).min() ?? 0
        if index < first { pendingShift += height - rowHeights[index] }
        rowHeights[index] = height
        // Several rows report in one pass; the layout answers once.
        guard !reportedAreStale else { return }
        reportedAreStale = true
        DispatchQueue.main.async { [weak self] in self?.applyReported() }
    }

    private func applyReported() {
        reportedAreStale = false
        layout.invalidateLayout()
        guard pendingShift != 0 else { return }
        collectionView.layoutSubtreeIfNeeded()
        let clip = scrollView.contentView
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: clip.bounds.minY + pendingShift))
        scrollView.reflectScrolledClipView(clip)
        pendingShift = 0
    }

    @objc private func clicked() { input.onClick() }

    @objc private func clipScrolled() {
        probe?.scrolled()
        if input.side?.pins == true { positionAccessories() }
        askIfNearEnd()
        reportTitle()
    }

    private func reportTitle() {
        guard let report = input.onTitleCollapse, headerHeight > 0 else { return }
        let edge = input.titleEdge ?? headerHeight - 72
        let offset = scrollView.contentView.bounds.minY + scrollView.contentInsets.top
        let collapsed = offset > edge
        guard collapsed != titleCollapsed else { return }
        titleCollapsed = collapsed
        // A turn later: this can run inside a layout pass, and the shell's title is SwiftUI state.
        DispatchQueue.main.async { report(collapsed) }
    }

    private func askIfNearEnd() {
        let count = input.ids.count
        guard input.canPage, count > 0, askedAt != count else { return }
        let clip = scrollView.contentView.bounds
        guard clip.height > 0,
              collectionView.frame.height - clip.maxY < clip.height * Self.runwayScreens else { return }
        askedAt = count
        input.onNearEnd()
    }

    @objc private func clipFrameChanged() {
        let width = scrollView.contentView.bounds.width
        guard abs(width - clipWidth) > 0.5 else { return }
        clipWidth = width
        showAccessories()
        layout.invalidateLayout()
    }

    // MARK: - Header and side column

    private func host(_ existing: ScrollAwareHostingView<AnyView>?,
                      for content: AnyView?) -> ScrollAwareHostingView<AnyView>? {
        guard content != nil else {
            existing?.removeFromSuperview()
            return nil
        }
        if let existing { return existing }
        let host = ScrollAwareHostingView(rootView: AnyView(EmptyView()))
        host.sizingOptions = []
        host.safeAreaRegions = []
        collectionView.addSubview(host)
        return host
    }

    /// Hands the accessories their content at the width they are about to have, then makes room.
    private func showAccessories() {
        let width = scrollView.contentView.bounds.width
        headerHost = host(headerHost, for: input.header)
        sideHost = host(sideHost, for: input.side?.content)
        leadHost = host(leadHost, for: input.lead)
        // Unfolding is the container opening over content already in place, not the text racing the rows.
        leadHost?.clipsToBounds = true
        if input.header == nil { headerHeight = 0 }
        if input.lead == nil {
            leadHeight = 0
            shownLeadHeight = 0
        }
        if input.side == nil { sideHeight = 0 }
        // Asked once before the view has a frame; content laid out at no width is all line breaks.
        if width > 100 {
            // Measured here the first time: the hosts report a frame later, and the column had stood
            // at the top of the page for that frame, over where the hero was about to be.
            if let header = input.header, headerHeight == 0 {
                headerHeight = fittingHeight(of: header, width: width)
            }
            if let side = input.side, sideHeight == 0 {
                sideHeight = fittingHeight(of: side.content, width: sideWidth(side, in: width))
            }
            // `leadWidth` stays unset, so the host's own first report corrects this without animating.
            if let lead = input.lead, leadHeight == 0 {
                leadHeight = fittingHeight(of: lead, width: columnWidth(in: width))
                shownLeadHeight = leadHeight
            }
            if let header = input.header {
                headerHost?.rootView = AnyView(SelfMeasured(content: header, width: width) { [weak self] in
                    self?.measured(\.headerHeight, $0)
                })
            }
            if let side = input.side {
                sideHost?.rootView = AnyView(SelfMeasured(content: side.content, width: sideWidth(side, in: width)) { [weak self] in
                    self?.measured(\.sideHeight, $0)
                })
            }
            if let lead = input.lead {
                let column = columnWidth(in: width)
                leadHost?.rootView = AnyView(SelfMeasured(content: lead, width: column) { [weak self] in
                    self?.leadMeasured($0, at: column)
                })
            }
        }
        makeRoomForAccessories()
    }

    /// Its ideal height, as the host's own report measures it: a hero of flexible height asked
    /// for the height it wants under an unlimited proposal answers with all of it.
    private func fittingHeight(of content: AnyView, width: CGFloat) -> CGFloat {
        prototype.rootView = AnyView(content.frame(width: width).fixedSize(horizontal: false, vertical: true))
        let height = prototype.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
        // Dropped at once: left in place, the measuring copy would start the content's own loading.
        prototype.rootView = AnyView(EmptyView())
        guard height.isFinite, height < 20_000 else { return 0 }
        return max(height.rounded(.up), 0)
    }

    /// A lead that grows at a width it already had was opened by hand — a description unfolding —
    /// and the rows slide out from under it as they did in a SwiftUI stack. Anything else is a resize.
    private func leadMeasured(_ height: CGFloat, at width: CGFloat) {
        // Noted before the height check: the first report can match the measured seed exactly.
        let sameWidth = abs(leadWidth - width) < 0.5
        leadWidth = width
        guard abs(leadHeight - height) > 0.5 else { return }
        leadHeight = height
        if sameWidth, shownLeadHeight > 0 {
            leadMotion = Motion(spring: Spring(duration: 0.25, bounce: 0), from: shownLeadHeight, to: height)
            startDisplayLink()
        } else {
            leadMotion = nil
            shownLeadHeight = height
            DispatchQueue.main.async { [weak self] in self?.makeRoomForAccessories() }
        }
    }

    // Reported from inside the host's own layout pass; resizing the host there is laying it out reentrantly.
    private func measured(_ height: ReferenceWritableKeyPath<CardCollectionCoordinator, CGFloat>, _ value: CGFloat) {
        guard abs(self[keyPath: height] - value) > 0.5 else { return }
        self[keyPath: height] = value
        DispatchQueue.main.async { [weak self] in self?.makeRoomForAccessories() }
    }

    private func sideWidth(_ side: CardCollectionSide, in width: CGFloat) -> CGFloat {
        side.isBeside ? side.width : max(width - input.insets.left - input.insets.right, 1)
    }

    /// A resize is the hand on the window's edge, so the layout keeps up with it and snaps; only the
    /// column turning up in its new place is eased in, as a secondary pane is.
    private func fadeSideIn() {
        guard let layer = sideHost?.layer else { return }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = 0.2
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(fade, forKey: "appear")
    }

    /// A display link holds its target: one still running would keep the list alive after its page.
    func tearDown() {
        displayLink?.invalidate()
        displayLink = nil
        probe?.detach()
    }

    /// Every frame lays the rows out for real, as a window resize does.
    private func startDisplayLink() {
        guard displayLink == nil else { return }
        let link = scrollView.displayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func step(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        if let motion = leadMotion {
            shownLeadHeight = motion.value(at: now) ?? motion.to
            if shownLeadHeight == motion.to { leadMotion = nil }
        }
        if leadMotion == nil {
            link.invalidate()
            displayLink = nil
        }
        // Rooms only: a growing lead moves the rows, and a new root view for the hero every frame made it stutter.
        makeRoomForAccessories()
    }

    private func columnWidth(in width: CGFloat) -> CGFloat {
        var column = width - input.insets.left - input.insets.right
        if let side = input.side, side.isBeside { column -= side.width + side.spacing }
        return max(column, 1)
    }

    private func makeRoomForAccessories() {
        let header = headerHeight
        let lead = shownLeadHeight
        let side = sideHeight

        layout.footerStandsForRows = input.footerStandsForRows
        var inset = input.insets
        inset.top += header + lead
        inset.left -= input.rowOutset
        inset.right -= input.rowOutset
        var minimumHeight: CGFloat = 0
        var extraBottom: CGFloat = 0
        if let column = input.side {
            if column.isBeside {
                inset.right += column.width + column.spacing
                minimumHeight = input.insets.top + header + side + input.insets.bottom
            } else {
                extraBottom = column.spacingBelow + side
            }
        }

        let insetChanged = !NSEdgeInsetsEqual(layout.sectionInset, inset)
        if insetChanged || layout.minimumHeight != minimumHeight || layout.extraBottom != extraBottom {
            layout.sectionInset = inset
            layout.minimumHeight = minimumHeight
            layout.extraBottom = extraBottom
            layout.invalidateLayout()
        }
        positionAccessories()
        reportTitle()
    }

    private func positionAccessories() {
        let clip = scrollView.contentView.bounds
        headerHost?.frame = NSRect(x: 0, y: 0, width: clip.width, height: headerHeight)
        leadHost?.frame = NSRect(x: input.insets.left, y: headerHeight + input.insets.top,
                                 width: columnWidth(in: clip.width), height: shownLeadHeight)
        guard let side = input.side, let sideHost else { return }

        let width = sideWidth(side, in: clip.width)
        guard side.isBeside else {
            settle(sideHost, at: NSRect(x: input.insets.left, y: layout.rowsBottom + side.spacingBelow,
                                        width: width, height: sideHeight))
            return
        }
        let rest = headerHeight + input.insets.top
        let x = clip.width - input.insets.right - width
        // Shorter than the window, it holds under the top edge; taller, it rides until its own end shows.
        let underTop = clip.minY + scrollView.contentInsets.top + side.topInset - rest
        let aboveBottom = clip.maxY - scrollView.contentInsets.bottom - side.bottomInset - sideHeight - rest
        let shift = side.pins ? min(underTop, aboveBottom) : 0
        guard shift > 0 else {
            settle(sideHost, at: NSRect(x: x, y: rest, width: width, height: sideHeight))
            fadeSide(under: 0)
            return
        }
        // Held by the scroll view itself: a frame set from here every scroll frame trails the
        // scrolling, which runs ahead of the main thread, and the column shivered.
        if sideHost.superview === collectionView {
            scrollView.addFloatingSubview(sideHost, for: .vertical)
        }
        guard let holder = sideHost.superview else { return }
        // Converted, not offset by hand: AppKit decides where the floating layer sits, the titlebar's style included.
        sideHost.frame = holder.convert(NSRect(x: x, y: rest + shift, width: width, height: sideHeight),
                                        from: collectionView)
        fadeSide(under: scrollView.contentInsets.top - (rest + shift - clip.minY))
    }

    // The floating layer sits above the toolbar's scroll edge effect, so a column riding under the bar hides itself.
    private func fadeSide(under covered: CGFloat) {
        guard let sideHost else { return }
        guard covered > 0, sideHeight > 0 else {
            if sideHost.layer?.mask != nil { sideHost.layer?.mask = nil }
            return
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sideEdge.frame = sideHost.bounds
        let clear = min(covered / sideHeight, 1)
        let whole = min((covered + 24) / sideHeight, 1)
        sideEdge.colors = [NSColor.clear.cgColor, NSColor.clear.cgColor, NSColor.black.cgColor, NSColor.black.cgColor]
        sideEdge.locations = [0, NSNumber(value: clear), NSNumber(value: whole), 1]
        sideEdge.startPoint = CGPoint(x: 0.5, y: sideHost.isFlipped ? 0 : 1)
        sideEdge.endPoint = CGPoint(x: 0.5, y: sideHost.isFlipped ? 1 : 0)
        CATransaction.commit()
        if sideHost.layer?.mask !== sideEdge { sideHost.layer?.mask = sideEdge }
    }

    private func settle(_ host: NSView, at frame: NSRect) {
        if host.superview !== collectionView { collectionView.addSubview(host) }
        host.frame = frame
    }

    private func height(of id: AnyHashable, width: CGFloat) -> CGFloat {
        // Asked once before the view has a frame; a card measured at no width is all line breaks.
        guard width > 100 else { return 1 }
        if abs(width - measuredWidth) > 0.5 {
            measuredWidth = width
            // A self-sized row reports only a change: dropped here, one that keeps its height stays at the estimate.
            if !input.selfSizing { heights.removeAll() }
            rowHeights.removeAll()
        }
        let key = input.heightKey(id)
        if let known = heights[key] { return known }
        if input.selfSizing { return input.estimatedHeight }
        guard let content = input.content(id) else { return 1 }
        prototype.rootView = AnyView(content.frame(width: width))
        let measured = prototype.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
        // Dropped at once: left in place, the measuring copy would start the card's own loading.
        prototype.rootView = AnyView(EmptyView())
        let height = max(measured.rounded(.up), 1)
        heights[key] = height
        return height
    }

    private var rowWidth: CGFloat {
        max(scrollView.contentView.bounds.width - layout.sectionInset.left - layout.sectionInset.right, 1)
    }

    /// One card's width in a grid, and how many share a row: the columns fill the row exactly.
    private var columns: (count: Int, width: CGFloat) {
        guard let grid = input.grid else { return (1, rowWidth) }
        let count = max(1, Int((rowWidth + grid.spacing) / (grid.minimum + grid.spacing)))
        let width = ((rowWidth - CGFloat(count - 1) * grid.spacing) / CGFloat(count)).rounded(.down)
        return (count, width)
    }

    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> NSSize {
        let columns = columns
        layout.columns = columns.count
        layout.columnStep = columns.width + (input.grid?.spacing ?? 0)
        let width = columns.width
        guard indexPath.item < input.ids.count, width > 100 else { return NSSize(width: width, height: 1) }
        if abs(width - measuredWidth) > 0.5 { rowHeights.removeAll() }
        // Filled from where it stops: a page added at the end measures its own rows and no others.
        while rowHeights.count <= indexPath.item {
            rowHeights.append(height(of: input.ids[rowHeights.count], width: width))
        }
        return NSSize(width: width, height: rowHeights[indexPath.item])
    }

    func collectionView(_ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout,
                        referenceSizeForFooterInSection section: Int) -> NSSize {
        NSSize(width: rowWidth, height: input.footerHeight)
    }

    func collectionView(_ collectionView: NSCollectionView, willDisplay item: NSCollectionViewItem,
                        forRepresentedObjectAt indexPath: IndexPath) {
        if let probe {
            let start = CACurrentMediaTime()
            item.view.layoutSubtreeIfNeeded()
            probe.displayed(ms: (CACurrentMediaTime() - start) * 1000)
        }
        prefetch(around: indexPath.item)
    }

    private func prefetch(around index: Int) {
        let forward = index >= lastDisplayed
        lastDisplayed = index
        let window = forward ? (index + 1)...(index + Self.prefetchWindow)
                             : (index - Self.prefetchWindow)...(index - 1)
        let ahead = window.clamped(to: 0...max(input.ids.count - 1, 0))
        guard !input.ids.isEmpty, ahead.lowerBound != index else { return }
        input.onPrefetch(Array(input.ids[ahead]))
    }
}

/// A flow layout whose document also holds what is not a row: the column beside them can be the
/// taller of the two, and under them it needs room past the last one.
private final class CardFlowLayout: NSCollectionViewFlowLayout {
    var minimumHeight: CGFloat = 0
    var extraBottom: CGFloat = 0
    // A skeleton takes the rows' own place; a flow layout puts a footer after the section's bottom inset.
    var footerStandsForRows = false
    /// Set by `prepare`, cleared once the accessories have been placed after it.
    var isFreshlyPrepared = false
    /// Cards to a row, and the distance from one column's edge to the next.
    var columns = 1
    var columnStep: CGFloat = 0

    // A flow layout spreads a short last row across the width; a grid keeps each card in its column.
    override func layoutAttributesForElements(in rect: NSRect) -> [NSCollectionViewLayoutAttributes] {
        super.layoutAttributesForElements(in: rect).map { attributes in
            if attributes.representedElementCategory == .supplementaryView { return placedUnderRows(attributes) }
            return columns > 1 ? placedInColumn(attributes) : attributes
        }
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> NSCollectionViewLayoutAttributes? {
        super.layoutAttributesForItem(at: indexPath).map { columns > 1 ? placedInColumn($0) : $0 }
    }

    override func layoutAttributesForSupplementaryView(ofKind elementKind: NSCollectionView.SupplementaryElementKind,
                                                       at indexPath: IndexPath) -> NSCollectionViewLayoutAttributes? {
        super.layoutAttributesForSupplementaryView(ofKind: elementKind, at: indexPath).map(placedUnderRows)
    }

    /// The footer spans the whole document by default, rail included, which put its loader off the rows' centre.
    private func placedUnderRows(_ attributes: NSCollectionViewLayoutAttributes) -> NSCollectionViewLayoutAttributes {
        guard let placed = attributes.copy() as? NSCollectionViewLayoutAttributes else { return attributes }
        placed.frame.origin.x = sectionInset.left
        placed.frame.size.width = max(collectionViewContentSize.width - sectionInset.left - sectionInset.right, 1)
        if footerStandsForRows { placed.frame.origin.y = sectionInset.top }
        return placed
    }

    private func placedInColumn(_ attributes: NSCollectionViewLayoutAttributes) -> NSCollectionViewLayoutAttributes {
        guard attributes.representedElementCategory == .item, let indexPath = attributes.indexPath,
              let placed = attributes.copy() as? NSCollectionViewLayoutAttributes else { return attributes }
        placed.frame.origin.x = sectionInset.left + CGFloat(indexPath.item % columns) * columnStep
        return placed
    }

    var rowsBottom: CGFloat { super.collectionViewContentSize.height - sectionInset.bottom }

    override func prepare() {
        super.prepare()
        isFreshlyPrepared = true
    }

    override var collectionViewContentSize: NSSize {
        var size = super.collectionViewContentSize
        size.height = max(size.height + extraBottom, minimumHeight)
        return size
    }

}

/// Places the header, the lead and the column once its own rows are laid out. From inside the
/// layout's `prepare` they were moved while AppKit was still laying the list out — reentrantly.
private final class CardCollectionView: NSCollectionView {
    var onLaidOut: () -> Void = {}

    override func layout() {
        super.layout()
        onLaidOut()
    }
}

/// A hero or a column reports its own height: it grows from state of its own — a description
/// opening — that the list never hears about, and it grows a frame at a time.
private struct SelfMeasured: View {
    let content: AnyView
    /// Nil for a row: its cell is already the width it is given.
    let width: CGFloat?
    let report: (CGFloat) -> Void

    var body: some View {
        content
            .frame(width: width, alignment: .topLeading)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded(.up) } action: { report($0) }
            // The host is a frame behind while the content grows, and a root taller than its host is
            // centred in it: without `minHeight: 0` the frame keeps the content's height, and the
            // column jumped up by half of what it had just gained.
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
    }
}

private final class CardCell: NSCollectionViewItem {
    private var host: ScrollAwareHostingView<AnyView>?

    override func loadView() { view = NSView() }

    func show(_ content: AnyView) {
        if let host {
            host.rootView = content
            return
        }
        let host = ScrollAwareHostingView(rootView: content)
        // The layout owns the size; a host negotiating its own re-measures the card on every pass.
        host.sizingOptions = []
        host.safeAreaRegions = []
        host.frame = view.bounds
        host.autoresizingMask = [.width, .height]
        view.addSubview(host)
        self.host = host
    }
}

private final class CardFooterView: NSView, NSCollectionViewElement {
    private var host: ScrollAwareHostingView<AnyView>?

    func show(_ content: AnyView) {
        if let host {
            host.rootView = content
            return
        }
        let host = ScrollAwareHostingView(rootView: content)
        host.sizingOptions = []
        host.safeAreaRegions = []
        host.frame = bounds
        host.autoresizingMask = [.width, .height]
        addSubview(host)
        self.host = host
    }
}

/// A list that is the whole page runs under the window's toolbar, as SwiftUI's own scroll views
/// do: the frame ignores the safe area and the overlap comes back as a content inset.
private final class TitlebarAwareScrollView: NSScrollView {
    var topBar: CGFloat = 0 {
        didSet { if oldValue != topBar { needsLayout = true } }
    }

    /// The system softens content only under bars it owns; a pinned bar of our own gets the same
    /// soft edge from a mask on the scroll view, which stays put while the document moves under it.
    private let edge = CAGradientLayer()

    override func layout() {
        super.layout()
        guard let window else { return }
        let titlebar = max(0, convert(bounds, to: nil).maxY - window.contentLayoutRect.maxY)
        fadeUnderBar(below: titlebar)
        let overlap = titlebar + topBar
        guard abs(contentInsets.top - overlap) > 0.5 else { return }
        let wasAtTop = contentView.bounds.minY <= -contentInsets.top + 0.5
        contentInsets.top = overlap
        if wasAtTop { scrollToTop() }
    }

    func scrollToTop() {
        contentView.scroll(to: NSPoint(x: 0, y: -contentInsets.top))
        reflectScrolledClipView(contentView)
    }

    private func fadeUnderBar(below titlebar: CGFloat) {
        guard topBar > 0, bounds.height > 0 else {
            if layer?.mask != nil { layer?.mask = nil }
            return
        }
        wantsLayer = true
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        edge.frame = bounds
        // Gone under the toolbar and the whole bar, fading back in over the first stretch below it.
        let clear = (titlebar + topBar) / bounds.height
        let whole = min((titlebar + topBar + 32) / bounds.height, 1)
        edge.colors = [NSColor.clear.cgColor, NSColor.clear.cgColor, NSColor.black.cgColor, NSColor.black.cgColor]
        edge.locations = [0, NSNumber(value: clear), NSNumber(value: whole), 1]
        // Layer coordinates run bottom-up while the page is laid out top-down.
        edge.startPoint = CGPoint(x: 0.5, y: isFlipped ? 0 : 1)
        edge.endPoint = CGPoint(x: 0.5, y: isFlipped ? 1 : 0)
        CATransaction.commit()
        if layer?.mask !== edge { layer?.mask = edge }
    }
}
