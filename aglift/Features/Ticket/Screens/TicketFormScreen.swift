import SwiftUI

struct TicketFormScreen: View {
    var ticket: TicketModel? = nil

    @Environment(TicketViewModel.self) private var provider
    @Environment(\.colorScheme) private var colorScheme

    @State private var subjectText: String
    @State private var messageText = ""

    @State private var priority: String
    @State private var group: TicketGroupOption? = nil
    @State private var agent: TicketRefModel? = nil
    @State private var ticketType: TicketRefModel? = nil
    @State private var channel: TicketRefModel? = nil
    @State private var selectedTagIds: [Int]

    @State private var submitting = false
    @State private var triedSubmit = false
    @State private var prefilledFromOptions = false
    @State private var didInit = false
    @State private var lifecycle = TicketFormLifecycle()

    private var isEdit: Bool { ticket != nil }

    init(ticket: TicketModel? = nil) {
        self.ticket = ticket
        var subject = ""
        var priority = "medium"
        var tagIds: [Int] = []
        if let t = ticket {
            subject = t.subject
            priority = t.priority
            for id in t.tags.map({ $0.tagId }) where !tagIds.contains(id) {
                tagIds.append(id)
            }
        }
        _subjectText = State(initialValue: subject)
        _priority = State(initialValue: priority)
        _selectedTagIds = State(initialValue: tagIds)
    }

    private func prefillFromOptions(_ opts: TicketFormOptions) {
        guard let t = ticket else { return }
        var resolvedGroup = group
        var resolvedAgent = agent
        if let groupId = t.groupId {
            for g in opts.groups where g.id == groupId {
                resolvedGroup = g
                break
            }
            if let g = resolvedGroup, let agentId = t.agentId {
                resolvedAgent = g.agents.first(where: { $0.id == agentId }) ?? t.agent
            }
        }
        group = resolvedGroup
        agent = resolvedAgent
        if let typeId = t.typeId {
            ticketType = opts.types.first(where: { $0.id == typeId }) ?? t.type
        }
        if let channelId = t.channelId {
            channel = opts.channels.first(where: { $0.id == channelId }) ?? t.channel
        }
    }

    private func submit() async {
        triedSubmit = true

        let subject = subjectText.trimmingCharacters(in: .whitespacesAndNewlines)
        var err: String?
        if subject.isEmpty {
            err = L10n.ticketSubjectRequired
        } else if !isEdit && messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            err = L10n.ticketMessageRequired
        } else if group == nil {
            err = L10n.ticketGroupRequired
        } else if agent == nil {
            err = L10n.ticketAgentRequired
        }
        if let err {
            Fluttertoast.showToast(
                msg: err,
                backgroundColor: AppColors.errorStrong,
                textColor: .white
            )
            return
        }

