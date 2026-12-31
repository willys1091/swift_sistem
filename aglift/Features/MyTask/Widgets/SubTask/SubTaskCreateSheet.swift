import SwiftUI
import UIKit

struct SubTaskCreateSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.viewInsetsBottom) private var viewInsetsBottom
    @Environment(\.safeBottom) private var safeBottom
    @Environment(MyTaskViewModel.self) private var provider
    @FocusState private var descFocused: Bool
    @Environment(\.modal) private var modal
    let taskId: Int
    let isDark: Bool
    var reffId: Int? = nil
    let usersFuture: Task<[TaskMemberModel], Never>

    @State private var titleText = ""
    @State private var descText = ""
    @State private var members: [TaskMemberModel] = []
    @State private var pendingFiles: [(path: String, name: String)] = []
    @State private var search = ""
    @State private var startDate: DateTime?
    @State private var dueDate: DateTime?
    @State private var isBusy = false
    @State private var users: [TaskMemberModel]?
    @State private var keyboard = SubTaskKeyboardTracker.shared

    private static let dateFmt = DateFormat("yyyy-MM-dd")
    private static var displayFmt: DateFormat { DateFormat("d MMM yyyy", AppDateFormatter.localeTag) }

    private var mounted: Bool { modal?.isShown ?? true }

    private func pickDate(_ isStart: Bool) async {
        let now = DateTime.now()
        let initial = isStart ? (startDate ?? now) : (dueDate ?? (startDate ?? now))
        let first = isStart ? now : (startDate ?? now)
        let picked = await subTaskShowDatePicker(
            initialDate: initial.isBefore(first) ? first : initial,
            firstDate: DateTime(now.year - 1),
            lastDate: DateTime(now.year + 5)
        )
        if let picked {
            if isStart {
                startDate = picked
                if let due = dueDate, due.isBefore(picked) { dueDate = nil }
            } else {
                dueDate = picked
            }
        }
    }

    private func pickAttachment(_ type: FileType) async {
        let result = await FilePicker.pickFiles(type: type, allowMultiple: true)
        guard let result, !result.isEmpty else { return }
        let picked = result.map { (path: $0.path, name: $0.name) }
        if picked.isEmpty || !mounted { return }
        pendingFiles.append(contentsOf: picked)
    }

    private func doCreate() async {
        let title = titleText.trimmed
        if title.isEmpty || members.isEmpty || isBusy { return }
        let desc = descText.trimmed

        let provider = provider
        let modal = modal
        let taskId = taskId
        let reffId = reffId
        let startDate = startDate
        let dueDate = dueDate
        let assignedTo = members.map { $0.id }

        if pendingFiles.isEmpty {
            modal?.pop()
            Task {
                let newId = await provider.createSubTask(
                    taskId,
                    title: title,
                    description: desc.isEmpty ? nil : desc,
                    startDate: startDate != nil ? Self.dateFmt.format(startDate!) : nil,
                    dueDate: dueDate != nil ? Self.dateFmt.format(dueDate!) : nil,
                    reffId: reffId,
                    assignedTo: assignedTo
                )
                if newId == nil { subTaskShowError(provider, L10n.generalError) }
            }
            return
        }

        isBusy = true

        let newId = await provider.createSubTask(
            taskId,
            title: title,
            description: desc.isEmpty ? nil : desc,
            startDate: startDate != nil ? Self.dateFmt.format(startDate!) : nil,
            dueDate: dueDate != nil ? Self.dateFmt.format(dueDate!) : nil,
            reffId: reffId,
            assignedTo: assignedTo
        )

        guard let newId else {
            if !mounted { return }
            modal?.pop()
            subTaskShowError(provider, L10n.generalError)
            return
        }

        let (uploaded, _, _) = await provider.uploadSubTaskFiles(taskId, newId, pendingFiles)

        if !mounted { return }
        modal?.pop()
        let total = pendingFiles.count
        ScaffoldMessenger.shared.showSnackBar(SnackBar(
            backgroundColor: uploaded == total ? AppColors.successStrong : AppColors.warningStrong,
            behavior: .floating
        ) {
            Text(L10n.filesUploadSuccess(uploaded, total)).style(nil)
        })
    }

    private func removePending(_ f: (path: String, name: String)) {
        if let index = pendingFiles.firstIndex(where: { $0.path == f.path && $0.name == f.name }) {
            pendingFiles.remove(at: index)
        }
    }

    var body: some View {
        let fieldFill = isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey100

        SubTaskFitHeightLayout {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(AppColors.textDisabled)
                        .frame(width: 36, height: 4)
                        .frame(maxWidth: .infinity)
                    Spacer().frame(height: 16)

                    Text(L10n.subTaskAddTitle)
                        .style(TextStyle(
                            fontSize: AppFontSize.title,
                            fontWeight: .w700,
                            color: isDark ? .white : AppColors.textPrimary
                        ))
                    Spacer().frame(height: 16)

                    InputField(
                        text: $titleText,
                        decoration: InputDecoration(
                            hintText: L10n.subTaskTitleHint,
                            hintStyle: TextStyle(color: AppColors.textDisabled),
                            filled: true,
                            fillColor: fieldFill,
                            border: .outline(radius: 12, color: nil, width: 0)
                        ),
                        style: TextStyle(color: isDark ? .white : AppColors.textPrimary),
                        textInputAction: .next,
                        autofocus: true,
                        onSubmitted: { _ in descFocused = true }
                    )
                    Spacer().frame(height: 12)

                    InputField(
                        text: $descText,
                        decoration: InputDecoration(
                            hintText: L10n.subTaskDescriptionHint,
                            hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppColors.textDisabled),
                            filled: true,
                            fillColor: fieldFill,
                            border: .outline(radius: 12, color: nil, width: 0)
                        ),
                        style: TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary),
                        textInputAction: .newline,
                        maxLines: 3,
                        minLines: 1,
                        focus: $descFocused
                    )
                    Spacer().frame(height: 12)

                    HStack(spacing: 0) {
                        SubTaskDateCard(
                            label: L10n.taskStart,
                            value: startDate,
                            displayFmt: Self.displayFmt,
                            isDark: isDark,
                            onTap: { Task { await pickDate(true) } },
                            onClear: startDate != nil ? { startDate = nil } : nil
                        )
                        .frame(maxWidth: .infinity)
                        Spacer().frame(width: 8)
                        SubTaskDateCard(
                            label: L10n.subTaskDateDue,
                            value: dueDate,
                            displayFmt: Self.displayFmt,
                            isDark: isDark,
                            onTap: { Task { await pickDate(false) } },
                            onClear: dueDate != nil ? { dueDate = nil } : nil
                        )
                        .frame(maxWidth: .infinity)
                    }
                    Spacer().frame(height: 12)

                    HStack(spacing: 0) {
                        Text(L10n.filesAddAttachment)
                            .style(TextStyle(
                                fontSize: AppFontSize.body,
                                fontWeight: .w600,
                                color: isDark ? Color.white.withValues(alpha: 0.7) : AppColors.textSecondary
                            ))
                        Spacer(minLength: 0)
                        MaterialTooltip(message: L10n.filesPickGallery) {
                            SubTaskFilePickBtn(
                                icon: Icons.photo_library_rounded,
                                color: Color(hex: 0xFF00897B),
                                isDark: isDark,
                                onTap: { Task { await pickAttachment(.image) } }
                            )
                        }
                        Spacer().frame(width: 6)
                        MaterialTooltip(message: L10n.filesPickFiles) {
                            SubTaskFilePickBtn(
                                icon: Icons.folder_rounded,
                                color: AppColors.primary,
                                isDark: isDark,
                                onTap: { Task { await pickAttachment(.any) } }
                            )
                        }
                    }
                    if !pendingFiles.isEmpty {
                        Spacer().frame(height: 8)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 0) {
                                ForEach(Array(pendingFiles.enumerated()), id: \.offset) { _, f in
                                    SubTaskFileChip(
                                        name: f.name,
                                        isDark: isDark,
                                        onRemove: { removePending(f) }
                                    )
                                }
                            }
                        }
                    }

                    Spacer().frame(height: 20)

                    SubTaskMemberSelector(
                        users: users,
                        members: $members,
                        search: $search,
                        isDark: isDark
                    )

                    Spacer().frame(height: 12)

                    if members.isEmpty {
                        HStack(spacing: 0) {
                            Icon(Icons.info_outline_rounded, size: 15, color: AppColors.warning)
                            Spacer().frame(width: 8)
                            Text(L10n.subTaskMemberRequired)
                                .style(TextStyle(fontSize: AppFontSize.small, color: AppColors.warning))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.all(12))
                        .padding(1)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(AppColors.warning.withValues(alpha: 0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(AppColors.warning.withValues(alpha: 0.25), lineWidth: 1)
                        )
                        .padding(.only(bottom: 12))
                    }

                    if isBusy {
                        SubTaskUploadingBanner()
                    }

                    HStack(spacing: 0) {
                        SubTaskOutlinedButton(
                            foregroundColor: AppGlass.of(colorScheme).sheetAccentInk(AppColors.primary),
                            radius: 10,
                            onPressed: isBusy ? nil : { modal?.pop() }
                        ) {
                            Text(L10n.cancel).style(nil)
                        }
                        .frame(maxWidth: .infinity)
                        Spacer().frame(width: 12)
                        SubTaskFilledButton(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            radius: 10,
                            onPressed: (members.isEmpty || isBusy) ? nil : { Task { await doCreate() } }
                        ) {
                            if isBusy {
                                CircularProgressIndicator(color: Colors.white, strokeWidth: 2, size: 16)
                            } else {
                                Text(L10n.save).style(nil)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.only(left: 20, top: 20, right: 20, bottom: viewInsetsBottom + safeBottom + 24))
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.never)
        }
        .task {
            users = await usersFuture.value
        }
    }
}

