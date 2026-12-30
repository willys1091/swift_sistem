import SwiftUI

struct TaskSectionLabel: View {
    let label: String
    let isDark: Bool

    var body: some View {
        Text(label)
            .style(TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: .w700,
                color: isDark ? Colors.white70 : AppColors.textSecondary,
                letterSpacing: 0.3
            ))
    }
}

struct TaskDetailBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color
    let icon: IconData

    var body: some View {
        let ink = AppGlass.of(colorScheme).chipInk(color)
        HStack(alignment: .center, spacing: 0) {
            Icon(icon, size: 12, color: ink)
            Spacer().frame(width: 4)
            TaskConstrainedBox(maxWidth: 200) {
                Text(label)
                    .style(TextStyle(fontSize: AppFontSize.small, fontWeight: .w600, color: ink))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(.horizontal, 10)
        .padding(1)
        .frame(height: 30)
        .background(Capsule().fill(color.withValues(alpha: 0.1)))
        .overlay(Capsule().strokeBorder(color.withValues(alpha: 0.25), lineWidth: 1))
    }
}

struct TaskInfoRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: IconData
    let label: String
    let value: String
    let isDark: Bool
    var valueColor: Color? = nil
    var trailing: AnyView? = nil
    var onTap: (() -> Void)? = nil

    var body: some View {
        if let onTap {
            InkWell(radius: 14, onTap: onTap) {
                content
            }
        } else {
            content
        }
    }

    private var content: some View {
        HStack(alignment: .center, spacing: 0) {
            // Tema gelap: biru aksen yang dicerahkan, tanpa alpha (dengan alpha 0,7 ikon nyaris hilang di atas kartu gelap).
            Icon(icon, size: 18, color: isDark ? AppGlass.of(colorScheme).accentInk(AppColors.primary) : AppColors.primary.withValues(alpha: 0.7))
            Spacer().frame(width: 12)
            Text(label)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                .fixedSize(horizontal: true, vertical: false)
            Spacer().frame(width: 12)
            Text(value)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: .w600,
                    color: valueColor.map { AppGlass.of(colorScheme).textInk($0) } ?? (isDark ? Color.white : AppColors.textPrimary)
                ))
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .trailing)
            if let trailing {
                Spacer().frame(width: 8)
                trailing
            }
            if onTap != nil {
                Spacer().frame(width: 4)
                Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: isDark ? Color.white.withValues(alpha: 0.3) : AppColors.textDisabled
                )
            }
        }
        .padding(.symmetric(horizontal: 14, vertical: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TaskOverdueBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(L10n.sectionOverdue)
            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(AppColors.error)))
            .padding(.symmetric(horizontal: 6, vertical: 2))
            .background(RoundedRectangle(cornerRadius: 6).fill(AppColors.error.withValues(alpha: 0.1)))
    }
}

struct TaskTodayBadge: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(L10n.dueToday)
            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(Color(hex: 0xFFF57C00))))
            .padding(.symmetric(horizontal: 6, vertical: 2))
            .background(RoundedRectangle(cornerRadius: 6).fill(AppColors.warning.withValues(alpha: 0.1)))
    }
}

struct TaskStatusBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let color: Color

    var body: some View {
        Text(label)
            .style(TextStyle(fontSize: AppFontSize.micro, fontWeight: .w700, color: AppGlass.of(colorScheme).chipInk(color)))
            .padding(.symmetric(horizontal: 6 + 1, vertical: 2 + 1))
            .background(RoundedRectangle(cornerRadius: 6).fill(color.withValues(alpha: 0.1)))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(color.withValues(alpha: 0.3), lineWidth: 1))
    }
}

struct TaskMemberTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let member: TaskMemberModel
    let isDark: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            TaskMemberAvatar(member: member, size: 40)
            Spacer().frame(width: 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(member.name)
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: .w600,
                        color: isDark ? Color.white : AppColors.textPrimary
                    ))
                if let email = member.email, !email.isEmpty {
                    Spacer().frame(height: 2)
                    Text(email)
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(colorScheme).ink2))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.symmetric(horizontal: 14, vertical: 10))
    }
}

struct TaskMemberAvatar: View {
    let member: TaskMemberModel
    let size: CGFloat

    private var initials: some View {
        Text(member.name.isEmpty ? "?" : member.name[0].uppercased())
            .style(TextStyle(fontSize: size * 0.38, fontWeight: .w700, color: Color.white))
            .frame(width: size, height: size)
            .background(
                Circle().fill(
                    LinearGradient(
                        colors: [AppColors.primaryLight, AppColors.primaryDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
    }

    var body: some View {
        let hasAvatar = member.avatar != nil && !(member.avatar ?? "").isEmpty
        if hasAvatar {
            CachedNetworkImage(
                imageUrl: member.avatar ?? "",
                contentMode: .fill,
                placeholder: { initials },
                errorWidget: { initials }
            )
            .frame(width: size, height: size)
            .clipShape(Circle())
        } else {
            initials
        }
    }
}

struct TaskAvatar: View {
    let name: String
    let size: CGFloat

    var body: some View {
        Text(name.isEmpty ? "?" : name[0].uppercased())
            .style(TextStyle(fontSize: size * 0.4, fontWeight: .w700, color: Color.white))
            .frame(width: size, height: size)
            .background(
                Circle().fill(
                    LinearGradient(
                        colors: [AppColors.primaryLight, AppColors.primaryDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
    }
}

private struct TaskConstrainedBox: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
        return CGSize(width: min(size.width, maxWidth), height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        subview.place(
            at: CGPoint(x: bounds.minX, y: bounds.midY),
            anchor: .leading,
            proposal: ProposedViewSize(width: bounds.width, height: nil)
        )
    }
}