        submitting = true
        if isEdit {
            await doEdit(subject)
        } else {
            await doCreate(subject)
        }
    }

    private func doCreate(_ subject: String) async {
        let message = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        var data: [String: Any?] = [
            "subject": subject,
            "priority": priority,
            "group_id": group!.id,
            "agent_id": agent!.id,
        ]
        if let ticketType { data["type_id"] = ticketType.id }
        if let channel { data["channel_id"] = channel.id }
        let (ok, newId, error) = await provider.createTicket(data)

        if !lifecycle.mounted { return }

        guard ok, let newId else {
            submitting = false
            Fluttertoast.showToast(
                msg: error ?? L10n.ticketCreateFailed,
                backgroundColor: AppColors.errorStrong,
                textColor: .white
            )
            return
        }

        let (replyOk, _) = await provider.addReply(newId, message)

        if !selectedTagIds.isEmpty {
            _ = await provider.assignTags(newId, selectedTagIds)
        }

        if !lifecycle.mounted { return }
        submitting = false

        AppRouter.shared.replaceTop(
            TicketDetailScreen(
                ticketId: newId,
                initialReplyText: replyOk ? nil : message
            )
        )
        Fluttertoast.showToast(
            msg: replyOk ? L10n.ticketCreated : L10n.ticketReplyFirstFailed,
            backgroundColor: replyOk ? AppColors.successStrong : AppColors.warningStrong,
            textColor: .white
        )
    }

    private func doEdit(_ subject: String) async {
        guard let ticket else { return }

        let data: [String: Any?] = [
            "subject": subject,
            "priority": priority,
            "group_id": group!.id,
            "agent_id": agent!.id,
            "type_id": ticketType?.id,
            "channel_id": channel?.id,
        ]
        let (ok, error) = await provider.updateTicket(ticket.id, data)

        if !lifecycle.mounted { return }
        if !ok {
            submitting = false
            Fluttertoast.showToast(
                msg: error ?? L10n.ticketUpdateFailed,
                backgroundColor: AppColors.errorStrong,
                textColor: .white
            )
            return
        }

        var currentTagIds: [Int] = []
        var currentByTagId: [Int: Int] = [:]
        for t in ticket.tags {
            if currentByTagId[t.tagId] == nil { currentTagIds.append(t.tagId) }
            currentByTagId[t.tagId] = t.id
        }
        let toAdd = selectedTagIds.filter { currentByTagId[$0] == nil }
        let toRemove = currentTagIds
            .filter { !selectedTagIds.contains($0) }
            .compactMap { currentByTagId[$0] }

        if !toAdd.isEmpty { _ = await provider.assignTags(ticket.id, toAdd) }
        for assignmentId in toRemove {
            _ = await provider.removeTag(ticket.id, assignmentId)
        }

        if !lifecycle.mounted { return }
        submitting = false
        AppRouter.shared.pop(true)
        Fluttertoast.showToast(
            msg: L10n.ticketUpdated,
            backgroundColor: AppColors.successStrong,
            textColor: .white
        )
    }

    private func showPicker<T: Equatable>(
        title: String,
        options: [TicketPickerOption<T>],
        current: T? = nil,
        allowNone: Bool = false
    ) async -> T? {
        let isDark = colorScheme == .dark
        return await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: .clear,
            topRadius: 0
        ) {
            TicketPickerSheet(
                title: title,
                options: options,
                current: current,
                allowNone: allowNone,
                isDark: isDark
            )
        } as? T
    }

    private func showTagSelector() async {
        let isDark = colorScheme == .dark
        let draft = selectedTagIds

        let confirmed = await Presenter.showModalBottomSheet(
            isScrollControlled: true,
            backgroundColor: .clear,
            topRadius: 0
        ) {
            TicketTagSelectorSheet(initialDraft: draft, isDark: isDark)
        } as? [Int]

        if let confirmed {
            selectedTagIds = confirmed
        }
    }

    var body: some View {
        let isDark = colorScheme == .dark
        Scaffold(
            backgroundColor: Colors.transparent,
            appBar: {
                MaterialAppBar(
                    backgroundColor: Colors.transparent,
                    flexibleSpace: AnyView(GlassBarBackground()),
                    title: {
                        Text(isEdit ? L10n.ticketFormEditTitle : L10n.ticketFormTitle)
                            .style(TextStyle(
                                fontSize: AppFontSize.heading,
                                fontWeight: .w700,
                                color: isDark ? .white : AppColors.textPrimary
                            ))
                    },
                    leading: {
                        IconButtonView(
                            icon: Icons.arrow_back_ios_new_rounded,
                            size: 20,
                            color: isDark ? .white : AppColors.textPrimary
                        ) {
                            AppRouter.shared.pop()
                        }
                    }
                )
            },
            body: { buildBody(isDark) }
        )
        .onAppear {
            lifecycle.mounted = true
            if !didInit {
                didInit = true
                Task { await provider.fetchFormOptions() }
                Task { await provider.fetchTagCatalog() }
            }
        }
        .onDisappear {
            lifecycle.mounted = false
        }
    }

    @ViewBuilder
    private func buildBody(_ isDark: Bool) -> some View {
        let opts = provider.formOptions
        if provider.isLoadingFormOptions && opts == nil {
            CircularProgressIndicator(color: AppColors.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let formOptionsError = provider.formOptionsError, opts == nil {
            TicketFormErrorRetry(
                message: formOptionsError,
                onRetry: { Task { await provider.fetchFormOptions(force: true) } }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let opts {
            buildForm(isDark, opts)
        } else {
            Color.clear
        }
    }

    private func buildForm(_ isDark: Bool, _ opts: TicketFormOptions) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    TicketFieldLabel(text: L10n.ticketSubject, required: true, isDark: isDark)
                    Spacer().frame(height: 8)
                    InputField(
                        text: $subjectText,
                        decoration: inputDecoration(
                            isDark,
                            hint: L10n.ticketSubjectHint,
                            error: triedSubmit && subjectText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ),
                        style: TextStyle(
                            fontSize: AppFontSize.body,
                            color: isDark ? .white : AppColors.textPrimary
                        ),
                        textCapitalization: .sentences
                    )
                    Spacer().frame(height: 20)

                    if !isEdit {
                        TicketFieldLabel(text: L10n.ticketMessage, required: true, isDark: isDark)
                        Spacer().frame(height: 8)
                        InputField(
                            text: $messageText,
                            decoration: inputDecoration(
                                isDark,
                                hint: L10n.ticketMessageHint,
                                error: triedSubmit && messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ),
                            style: TextStyle(
                                fontSize: AppFontSize.body,
                                color: isDark ? .white : AppColors.textPrimary
                            ),
                            textCapitalization: .sentences,
                            maxLines: 6,
                            minLines: 3
                        )
                        Spacer().frame(height: 20)
                    }

                    TicketFieldLabel(text: L10n.ticketPriorityField, required: true, isDark: isDark)
                    Spacer().frame(height: 8)
                    TicketPrioritySelector(
                        priorities: opts.priorities,
                        current: priority,
                        onSelected: { p in priority = p }
                    )
                    Spacer().frame(height: 20)

                    TicketFieldLabel(text: L10n.ticketGroup, required: true, isDark: isDark)
                    Spacer().frame(height: 8)
                    TicketPickerField(
                        icon: Icons.groups_rounded,
                        value: group?.name,
                        hint: L10n.ticketSelectGroup,
                        isDark: isDark,
                        onTap: {
                            Task {
                                let picked: TicketGroupOption? = await showPicker(
                                    title: L10n.ticketSelectGroup,
                                    options: opts.groups.map { g in
                                        TicketPickerOption(value: g, label: g.name, subtitle: nil)
                                    },
                                    current: group
                                )
                                if let picked {
                                    group = picked
                                    agent = nil
                                }
                            }
                        },
                        error: triedSubmit && group == nil
                    )
                    Spacer().frame(height: 20)

                    TicketFieldLabel(text: L10n.ticketAgent, required: true, isDark: isDark)
                    Spacer().frame(height: 8)
                    TicketPickerField(
                        icon: Icons.support_agent_rounded,
                        value: agent?.name,
                        hint: group == nil
                            ? L10n.ticketAgentPickGroupFirst
                            : L10n.ticketSelectAgent,
                        isDark: isDark,
                        onTap: {
                            Task {
                                let picked: TicketRefModel? = await showPicker(
                                    title: L10n.ticketSelectAgent,
                                    options: (group?.agents ?? []).map { a in
                                        TicketPickerOption(value: a, label: a.name, subtitle: a.email)
                                    },
                                    current: agent
                                )
                                if let picked { agent = picked }
                            }
                        },
                        enabled: group != nil,
                        error: triedSubmit && agent == nil
                    )
                    Spacer().frame(height: 20)

                    TicketFieldLabel(text: L10n.ticketType, isDark: isDark)
                    Spacer().frame(height: 8)
                    TicketPickerField(
                        icon: Icons.category_rounded,
                        value: ticketType?.name,
                        hint: L10n.ticketSelectType,
                        isDark: isDark,
                        onTap: {
                            Task {
                                let picked: TicketRefModel? = await showPicker(
                                    title: L10n.ticketSelectType,
                                    options: opts.types.map { t in
                                        TicketPickerOption(value: t, label: t.name, subtitle: nil)
                                    },
                                    current: ticketType,
                                    allowNone: true
                                )
                                ticketType = picked
                            }
                        },
                        onClear: ticketType == nil ? nil : { ticketType = nil }
                    )
                    Spacer().frame(height: 20)

                    TicketFieldLabel(text: L10n.ticketChannel, isDark: isDark)
                    Spacer().frame(height: 8)
                    TicketPickerField(
                        icon: Icons.hub_rounded,
                        value: channel?.name,
                        hint: L10n.ticketSelectChannel,
                        isDark: isDark,
                        onTap: {
                            Task {
                                let picked: TicketRefModel? = await showPicker(
                                    title: L10n.ticketSelectChannel,
                                    options: opts.channels.map { c in
                                        TicketPickerOption(value: c, label: c.name, subtitle: nil)
                                    },
                                    current: channel,
                                    allowNone: true
                                )
                                channel = picked
                            }
                        },
                        onClear: channel == nil ? nil : { channel = nil }
                    )
                    Spacer().frame(height: 20)

                    TicketFieldLabel(text: L10n.ticketTags, isDark: isDark)
                    Spacer().frame(height: 8)
                    TicketTagsField(
                        selectedIds: selectedTagIds,
                        isDark: isDark,
                        onTap: { Task { await showTagSelector() } },
                        onRemove: { id in selectedTagIds.removeAll { $0 == id } }
                    )
                }
                .padding(EdgeInsets.fromLTRB(16, 12, 16, 16))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.never)
            .frame(maxHeight: .infinity)

            TicketElevatedButton(
                backgroundColor: AppColors.primary,
                foregroundColor: .white,
                verticalPadding: 14,
                radius: 12,
                onPressed: submitting ? nil : { Task { await submit() } }
            ) {
                if submitting {
                    CircularProgressIndicator(color: .white, strokeWidth: 2, size: 20)
                        .frame(width: 20, height: 20)
                } else {
                    Text(isEdit ? L10n.ticketFormSave : L10n.ticketFormSubmit)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700))
                }
            }
            .padding(EdgeInsets.fromLTRB(16, 10, 16, 10))
            .frame(maxWidth: .infinity)
            .background(
                GlassSurface(borderRadius: .zero, fill: AppGlass.of(isDark ? .dark : .light).sheet, blur: 24, elevated: false) {
                    Color.clear
                }
                .ignoresSafeArea(.container, edges: .bottom)
            )
        }
        .onAppear {
            if isEdit && !prefilledFromOptions {
                prefillFromOptions(provider.formOptions ?? opts)
                prefilledFromOptions = true
            }
        }
    }

    private func inputDecoration(_ isDark: Bool, hint: String, error: Bool = false) -> InputDecoration {
        InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2),
            filled: true,
            fillColor: AppGlass.of(isDark ? .dark : .light).fill,
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            enabledBorder: .outline(
                radius: 12,
                color: error
                    ? AppColors.error
                    : isDark
                        ? Colors.white12
                        : AppColors.grey200,
                width: 1
            ),
            focusedBorder: .outline(
                radius: 12,
                color: error ? AppColors.error : (isDark ? AppColors.primaryLight : AppColors.primary),
                width: 1.5
            )
        )
    }
}

