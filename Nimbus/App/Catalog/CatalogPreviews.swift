#if DEBUG
import SwiftUI

private func catalogPreview(_ page: CatalogPage, _ variant: CatalogVariant = .data) -> some View {
    CatalogArt.prepare()
    let state = CatalogState()
    state.page = page
    state.variant = variant
    return CatalogView(state: state).frame(width: 1440, height: 940)
}

#Preview("Catalog — Colors") { catalogPreview(.foundation(.colors)) }
#Preview("Catalog — Typography") { catalogPreview(.foundation(.typography)) }
#Preview("Catalog — Glass") { catalogPreview(.foundation(.glass)) }
#Preview("Catalog — Controls") { catalogPreview(.component(.controls)) }
#Preview("Catalog — Artwork") { catalogPreview(.component(.artwork)) }
#Preview("Catalog — Rows") { catalogPreview(.component(.rows)) }
#Preview("Catalog — Player") { catalogPreview(.component(.player)) }
#Preview("Catalog — Home") { catalogPreview(.screen(.home)) }
#Preview("Catalog — Track") { catalogPreview(.screen(.track)) }
#Preview("Catalog — Artist") { catalogPreview(.screen(.artist)) }
#Preview("Catalog — Window") { catalogPreview(.screen(.window)) }
#Preview("Catalog — Full player") { catalogPreview(.screen(.fullPlayer)) }
#Preview("Catalog — Likes empty") { catalogPreview(.screen(.likes), .empty) }
#Preview("Catalog — Feed failure") { catalogPreview(.screen(.feed), .failure) }
#Preview("Catalog — Home loading") { catalogPreview(.screen(.home), .loading) }
#endif
#if DEBUG
private func screenPreview(_ screen: CatalogPage.Screen) -> some View {
    CatalogArt.prepare()
    let state = CatalogState()
    return CatalogScreenHost(state: state, screen: screen)
        .environment(\.navigator, Navigator { _ in })
        .environment(state.models.data.library)
        .tint(.scOrange)
        .frame(width: 1200, height: 900)
}

#Preview("Screen — Artist") { screenPreview(.artist) }
#endif