struct SubTaskUploadingBanner: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 0) {
            CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 14)
            Spacer().frame(width: 10)
            Text(L10n.filesUploading)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
        }
        .frame(maxWidth: .infinity)
        .padding(.only(bottom: 10))
    }
}

struct SubTaskMemberSelector: View {
    @Environment(\.colorScheme) private var colorScheme
    let users: [TaskMemberModel]?
    @Binding var members: [TaskMemberModel]
    @Binding var search: String
    let isDark: Bool

    private var labelColor: Color {
        isDark ? Color.white.withValues(alpha: 0.7) : AppColors.textSecondary
    }

    var body: some View {
        if let users {
            loaded(users)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.subTaskAddMembers)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: labelColor))
                Spacer().frame(height: 8)
                CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 20)
                    .padding(.symmetric(vertical: 16))
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func removeMember(_ m: TaskMemberModel) {
        if let index = members.firstIndex(of: m) {
            members.remove(at: index)
        }
    }

    @ViewBuilder
    private func loaded(_ allUsers: [TaskMemberModel]) -> some View {
        let allAvailable = allUsers.filter { u in !members.contains { s in s.id == u.id } }
        let filtered = search.isEmpty
            ? allAvailable
            : allAvailable.filter { u in
                u.name.lowercased().contains(search.lowercased())
                    || (u.email?.lowercased().contains(search.lowercased()) ?? false)
            }
        let available = filtered

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(L10n.subTaskAddMembers)
                    .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w600, color: labelColor))
                Spacer(minLength: 0)
                if !allAvailable.isEmpty {
                    Text(L10n.subTaskSelectAll)
                        .style(TextStyle(
                            fontSize: AppFontSize.small,
                            fontWeight: .w600,
                            color: isDark
                                ? AppGlass.of(colorScheme).accentInk(AppColors.primary)
                                : AppColors.primary.withValues(alpha: 0.85)
                        ))
                        .contentShape(Rectangle())
                        .pressable { members.append(contentsOf: allAvailable) }
                }
            }
            Spacer().frame(height: 8)
            if !members.isEmpty {
                Wrap(spacing: 8, runSpacing: 8) {
                    ForEach(members) { m in
                        SubTaskMemberPill(
                            member: m,
                            isDark: isDark,
                            onRemove: { removeMember(m) }
                        )
                    }
                }
                Spacer().frame(height: 12)
            }
            if allUsers.isEmpty {
                Text(L10n.subTaskNoMembers)
                    .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                    .frame(maxWidth: .infinity)
                    .padding(.symmetric(vertical: 12))
            } else if members.count >= allUsers.count {
                HStack(spacing: 0) {
                    Icon(Icons.check_circle_outline_rounded, size: 15, color: AppColors.success)
                    Spacer().frame(width: 8)
                    Text(L10n.taskSelectedMembers(members.count))
                        .style(TextStyle(fontSize: AppFontSize.small, color: AppColors.success))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.all(12))
                .padding(1)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(AppColors.success.withValues(alpha: 0.07))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(AppColors.success.withValues(alpha: 0.25), lineWidth: 1)
                )
            } else {
                SubTaskMemberSearchField(isDark: isDark, onChanged: { v in search = v })
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(isDark ? Color.white.withValues(alpha: 0.06) : AppColors.grey100)
                )
                Spacer().frame(height: 8)
                if available.isEmpty {
                    Text(L10n.subTaskNoMembers)
                        .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                        .frame(maxWidth: .infinity)
                        .padding(.symmetric(vertical: 12))
                } else {
                    SubTaskShrinkListView(maxHeight: 220) {
                        ForEach(available) { user in
                            SubTaskMemberUserTile(
                                member: user,
                                isDark: isDark,
                                onTap: { members.append(user) }
                            )
                        }
                    }
                }
            }
        }
    }
}

