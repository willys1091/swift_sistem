import UIKit
import ObjectiveC

enum LineBreakPatch {
    static func apply() {
        for cls in [NSParagraphStyle.self, NSMutableParagraphStyle.self] as [AnyClass] {
            let selector = #selector(getter: NSParagraphStyle.lineBreakStrategy)
            let block: @convention(block) (AnyObject) -> UInt = { _ in 0 }
            class_replaceMethod(cls, selector, imp_implementationWithBlock(block), "Q@:")
        }
    }
}