private final class TicketFormLifecycle {
    var mounted = true
}

private struct TicketPickerOption<T> {
    let value: T
    let label: String
    let subtitle: String?
}

private struct TicketFieldLabel: View {
    let text: String
    var required = false
    let isDark: Bool

    var body: some View {
        HStack(spacing: 0) {
            Text(text)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: .w700,
                    color: isDark ? Colors.white70 : AppColors.textSecondary
                ))
            if required {
                Text(" *")
                    .style(TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: .w700,
                        color: AppColors.error
                    ))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TicketPrioritySelector: View {
    @Environment(\.colorScheme) private var colorScheme
    let priorities: [String]
    let current: String
    let onSelected: (String) -> Void

    var body: some View {
        TicketFormWrap(spacing: 8, runSpacing: 8) {
            ForEach(Array(priorities.enumerated()), id: \.offset) { _, p in
                chip(p)
            }
        }
    }

    private func chip(_ p: String) -> some View {
        let selected = current == p
        let color = ticketPriorityColor(p)
        // Tulisan + ikon pakai tinta yang terbaca ("Tinggi" kuning dulu 1.3:1).
        let ink = AppGlass.of(colorScheme).chipInk(color)
        let borderWidth: CGFloat = selected ? 1.5 : 1
        return HStack(spacing: 0) {
            Icon(Icons.flag_rounded, size: 14, color: ink)
            Spacer().frame(width: 6)
            Text(ticketPriorityLabel(p))
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: .w700,
                    color: ink
                ))
        }
        .padding(EdgeInsets.symmetric(horizontal: 14 + borderWidth, vertical: 8 + borderWidth))
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(selected ? color.withValues(alpha: 0.14) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(selected ? ink : ink.withValues(alpha: 0.6), lineWidth: borderWidth)
        )
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .pressable(haptic: .selection) { onSelected(p) }
    }
}

