import SwiftUI
import UIKit
import ObjectiveC

enum StatusBarStyleManager {
    private static var stack: [(id: UUID, style: UIStatusBarStyle)] = []
    private static var installedClasses = Set<ObjectIdentifier>()

    static var current: UIStatusBarStyle { stack.last?.style ?? .default }

    static func push(_ id: UUID, _ style: UIStatusBarStyle) {
        stack.removeAll { $0.id == id }
        stack.append((id, style))
        refresh()
    }

    static func update(_ id: UUID, _ style: UIStatusBarStyle) {
        guard let index = stack.firstIndex(where: { $0.id == id }) else { return }
        stack[index].style = style
        refresh()
    }

    static func pop(_ id: UUID) {
        stack.removeAll { $0.id == id }
        refresh()
    }

    static func refresh() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for window in scenes.flatMap(\.windows) where !(window is OverlayWindow) {
            guard let root = window.rootViewController else { continue }
            install(on: root)
            root.setNeedsStatusBarAppearanceUpdate()
        }
    }

    private static func install(on controller: UIViewController) {
        guard let cls = object_getClass(controller) else { return }
        let key = ObjectIdentifier(cls)
        guard !installedClasses.contains(key) else { return }
        installedClasses.insert(key)
        let selector = #selector(getter: UIViewController.preferredStatusBarStyle)
        let block: @convention(block) (AnyObject) -> Int = { _ in StatusBarStyleManager.current.rawValue }
        class_replaceMethod(cls, selector, imp_implementationWithBlock(block), "q@:")
    }

    static func estimateBrightnessIsDark(_ color: Color) -> Bool {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        func linear(_ c: CGFloat) -> CGFloat { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let luminance = 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        return (luminance + 0.05) * (luminance + 0.05) <= 0.15
    }

    static func styleForBackground(_ color: Color) -> UIStatusBarStyle {
        estimateBrightnessIsDark(color) ? .lightContent : .darkContent
    }
}

private struct StatusBarStyleModifier: ViewModifier {
    let style: UIStatusBarStyle
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { StatusBarStyleManager.push(id, style) }
            .onDisappear { StatusBarStyleManager.pop(id) }
            .onChange(of: style) { _, newValue in StatusBarStyleManager.update(id, newValue) }
    }
}

extension View {
    func statusBarStyle(_ style: UIStatusBarStyle) -> some View {
        modifier(StatusBarStyleModifier(style: style))
    }

    func statusBarStyle(forBackground color: Color) -> some View {
        modifier(StatusBarStyleModifier(style: StatusBarStyleManager.styleForBackground(color)))
    }
}
