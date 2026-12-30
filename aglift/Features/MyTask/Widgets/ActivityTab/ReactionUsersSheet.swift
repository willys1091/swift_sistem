import SwiftUI

struct ActivityReactionUsersSheet: View {
    let emojiName: String
    let count: Int
    let isDark: Bool
    let taskId: Int
    let commentId: Int
    let provider: MyTaskViewModel

    @Environment(\.screenPadding) private var screenPadding
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenSize) private var screenSize

    @State private var loading = true
    @State private var error = false
    @State private var users: [String] = []

    private func fetch() async {
        loading = true
        error = false
        let result = await provider.fetchCommentReactions(taskId, commentId)
        loading = false
        if let result {
            users = emojiName == "thumbs-up"
                ? result["likeUsers"] ?? []
                : result["dislikeUsers"] ?? []
            error = false
        } else {
            error = true
        }
    }

    var body: some View {
        let isLike = emojiName == "thumbs-up"
        let color = isLike ? AppColors.primary : AppColors.error
        let icon = isLike ? Icons.thumb_up_alt_rounded : Icons.thumb_down_alt_rounded
        let sheetBg = AppGlass.of(colorScheme).sheet
        let count = loading ? self.count : users.count

        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: 2)
                .fill(isDark ? Color.white.withValues(alpha: 0.15) : Color.black.withValues(alpha: 0.10))
                .frame(width: 36, height: 4)
                .padding(.only(bottom: 16))
                .frame(maxWidth: .infinity, alignment: .center)

            HStack(alignment: .center, spacing: 0) {
                Icon(icon, size: 16, color: color)
                    .padding(.all(6))
                    .background(Circle().fill(color.withValues(alpha: 0.10)))
                Spacer().frame(width: 10)
                Text(isLike ? L10n.reactionLikedByCount(count) : L10n.reactionDislikedByCount(count))
                    .style(TextStyle(
                        fontSize: AppFontSize.title,
                        fontWeight: .w700,
                        color: isDark ? Colors.white : AppColors.textPrimary
                    ))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer().frame(height: 12)
            FDivider(
                height: 1,
                color: isDark ? Color.white.withValues(alpha: 0.08) : Color.black.withValues(alpha: 0.07)
            )
            Spacer().frame(height: 8)

            if loading {
                CircularProgressIndicator(color: color, strokeWidth: 2)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.symmetric(vertical: 24))
            } else if error {
                Text(L10n.reactionLoadFailed)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark ? Color.white.withValues(alpha: 0.4) : AppGlass.of(colorScheme).ink2,
                        decoration: .underline
                    ))
                    .multilineTextAlignment(.center)
                    .contentShape(Rectangle())
                    .pressable { Task { await fetch() } }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.symmetric(vertical: 24))
            } else if users.isEmpty {
                Text(L10n.reactionNoReactions)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark ? Color.white.withValues(alpha: 0.4) : AppGlass.of(colorScheme).ink2
                    ))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.symmetric(vertical: 24))
            } else {
                ReactionUsersMaxHeightBox(maxHeight: screenSize.height * 0.40) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(users.enumerated()), id: \.offset) { i, name in
                                if i > 0 {
                                    FDivider(
                                        height: 1,
                                        color: isDark ? Color.white.withValues(alpha: 0.05) : Color.black.withValues(alpha: 0.05)
                                    )
                                }
                                HStack(alignment: .center, spacing: 0) {
                                    TaskAvatar(name: name, size: 36)
                                    Spacer().frame(width: 12)
                                    Text(name)
                                        .style(TextStyle(
                                            fontSize: AppFontSize.body,
                                            fontWeight: .w500,
                                            color: isDark ? Color.white.withValues(alpha: 0.9) : AppColors.textPrimary
                                        ))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.symmetric(vertical: 10))
                            }
                        }
                        .padding(.only(bottom: screenPadding.bottom))
                    }
                }
            }
        }
        .padding(.fromLTRB(16, 12, 16, 16 + screenPadding.bottom))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)
                .fill(sheetBg)
        )
        .task { await fetch() }
    }
}

private struct ReactionUsersMaxHeightBox: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let size = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? size.width, height: min(size.height, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        subview.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}