private struct TicketPickerField: View {
    let icon: IconData
    let value: String?
    let hint: String
    let isDark: Bool
    let onTap: () -> Void
    var enabled = true
    var error = false
    var onClear: (() -> Void)? = nil

    var body: some View {
        let hasValue = value != nil && !value!.isEmpty
        GlassSurface(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            borderRadius: .circular(12),
            outline: error
                ? AppColors.error
                : isDark
                    ? Colors.white12
                    : AppColors.grey200
        ) {
        HStack(spacing: 0) {
            Icon(
                icon,
                size: 18,
                color: hasValue ? AppGlass.of(isDark ? .dark : .light).accentInk(AppColors.primary) : AppGlass.of(isDark ? .dark : .light).ink2
            )
            Spacer().frame(width: 12)
            Text(hasValue ? value! : hint)
                .style(TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: hasValue ? .w600 : .w400,
                    color: hasValue
                        ? (isDark ? .white : AppColors.textPrimary)
                        : AppGlass.of(isDark ? .dark : .light).ink2
                ))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if hasValue, let onClear {
                Icon(Icons.close_rounded, size: 18, color: AppGlass.of(isDark ? .dark : .light).ink2)
                    .tapZone(AppTouch.min) { onClear() }
            } else {
                Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppGlass.of(isDark ? .dark : .light).ink2)
            }
        }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .pressable(enabled: enabled) { onTap() }
        .compositingGroup()
        .opacity(enabled ? 1 : 0.5)
    }
}

