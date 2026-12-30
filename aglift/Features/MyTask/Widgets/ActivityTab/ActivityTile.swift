import SwiftUI

struct ActivityPill: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let selected: Bool
    let onTap: () -> Void
    var count: Int? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            Text(label)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w600,
                    color: selected ? Colors.white : AppGlass.of(colorScheme).accentInk(AppColors.primary)
                ))
            if let count {
                Spacer().frame(width: 4)
                Text("\(count)")
                    .style(TextStyle(
                        fontSize: AppFontSize.micro,
                        fontWeight: .w700,
                        color: selected ? Colors.white : AppGlass.of(colorScheme).accentInk(AppColors.primary)
                    ))
                    .padding(.symmetric(horizontal: 4, vertical: 1))
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(selected
                                ? Color.white.withValues(alpha: 0.25)
                                : AppColors.primary.withValues(alpha: 0.15))
                    )
            }
        }
        .padding(.symmetric(horizontal: 12, vertical: 4))
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(selected
                    ? AppColors.primary
                    : AppColors.primary.withValues(alpha: 0.08))
                .animation(.linear(duration: 0.18), value: selected)
        )
        .padding(.symmetric(vertical: 8))
        .contentShape(Rectangle())
        .pressable { onTap() }
    }
}

struct ActivityTile: View {
    let item: ActivityItem
    let isDark: Bool

    private static func timestamp(_ dt: DateTime?) -> String {
        guard let dt else { return "" }
        let now = DateTime.now()
        let sameDay = dt.year == now.year && dt.month == now.month && dt.day == now.day
        if sameDay { return AppDateFormatter.relativeFromDateTime(dt) }
        let tag = AppDateFormatter.localeTag
        return DateFormat(tag == "id_ID" ? "HH.mm" : "HH:mm", tag).format(dt)
    }

    var body: some View {
        let indicatorColor = item.isComment ? AppColors.primary : AppColors.teal

        HStack(alignment: .top, spacing: 0) {
            TaskAvatar(name: item.userName ?? "?", size: 32)
            Spacer().frame(width: 10)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 0) {
                    HStack(alignment: .center, spacing: 0) {
                        Text(item.userName ?? L10n.defaultUserName)
                            .style(TextStyle(
                                fontSize: AppFontSize.body,
                                fontWeight: .w600,
                                color: isDark ? Colors.white : AppColors.textPrimary
                            ))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer().frame(width: 6)
                        Text(item.isComment ? L10n.taskComments : L10n.taskNotes)
                            .style(TextStyle(
                                fontSize: AppFontSize.micro,
                                fontWeight: .w700,
                                color: AppGlass.of(isDark ? .dark : .light).chipInk(indicatorColor)
                            ))
                            .padding(.symmetric(horizontal: 6, vertical: 2))
                            .background(
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(indicatorColor.withValues(alpha: 0.1))
                            )
                            .fixedSize()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if item.isEdited {
                        Text(L10n.activityEditedAt(AppDateFormatter.relativeFromDateTime(item.updatedAt)))
                            .style(TextStyle(
                                fontSize: AppFontSize.caption,
                                color: isDark ? Colors.white38 : AppGlass.of(isDark ? .dark : .light).ink2,
                                italic: true
                            ))
                            .fixedSize()
                    } else {
                        Text(Self.timestamp(item.createdAt))
                            .style(TextStyle(fontSize: AppFontSize.caption, color: AppGlass.of(isDark ? .dark : .light).ink2))
                            .fixedSize()
                    }
                }
                Spacer().frame(height: 4)
                HtmlText(item.content, style: TextStyle(
                        fontSize: AppFontSize.body,
                        color: isDark ? Color.white.withValues(alpha: 0.8) : AppColors.textPrimary,
                        height: 1.5
                    ), linkColor: isDark ? AppColors.primaryLight : AppColors.primary, maxLines: 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if item.isComment && (item.likeCount > 0 || item.dislikeCount > 0) {
                    Spacer().frame(height: 6)
                    HStack(alignment: .center, spacing: 0) {
                        ActivityReactionCount(
                            icon: Icons.thumb_up_alt_rounded,
                            count: item.likeCount,
                            active: item.userReaction == "thumbs-up",
                            color: AppColors.primary,
                            isDark: isDark
                        )
                        Spacer().frame(width: 8)
                        ActivityReactionCount(
                            icon: Icons.thumb_down_alt_rounded,
                            count: item.dislikeCount,
                            active: item.userReaction == "thumbs-down",
                            color: AppColors.error,
                            isDark: isDark
                        )
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.fromLTRB(10, 10, 10, 10))
        .padding(.leading, 3) // luar-skala: ruang strip kiri 3 px (Flutter: Container(width: 3))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .leading) {
            Rectangle()
                .fill(indicatorColor)
                .frame(width: 3)
        }
    }
}
