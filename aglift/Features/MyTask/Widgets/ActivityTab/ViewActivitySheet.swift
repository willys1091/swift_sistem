import SwiftUI

struct ViewActivitySheet: View {
    let item: ActivityItem
    let isDark: Bool
    let taskId: Int
    let provider: MyTaskViewModel
    let onEdit: () -> Void
    let canEdit: Bool
    let canReact: Bool

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.screenPadding) private var screenPadding
    @Environment(\.screenSize) private var screenSize

    @State private var likeCount: Int
    @State private var dislikeCount: Int
    @State private var userReaction: String?
    @State private var reacting = false

    init(
        item: ActivityItem,
        isDark: Bool,
        taskId: Int,
        provider: MyTaskViewModel,
        onEdit: @escaping () -> Void,
        canEdit: Bool,
        canReact: Bool
    ) {
        self.item = item
        self.isDark = isDark
        self.taskId = taskId
        self.provider = provider
        self.onEdit = onEdit
        self.canEdit = canEdit
        self.canReact = canReact
        _likeCount = State(initialValue: item.likeCount)
        _dislikeCount = State(initialValue: item.dislikeCount)
        _userReaction = State(initialValue: item.userReaction)
    }

    private func showReactors(_ emojiName: String) {
        let count = emojiName == "thumbs-up" ? likeCount : dislikeCount
        let isDark = self.isDark
        let taskId = self.taskId
        let commentId = item.id
        let provider = self.provider
        Task {
            await Presenter.showModalBottomSheet(backgroundColor: .clear, topRadius: 20) {
                ActivityReactionUsersSheet(
                    emojiName: emojiName,
                    count: count,
                    isDark: isDark,
                    taskId: taskId,
                    commentId: commentId,
                    provider: provider
                )
            }
        }
    }

    private func onReact(_ emojiName: String) async {
        if reacting { return }
        reacting = true

        let ok = await provider.reactToComment(taskId, item.id, emojiName)

        if ok {
            var updated: TaskCommentModel?
            for c in provider.comments {
                if c.id == item.id {
                    updated = c
                    break
                }
            }
            if let updated {
                likeCount = updated.likeCount
                dislikeCount = updated.dislikeCount
                userReaction = updated.userReaction
            }
        } else if modal?.isShown ?? true {
            ScaffoldMessenger.shared.showSnackBar(SnackBar(
                backgroundColor: AppColors.errorStrong,
                behavior: .floating,
                margin: EdgeInsets(top: 5, leading: 15, bottom: 10, trailing: 15), // luar-skala: margin bawaan SnackBar mengambang Material
                radius: 4
            ) {
                Text(provider.actionError ?? L10n.generalError).style(nil)
            })
        }
        reacting = false
    }

    private func editTapped() {
        guard let modal else {
            onEdit()
            return
        }
        let previous = modal.onClosed
        let onEdit = self.onEdit
        modal.onClosed = {
            previous?()
            onEdit()
        }
        modal.pop()
    }

    var body: some View {
        let indicatorColor = item.isComment ? AppColors.primary : AppColors.teal
        let sheetBg = AppGlass.of(colorScheme).sheet

        let timestamp = item.createdAt != nil
            ? AppDateFormatter.fromDateTime(item.createdAt!)
            : "—"
        let editedAt: String? = item.isEdited && item.updatedAt != nil
            ? AppDateFormatter.fromDateTime(item.updatedAt!)
            : nil

        let typeLabel = item.isComment ? L10n.taskComments : L10n.taskNotes

        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: 2)
                .fill(isDark ? Color.white.withValues(alpha: 0.15) : Color.black.withValues(alpha: 0.10))
                .frame(width: 36, height: 4)
                .padding(.only(bottom: 16))
                .frame(maxWidth: .infinity, alignment: .center)

            HStack(alignment: .center, spacing: 0) {
                TaskAvatar(name: item.userName ?? "?", size: 40)
                Spacer().frame(width: 10)
                VStack(alignment: .leading, spacing: 0) {
                    Text(typeLabel)
                        .style(TextStyle(
                            fontSize: AppFontSize.micro,
                            fontWeight: .w700,
                            color: indicatorColor
                        ))
                        .padding(.symmetric(horizontal: 6, vertical: 2))
                        .background(
                            RoundedRectangle(cornerRadius: 4)
                                .fill(indicatorColor.withValues(alpha: 0.1))
                        )
                    Spacer().frame(height: 2)
                    Text(item.userName ?? L10n.defaultUserName)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: .w600,
                            color: isDark ? Colors.white : AppColors.textPrimary
                        ))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer().frame(height: 2)
                    Text(timestamp)
                        .style(TextStyle(
                            fontSize: AppFontSize.caption,
                            color: AppColors.textDisabled
                        ))
                    if let editedAt {
                        Text(L10n.activityEditedAt(editedAt))
                            .style(TextStyle(
                                fontSize: AppFontSize.caption,
                                color: isDark ? Colors.white38 : AppColors.textDisabled,
                                italic: true
                            ))
                            .padding(.only(top: 2))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if canEdit {
                    InkWell(radius: 8, onTap: editTapped) {
                        HStack(alignment: .center, spacing: 0) {
                            Icon(Icons.edit_rounded, size: 14, color: AppGlass.of(colorScheme).chipInk(AppColors.primary))
                            Spacer().frame(width: 4)
                            Text(L10n.subTaskActionEdit)
                                .style(TextStyle(
                                    fontSize: AppFontSize.small,
                                    fontWeight: .w600,
                                    color: AppGlass.of(colorScheme).chipInk(AppColors.primary)
                                ))
                        }
                        .padding(.symmetric(horizontal: 12, vertical: 6))
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(AppColors.primary.withValues(alpha: 0.10))
                        )
                    }
                }
            }

            Spacer().frame(height: 14)
            FDivider(
                height: 1,
                color: isDark ? Color.white.withValues(alpha: 0.08) : Color.black.withValues(alpha: 0.07)
            )
            Spacer().frame(height: 14)

            ViewActivityMaxHeightBox(maxHeight: screenSize.height * 0.45) {
                ScrollView {
                    Text(htmlToPlainText(item.content))
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            color: isDark ? Color.white.withValues(alpha: 0.85) : AppColors.textPrimary,
                            height: 1.6
                        ))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if item.isComment && canReact {
                Spacer().frame(height: 16)
                FDivider(
                    height: 1,
                    color: isDark ? Color.white.withValues(alpha: 0.06) : Color.black.withValues(alpha: 0.05)
                )
                Spacer().frame(height: 12)
                HStack(alignment: .center, spacing: 0) {
                    ActivityReactionButton(
                        icon: userReaction == "thumbs-up"
                            ? Icons.thumb_up_alt_rounded
                            : Icons.thumb_up_alt_outlined,
                        label: L10n.reactionLike,
                        count: likeCount,
                        active: userReaction == "thumbs-up",
                        color: AppColors.primary,
                        isDark: isDark,
                        loading: reacting,
                        onTap: { Task { await onReact("thumbs-up") } },
                        onTapCount: likeCount > 0
                            ? { showReactors("thumbs-up") }
                            : nil
                    )
                    .frame(maxWidth: .infinity)
                    Spacer().frame(width: 10)
                    ActivityReactionButton(
                        icon: userReaction == "thumbs-down"
                            ? Icons.thumb_down_alt_rounded
                            : Icons.thumb_down_alt_outlined,
                        label: L10n.reactionDislike,
                        count: dislikeCount,
                        active: userReaction == "thumbs-down",
                        color: AppColors.error,
                        isDark: isDark,
                        loading: reacting,
                        onTap: { Task { await onReact("thumbs-down") } },
                        onTapCount: dislikeCount > 0
                            ? { showReactors("thumbs-down") }
                            : nil
                    )
                    .frame(maxWidth: .infinity)
                }
            }

            Spacer().frame(height: screenPadding.bottom)
        }
        .padding(.fromLTRB(16, 12, 16, 32))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)
                .fill(sheetBg)
        )
    }
}

private struct ViewActivityMaxHeightBox: Layout {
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
