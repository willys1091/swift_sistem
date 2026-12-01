import SwiftUI

struct AppWallpaper: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let glass = AppGlass.of(colorScheme)
        Rectangle()
            .fill(glass.page)
            .overlay(
                Image(glass.wallpaperAsset)
                    .resizable()
                    .scaledToFill()
            )
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

extension View {
    func appWallpaper() -> some View {
        background(AppWallpaper())
    }
}
