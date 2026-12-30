import SwiftUI

struct UpdateRequiredScreen: View {
    let payload: AppVersionPayload
    let currentVersion: String

    private static let navy = Color(hex: 0xFF00284F)

    private func openStore() async {
        let url = payload.storeUrl
        if url.isEmpty { return }
        let message = L10n.appVersionOpenStoreFailed
        var ok = false
        if let uri = URL(string: url) {
            ok = await UrlHelper.launchUrl(uri)
        }
        if !ok {
            CustomSnackbar.show(message: message, type: .error)
        }
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    Icon(Icons.system_update_rounded, size: 56, color: Self.navy)
                        .frame(width: 110, height: 110)
                        .background(
                            Circle()
                                .fill(Color.white)
                                .shadowLayers(Circle(), [
                                    BoxShadow(color: Color(.sRGB, red: 0, green: 8 / 255, blue: 20 / 255, opacity: 0.42), blurRadius: 28, offset: .offset(0, 10)),
                                    BoxShadow(color: Color(.sRGB, red: 1, green: 1, blue: 1, opacity: 0.18), spreadRadius: 1),
                                ])
                        )
                    Spacer().frame(height: 28)
                    Text(L10n.appVersionUpdateRequiredTitle)
                        .style(TextStyle.googleFont(fontSize: AppFontSize.display, fontWeight: .w700, color: .white))
                        .multilineTextAlignment(.center)
                    Spacer().frame(height: 12)
                    Text(payload.notes.isEmpty ? L10n.appVersionOutdatedMessage : payload.notes)
                        .style(TextStyle.googleFont(fontSize: AppFontSize.body, color: Color.white.withValues(alpha: 0.85), height: 1.5))
                        .multilineTextAlignment(.center)
                    Spacer().frame(height: 8)
                    Text(L10n.appVersionVersionInfo(currentVersion, payload.latestVersion))
                        .style(TextStyle.googleFont(fontSize: AppFontSize.small, color: Color(.sRGB, red: 184 / 255, green: 210 / 255, blue: 236 / 255, opacity: 0.78)))
                        .multilineTextAlignment(.center)
                    Spacer().frame(height: 36)
                    ElevatedButtonView(
                        backgroundColor: .white,
                        foregroundColor: Self.navy,
                        minHeight: 52,
                        radius: 12,
                        padding: EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 24),
                        elevation: 0,
                        onPressed: { Task { await openStore() } }
                    ) {
                        HStack(spacing: 8) {
                            Icon(Icons.download_rounded)
                            Text(L10n.appVersionUpdateNowButton)
                                .style(TextStyle.elevatedButton.copyWith(fontSize: AppFontSize.title, color: Self.navy))
                        }
                    }
                }
                .frame(maxWidth: 440)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
                .padding(.horizontal, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .background {
            ZStack {
                Self.navy
                LinearGradient(
                    stops: [
                        .init(color: Color(.sRGB, red: 0, green: 58 / 255, blue: 110 / 255, opacity: 0.95), location: 0),
                        .init(color: Color(.sRGB, red: 0, green: 40 / 255, blue: 79 / 255, opacity: 0), location: 0.46),
                        .init(color: Color(.sRGB, red: 0, green: 15 / 255, blue: 33 / 255, opacity: 0.9), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea()
        }
        .statusBarStyle(.lightContent)
        .popGestureDisabled()
    }
}