private struct SubTaskMemberSearchField: View {
    @Environment(\.colorScheme) private var colorScheme
    let isDark: Bool
    let onChanged: (String) -> Void

    @State private var text = ""

    var body: some View {
        InputField(
            text: $text,
            decoration: InputDecoration(
                hintText: L10n.taskSearchMemberHint,
                hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppColors.textDisabled),
                prefixIcon: AnyView(Icon(Icons.search_rounded, size: 18, color: AppColors.textDisabled)),
                fillColor: Colors.transparent,
                contentPadding: EdgeInsets.symmetric(horizontal: 0, vertical: 12),
                border: .outline(radius: 12, color: nil, width: 0),
                enabledBorder: .outline(radius: 12, color: AppGlass.of(colorScheme).sep, width: 1)
            ),
            style: TextStyle(fontSize: AppFontSize.body, color: isDark ? .white : AppColors.textPrimary),
            onChanged: onChanged
        )
    }
}

struct SubTaskFitHeightLayout: Layout {
    var maxHeight: CGFloat = .infinity

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let ideal = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let height = min(ideal.height, maxHeight, proposal.height ?? .infinity)
        return CGSize(width: proposal.width ?? ideal.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

@Observable
final class SubTaskKeyboardTracker {
    static let shared = SubTaskKeyboardTracker()

    var isVisible = false
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    private init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isVisible = true
        })
        observers.append(center.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            self?.isVisible = false
        })
    }

    static var windowSafeBottom: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow && !($0 is OverlayWindow) }
            ?? scenes.flatMap(\.windows).first { !($0 is OverlayWindow) }
        return window?.safeAreaInsets.bottom ?? 0
    }
}

