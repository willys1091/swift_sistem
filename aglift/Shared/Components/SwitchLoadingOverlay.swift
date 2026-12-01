import SwiftUI

enum SwitchLoadingOverlay {
    static func show(action: @escaping () async -> Void, minDuration: Double = 0.65) async {
        let entry = AppOverlay.shared.insert { SkeletonScreen() }
        async let work: Void = action()
        async let wait: Void = { try? await Task.sleep(for: .seconds(minDuration)) }()
        _ = await (work, wait)
        entry.remove()
    }
}

private struct SkeletonScreen: View {
    @Environment(\.screenPadding) private var screenPadding
    @State private var visible = false

    var body: some View {
        SkeletonShimmer {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Bone(height: 20, width: 20, radius: 10)
                    Spacer().frame(width: 10)
                    Bone(height: 16, width: 110, radius: 8)
                    Spacer()
                    Bone(height: 34, width: 34, radius: 17)
                }
                .padding(EdgeInsets(top: screenPadding.top + 10, leading: 16, bottom: 12, trailing: 16))
                .background(Color(hex: 0xFFE9E9F2))

                VStack(alignment: .leading, spacing: 0) {
                    Bone(height: 116, radius: 20)
                    Spacer().frame(height: 22)
                    Bone(height: 13, width: 96, radius: 6)
                    Spacer().frame(height: 12)
                    HStack(spacing: 12) {
                        Bone(height: 90, radius: 14)
                        Bone(height: 90, radius: 14)
                    }
                    Spacer().frame(height: 22)
                    Bone(height: 13, width: 120, radius: 6)
                    Spacer().frame(height: 12)
                    SkeletonCard()
                    Spacer().frame(height: 10)
                    SkeletonCard()
                    Spacer().frame(height: 10)
                    SkeletonCard()
                }
                .padding(EdgeInsets(top: 20, leading: 16, bottom: 0, trailing: 16))
                .frame(maxHeight: .infinity, alignment: .top)
                .clipped()

                Bone(height: 68, radius: 34)
                    .padding(EdgeInsets(top: 8, leading: 20, bottom: screenPadding.bottom + 4, trailing: 20))
            }
        }
        .background(Color(hex: 0xFFF1F1F7))
        .ignoresSafeArea()
        .opacity(visible ? 1 : 0)
        .onAppear {
            withAnimation(.flutterEaseOut(0.2)) { visible = true }
        }
    }
}

private struct SkeletonCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Bone(height: 20, width: 56, radius: 6)
                Spacer()
                Bone(height: 20, width: 48, radius: 6)
            }
            Spacer().frame(height: 10)
            Bone(height: 13, radius: 6)
            Spacer().frame(height: 6)
            Bone(height: 13, width: 150, radius: 6)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xFFE8E8F2)))
    }
}

private struct Bone: View {
    @Environment(\.shimmerPhase) private var phase
    let height: CGFloat
    var width: CGFloat? = nil
    let radius: CGFloat

    var body: some View {
        ShimmerGradient(t: phase ?? 0, colors: [Color(hex: 0xFFDFDFEC), Color(hex: 0xFFF2F2FA), Color(hex: 0xFFDFDFEC)])
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}