private struct TicketPickerTile: View {
    let label: String
    var subtitle: String? = nil
    let selected: Bool
    let isDark: Bool
    let onTap: () -> Void

    var body: some View {
        InkWell(radius: 12, onTap: onTap) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(label)
                        .style(TextStyle(
                            fontSize: AppFontSize.body,
                            fontWeight: selected ? .w700 : .w500,
                            color: selected
                                ? AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary)
                                : (isDark ? .white : AppColors.textPrimary)
                        ))
                    if let subtitle, !subtitle.isEmpty {
                        Spacer().frame(height: 2)
                        Text(subtitle)
                            .style(TextStyle(fontSize: AppFontSize.small, color: AppGlass.of(isDark ? .dark : .light).ink2))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if selected {
                    Icon(Icons.check_circle_rounded, size: 18, color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary))
                }
            }
            .padding(EdgeInsets.symmetric(horizontal: 12, vertical: 12))
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selected ? AppColors.primary.withValues(alpha: 0.10) : Color.clear)
            )
        }
    }
}

private struct TicketPickerSheet<T: Equatable>: View {
    @Environment(\.modal) private var modal
    @Environment(\.screenSize) private var screenSize
    @Environment(\.screenPadding) private var screenPadding
    let title: String
    let options: [TicketPickerOption<T>]
    let current: T?
    let allowNone: Bool
    let isDark: Bool

    var body: some View {
        TicketFormMaxHeight(maxHeight: screenSize.height * 0.7) {
            VStack(spacing: 0) {
                Spacer().frame(height: 12)
                TicketSheetHandle(isDark: isDark)
                Spacer().frame(height: 14)
                Text(title)
                    .style(TextStyle(
                        fontSize: AppFontSize.title,
                        fontWeight: .w700,
                        color: isDark ? .white : AppColors.textPrimary
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                Spacer().frame(height: 8)
                if options.isEmpty {
                    Text(L10n.ticketNoOptions)
                        .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(isDark ? .dark : .light).ink2))
                        .padding(28)
                }
                TicketFormShrinkWrap {
                    ScrollView {
                        VStack(spacing: 0) {
                            if allowNone {
                                TicketPickerTile(
                                    label: L10n.ticketPickerNone,
                                    selected: current == nil,
                                    isDark: isDark,
                                    onTap: { modal?.pop(nil) }
                                )
                            }
                            ForEach(Array(options.enumerated()), id: \.offset) { _, o in
                                TicketPickerTile(
                                    label: o.label,
                                    subtitle: o.subtitle,
                                    selected: current == o.value,
                                    isDark: isDark,
                                    onTap: { modal?.pop(o.value) }
                                )
                            }
                        }
                        .padding(EdgeInsets.fromLTRB(8, 0, 8, 8))
                    }
                    .scrollIndicators(.hidden)
                }
                Spacer().frame(height: screenPadding.bottom + 8)
            }
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)
                    .fill(AppGlass.of(isDark ? .dark : .light).sheet)
            )
        }
    }
}