struct SubTaskShrinkListView<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder let content: () -> Content

    @State private var keyboard = SubTaskKeyboardTracker.shared

    var body: some View {
        SubTaskFitHeightLayout(maxHeight: maxHeight) {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    content()
                }
                .padding(.only(bottom: keyboard.isVisible ? 0 : SubTaskKeyboardTracker.windowSafeBottom))
            }
        }
    }
}

struct SubTaskOutlinedButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var foregroundColor: Color? = nil
    var sideColor: Color? = nil
    var radius: CGFloat
    var padding: EdgeInsets = EdgeInsets.symmetric(horizontal: 24, vertical: 0)
    var onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let enabled = onPressed != nil
        let fg = enabled ? (foregroundColor ?? scheme.primary) : scheme.onSurface.withValues(alpha: 0.38)
        let side = sideColor ?? (enabled ? scheme.outline : scheme.onSurface.withValues(alpha: 0.12))
        Button {
            onPressed?()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
                .iconTheme(color: fg, size: 18)
                .padding(padding)
                .frame(maxWidth: .infinity, minHeight: 40)
                .overlay(
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(side, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: foregroundColor ?? scheme.primary, radius: radius))
        .disabled(!enabled)
        .frame(minHeight: 48)
    }
}

struct SubTaskFilledButton<Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var backgroundColor: Color
    var foregroundColor: Color? = nil
    var radius: CGFloat
    var onPressed: (() -> Void)?
    @ViewBuilder let label: () -> Label

    var body: some View {
        let scheme = MaterialScheme.of(colorScheme)
        let enabled = onPressed != nil
        let fg = enabled ? (foregroundColor ?? scheme.onPrimary) : scheme.onSurface.withValues(alpha: 0.38)
        Button {
            onPressed?()
        } label: {
            label()
                .replaceDefaultTextStyle(TextStyle.labelLarge.copyWith(color: fg))
                .iconTheme(color: fg, size: 18)
                .padding(.symmetric(horizontal: 24, vertical: 0))
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(
                    RoundedRectangle(cornerRadius: radius)
                        .fill(enabled ? backgroundColor : scheme.onSurface.withValues(alpha: 0.12))
                )
                .contentShape(RoundedRectangle(cornerRadius: radius))
        }
        .buttonStyle(PressableStyle(pressedOpacity: 0.1, pressedColor: fg, radius: radius))
        .disabled(!enabled)
        .frame(minHeight: 48)
    }
}

