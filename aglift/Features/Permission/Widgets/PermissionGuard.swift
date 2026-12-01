import SwiftUI

struct PermissionGuard<Content: View, Fallback: View>: View {
    @Environment(PermissionViewModel.self) private var perm
    let permission: String
    var requiredType: PermissionType? = nil
    @ViewBuilder let content: () -> Content
    @ViewBuilder let fallback: () -> Fallback

    init(
        permission: String,
        requiredType: PermissionType? = nil,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder fallback: @escaping () -> Fallback = { EmptyView() }
    ) {
        self.permission = permission
        self.requiredType = requiredType
        self.content = content
        self.fallback = fallback
    }

    var body: some View {
        let allowed = requiredType.map { perm.canWith(permission, $0) } ?? perm.can(permission)
        if allowed { content() } else { fallback() }
    }
}

struct PermissionGuardAll<Content: View, Fallback: View>: View {
    @Environment(PermissionViewModel.self) private var perm
    let permissions: [String]
    @ViewBuilder let content: () -> Content
    @ViewBuilder let fallback: () -> Fallback

    init(permissions: [String], @ViewBuilder content: @escaping () -> Content, @ViewBuilder fallback: @escaping () -> Fallback = { EmptyView() }) {
        self.permissions = permissions
        self.content = content
        self.fallback = fallback
    }

    var body: some View {
        if perm.canAll(permissions) { content() } else { fallback() }
    }
}

struct PermissionGuardAny<Content: View, Fallback: View>: View {
    @Environment(PermissionViewModel.self) private var perm
    let permissions: [String]
    @ViewBuilder let content: () -> Content
    @ViewBuilder let fallback: () -> Fallback

    init(permissions: [String], @ViewBuilder content: @escaping () -> Content, @ViewBuilder fallback: @escaping () -> Fallback = { EmptyView() }) {
        self.permissions = permissions
        self.content = content
        self.fallback = fallback
    }

    var body: some View {
        if perm.canAny(permissions) { content() } else { fallback() }
    }
}