private struct TicketTagSelectorSheet: View {
    @Environment(\.modal) private var modal
    @Environment(\.screenSize) private var screenSize
    @Environment(\.screenPadding) private var screenPadding
    @Environment(\.colorScheme) private var colorScheme
    @Environment(TicketViewModel.self) private var provider
    let isDark: Bool
    @State private var draft: [Int]

    init(initialDraft: [Int], isDark: Bool) {
        self.isDark = isDark
        _draft = State(initialValue: initialDraft)
    }

    var body: some View {
        TicketFormMaxHeight(maxHeight: screenSize.height * 0.7) {
            VStack(spacing: 0) {
                Spacer().frame(height: 12)
                TicketSheetHandle(isDark: isDark)
                Spacer().frame(height: 14)
                Text(L10n.ticketSelectTags)
                    .style(TextStyle(
                        fontSize: AppFontSize.title,
                        fontWeight: .w700,
                        color: isDark ? .white : AppColors.textPrimary
                    ))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                Spacer().frame(height: 8)
                tagList
                TicketElevatedButton(
                    backgroundColor: AppColors.primary,
                    foregroundColor: .white,
                    verticalPadding: 14,
                    radius: 12,
                    onPressed: { modal?.pop(draft) }
                ) {
                    Text(L10n.ticketSaveTags)
                        .style(TextStyle(fontSize: AppFontSize.body, fontWeight: .w700))
                }
                .padding(EdgeInsets.fromLTRB(16, 8, 16, screenPadding.bottom + 12))
            }
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)
                    .fill(AppGlass.of(isDark ? .dark : .light).sheet)
            )
        }
    }

    @ViewBuilder
    private var tagList: some View {
        if provider.isLoadingTagCatalog && provider.tagCatalog.isEmpty {
            CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2, size: 22)
                .frame(width: 22, height: 22)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(28)
        } else if provider.tagCatalog.isEmpty {
            Text(L10n.ticketNoTagCatalog)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                .multilineTextAlignment(.center)
                .padding(28)
        } else {
            TicketFormShrinkWrap {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(provider.tagCatalog.enumerated()), id: \.offset) { _, t in
                            let checked = draft.contains(t.id)
                            TicketListTile(
                                onTap: { toggle(t.id, !checked) },
                                leading: {
                                    MaterialCheckbox(
                                        value: checked,
                                        activeColor: AppColors.primary,
                                        checkColor: .white,
                                        onChanged: { v in toggle(t.id, v) }
                                    )
                                },
                                title: {
                                    Text(t.name)
                                        .style(TextStyle(
                                            fontSize: AppFontSize.body,
                                            color: isDark ? .white : AppColors.textPrimary
                                        ))
                                }
                            )
                        }
                    }
                    .padding(EdgeInsets.fromLTRB(8, 0, 8, 8))
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func toggle(_ id: Int, _ value: Bool) {
        if value {
            if !draft.contains(id) { draft.append(id) }
        } else {
            draft.removeAll { $0 == id }
        }
    }
}

private struct TicketTagsField: View {
    @Environment(TicketViewModel.self) private var provider
    let selectedIds: [Int]
    let isDark: Bool
    let onTap: () -> Void
    let onRemove: (Int) -> Void

    var body: some View {
        let byId = Dictionary(
            provider.tagCatalog.map { ($0.id, $0.name) },
            uniquingKeysWith: { _, last in last }
        )
        TicketFormWrap(spacing: 8, runSpacing: 8) {
            ForEach(selectedIds, id: \.self) { id in
                selectedChip(id: id, name: byId[id] ?? "#\(id)")
            }
            addChip
        }
    }