func subTaskShowDatePicker(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) async -> DateTime? {
    await Presenter.showDialog {
        SubTaskDatePickerDialog(initialDate: initialDate, firstDate: firstDate, lastDate: lastDate)
    } as? DateTime
}

struct SubTaskDatePickerDialog: View {
    let firstDate: DateTime
    let lastDate: DateTime

    @Environment(\.modal) private var modal
    @Environment(\.colorScheme) private var colorScheme
    @State private var selected: Date

    init(initialDate: DateTime, firstDate: DateTime, lastDate: DateTime) {
        let first = DateTime(firstDate.year, firstDate.month, firstDate.day)
        let last = DateTime(lastDate.year, lastDate.month, lastDate.day)
        self.firstDate = first
        self.lastDate = last
        let initial = DateTime(initialDate.year, initialDate.month, initialDate.day)
        let clamped = initial.isBefore(first) ? first : (initial.isAfter(last) ? last : initial)
        _selected = State(initialValue: clamped.date)
    }

    private var headline: String {
        let dt = DateTime(date: selected)
        return L10n.languageCode == "id"
            ? DateFormat("EEE, d MMM", "id_ID").format(dt)
            : DateFormat("EEE, MMM d", "en_US").format(dt)
    }

    var body: some View {
        let isDarkTheme = colorScheme == .dark
        let surface = isDarkTheme ? Color(hex: 0xFF121212) : Colors.white
        let onSurface = isDarkTheme ? Colors.white : Colors.black
        let isId = L10n.languageCode == "id"
        DialogShell(
            backgroundColor: surface,
            radius: 28,
            insetHorizontal: 16,
            insetVertical: 24,
            maxWidth: 360,
            minWidth: 280
        ) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 16)
                    Text(isId ? "Pilih tanggal" : "Select date")
                        .style(TextStyle.labelLarge.copyWith(color: onSurface))
                    Spacer(minLength: 0)
                    Text(headline)
                        .style(TextStyle(fontSize: 32, fontWeight: .w400, fontFamily: .w400, color: onSurface, letterSpacing: 0, height: 1.25))
                        .lineLimit(1)
                    Spacer().frame(height: 12)
                }
                .padding(.leading, 24)
                .padding(.trailing, 12)
                .frame(height: 120, alignment: .topLeading)
                FDivider(height: 1)
                DatePicker("", selection: $selected, in: firstDate.date...lastDate.date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(isDarkTheme ? AppColors.primaryLight : AppColors.primary)
                    .environment(\.locale, Locale(identifier: L10n.localeIdentifier))
                    .padding(.horizontal, 12)
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    TextButtonView(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: { modal?.pop(nil) }) {
                        Text(isId ? "Batal" : "Cancel").style(nil)
                    }
                    TextButtonView(foregroundColor: MaterialScheme.of(colorScheme).textButtonForeground ?? AppColors.primary, onPressed: {
                        let dt = DateTime(date: selected)
                        modal?.pop(DateTime(dt.year, dt.month, dt.day))
                    }) {
                        Text(isId ? "OKE" : "OK").style(nil)
                    }
                }
                .padding(EdgeInsets.fromLTRB(12, 0, 12, 12))
            }
        }
    }
}
