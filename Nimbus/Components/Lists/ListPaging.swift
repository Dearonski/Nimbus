import SwiftUI

/// What a list shows under its last row, and what it asks for when the rows run out.
struct ListPaging {
    var isLoading = false
    var error: String?
    var loadMore: (() async -> Void)?
    /// False until a first page has come: an empty list is already at its end, and paging it then
    /// started the first page behind its owner's back.
    var canPage = false
    var padding: CGFloat = 12
    private var placeholder: ListPlaceholder?

    init(_ source: some PagedSource, padding: CGFloat = 12) {
        isLoading = source.isLoading
        error = source.nextPageError
        self.padding = padding
        canPage = source.hasLoaded
        loadMore = { await source.loadMore() }
    }

    /// A load with nothing to page, like a set resolving its tracks.
    init(isLoading: Bool, padding: CGFloat = 12) {
        self.isLoading = isLoading
        self.padding = padding
    }

    // Only for a first load: a list with rows keeps them and shows the small loader under the last one.
    func standingIn(_ placeholder: ListPlaceholder, while isFirstLoad: Bool) -> ListPaging {
        var paging = self
        paging.placeholder = isFirstLoad ? placeholder : nil
        return paging
    }

    var standsForRows: Bool { placeholder != nil }

    var height: CGFloat {
        if let placeholder { return placeholder.height }
        return isLoading || (error != nil && loadMore != nil) ? FeedFooter.height(padding: padding) : 0
    }

    @ViewBuilder
    var footer: some View {
        if let placeholder {
            placeholder.view.frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        } else {
            FeedFooter(isLoading: isLoading, padding: padding, error: error, retry: loadMore)
        }
    }
}

// What stands where the first rows will: the list needs its height up front, as it does for any footer.
struct ListPlaceholder {
    let height: CGFloat
    let view: AnyView

    init(height: CGFloat, @ViewBuilder view: () -> some View) {
        self.height = height
        self.view = AnyView(view())
    }
}