    private func selectedChip(id: Int, name: String) -> some View {
        HStack(spacing: 0) {
            Text(name)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w600,
                    color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary)
                ))
            Spacer().frame(width: 4)
            Icon(
                Icons.close_rounded,
                size: 14,
                color: AppGlass.of(isDark ? .dark : .light).chipInk(AppColors.primary).withValues(alpha: 0.8)
            )
            .tapZone { onRemove(id) }
        }
        .padding(EdgeInsets.fromLTRB(10 + 1, 6 + 1, 6 + 1, 6 + 1))
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(AppColors.primary.withValues(alpha: 0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(AppColors.primary.withValues(alpha: 0.30), lineWidth: 1)
        )
    }

    private var addChip: some View {
        let color = isDark ? Colors.white70 : AppColors.textSecondary
        return HStack(spacing: 0) {
            Icon(Icons.add_rounded, size: 15, color: color)
            Spacer().frame(width: 4)
            Text(L10n.ticketAddTag)
                .style(TextStyle(
                    fontSize: AppFontSize.small,
                    fontWeight: .w600,
                    color: color
                ))
        }
        .padding(EdgeInsets.symmetric(horizontal: 12 + 1, vertical: 6 + 1))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(isDark ? Colors.white24 : AppColors.grey300, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 20))
        .pressable { onTap() }
    }
}

private struct TicketFormErrorRetry: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error)
            Spacer().frame(height: 16)
            Text(message)
                .style(TextStyle(fontSize: AppFontSize.body, color: AppGlass.of(colorScheme).ink2))
                .multilineTextAlignment(.center)
            Spacer().frame(height: 16)
            TicketTextButton(onPressed: onRetry) {
                Text(L10n.retry)
                    .style(TextStyle(color: AppGlass.of(colorScheme).accentInk(AppColors.primary)))
            }
        }
        .padding(40)
    }
}

private struct TicketFormMaxHeight: Layout {
    let maxHeight: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let height = Swift.min(proposal.height ?? maxHeight, maxHeight)
        return child.sizeThatFits(ProposedViewSize(width: proposal.width, height: height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}

private struct TicketFormShrinkWrap: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let ideal = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let width = proposal.width ?? ideal.width
        guard let maxHeight = proposal.height else {
            return CGSize(width: width, height: ideal.height)
        }
        return CGSize(width: width, height: Swift.min(ideal.height, maxHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}

private struct TicketFormWrap: Layout {
    var spacing: CGFloat = 0
    var runSpacing: CGFloat = 0

    private func measure(_ subviews: Subviews, maxWidth: CGFloat) -> [CGSize] {
        subviews.map {
            $0.sizeThatFits(ProposedViewSize(width: maxWidth.isFinite ? maxWidth : nil, height: nil))
        }
    }

    private func runs(_ sizes: [CGSize], maxWidth: CGFloat) -> [[Int]] {
        var result: [[Int]] = []
        var runWidth: CGFloat = 0
        for (i, size) in sizes.enumerated() {
            if result.isEmpty || runWidth + spacing + size.width > maxWidth {
                result.append([i])
                runWidth = size.width
            } else {
                result[result.count - 1].append(i)
                runWidth += spacing + size.width
            }
        }
        return result
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let sizes = measure(subviews, maxWidth: maxWidth)
        let lines = runs(sizes, maxWidth: maxWidth)
        var width: CGFloat = 0
        var height: CGFloat = 0
        for (index, line) in lines.enumerated() {
            let lineWidth = line.map { sizes[$0].width }.reduce(0, +) + spacing * CGFloat(Swift.max(0, line.count - 1))
            let lineHeight = line.map { sizes[$0].height }.max() ?? 0
            width = Swift.max(width, lineWidth)
            height += lineHeight
            if index > 0 { height += runSpacing }
        }
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = measure(subviews, maxWidth: bounds.width)
        let lines = runs(sizes, maxWidth: bounds.width)
        var y = bounds.minY
        for line in lines {
            let lineHeight = line.map { sizes[$0].height }.max() ?? 0
            var x = bounds.minX
            for i in line {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sizes[i]))
                x += sizes[i].width + spacing
            }
            y += lineHeight + runSpacing
        }
    }
}
