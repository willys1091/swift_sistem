import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers

enum HapticFeedback {
    static func lightImpact() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func mediumImpact() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func heavyImpact() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    static func selectionClick() { UISelectionFeedbackGenerator().selectionChanged() }
    static func vibrate() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

struct PickedFile: Hashable {
    let path: String
    let name: String
    let size: Int

    var url: URL { URL(fileURLWithPath: path) }
    var `extension`: String { (name as NSString).pathExtension.lowercased() }
}

enum FileType {
    case any
    case image
    case media
    case custom([String])
}

enum FilePicker {
    private static var activeDelegate: AnyObject?

    static func pickFiles(type: FileType = .any, allowMultiple: Bool = false) async -> [PickedFile]? {
        switch type {
        case .image, .media:
            return await pickPhotos(allowMultiple: allowMultiple, videos: { if case .media = type { return true } else { return false } }())
        case .any:
            return await pickDocuments(types: [.item], allowMultiple: allowMultiple)
        case .custom(let extensions):
            let types = extensions.compactMap { UTType(filenameExtension: $0) }
            return await pickDocuments(types: types.isEmpty ? [.item] : types, allowMultiple: allowMultiple)
        }
    }

    private static func tempDir() -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("picked", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func copyToTemp(_ source: URL, name: String) -> PickedFile? {
        let folder = tempDir().appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let dest = folder.appendingPathComponent(name)
        do {
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.copyItem(at: source, to: dest)
            let size = (try? FileManager.default.attributesOfItem(atPath: dest.path)[.size] as? Int) ?? 0
            return PickedFile(path: dest.path, name: name, size: size)
        } catch {
            return nil
        }
    }

    private static func pickDocuments(types: [UTType], allowMultiple: Bool) async -> [PickedFile]? {
        guard let top = Presenter.topViewController() else { return nil }
        return await withCheckedContinuation { continuation in
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
            picker.allowsMultipleSelection = allowMultiple
            let delegate = DocumentDelegate { urls in
                activeDelegate = nil
                guard let urls else { continuation.resume(returning: nil); return }
                let files = urls.compactMap { url -> PickedFile? in
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    return copyToTemp(url, name: url.lastPathComponent)
                }
                continuation.resume(returning: files)
            }
            activeDelegate = delegate
            picker.delegate = delegate
            top.present(picker, animated: true)
        }
    }

    private static func pickPhotos(allowMultiple: Bool, videos: Bool) async -> [PickedFile]? {
        guard let top = Presenter.topViewController() else { return nil }
        var config = PHPickerConfiguration()
        config.selectionLimit = allowMultiple ? 0 : 1
        config.filter = videos ? .any(of: [.images, .videos]) : .images
        config.preferredAssetRepresentationMode = .compatible
        return await withCheckedContinuation { continuation in
            let picker = PHPickerViewController(configuration: config)
            let delegate = PhotoDelegate { results in
                activeDelegate = nil
                if results.isEmpty { continuation.resume(returning: nil); return }
                Task {
                    var files: [PickedFile] = []
                    for result in results {
                        if let file = await loadPhoto(result, videos: videos) { files.append(file) }
                    }
                    continuation.resume(returning: files)
                }
            }
            activeDelegate = delegate
            picker.delegate = delegate
            top.present(picker, animated: true)
        }
    }

    private static func loadPhoto(_ result: PHPickerResult, videos: Bool) async -> PickedFile? {
        let provider = result.itemProvider
        let isImage = provider.hasItemConformingToTypeIdentifier("public.image")
        let isMovie = provider.hasItemConformingToTypeIdentifier("public.movie")
        if videos ? !(isImage || isMovie) : !isImage { return nil }
        let typeId = isImage ? "public.image" : "public.movie"
        return await withCheckedContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier: typeId) { url, _ in
                guard let url else { continuation.resume(returning: nil); return }
                let ext = url.pathExtension.isEmpty ? "jpg" : url.pathExtension
                let name = "image_\(UUID().uuidString)_\(Int(Date().timeIntervalSince1970)).\(ext)"
                continuation.resume(returning: copyToPickedImagesSync(url, name: name))
            }
        }
    }

    nonisolated private static func copyToPickedImagesSync(_ source: URL, name: String) -> PickedFile? {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let dir = docs.appendingPathComponent("picked_images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(name)
        guard let data = try? Data(contentsOf: source, options: .mappedIfSafe), (try? data.write(to: dest, options: .atomic)) != nil else { return nil }
        return PickedFile(path: dest.path, name: name, size: data.count)
    }
}

private final class DocumentDelegate: NSObject, UIDocumentPickerDelegate {
    let completion: ([URL]?) -> Void

    init(completion: @escaping ([URL]?) -> Void) {
        self.completion = completion
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        completion(urls)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        completion(nil)
    }
}

private final class PhotoDelegate: NSObject, PHPickerViewControllerDelegate {
    let completion: ([PHPickerResult]) -> Void

    init(completion: @escaping ([PHPickerResult]) -> Void) {
        self.completion = completion
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        completion(results)
    }
}

enum ResultType {
    case done
    case fileNotFound
    case noAppToOpen
    case permissionDenied
    case error
}

struct OpenResult {
    let type: ResultType
    let message: String
}

enum OpenFilex {
    private static var active: DocumentOpener?

    static func open(_ path: String) async -> OpenResult {
        guard FileManager.default.fileExists(atPath: path) else {
            return OpenResult(type: .fileNotFound, message: "the file does not exist")
        }
        guard let top = Presenter.topViewController() else {
            return OpenResult(type: .error, message: "File opened incorrectly。")
        }
        return await withCheckedContinuation { continuation in
            let opener = DocumentOpener(url: URL(fileURLWithPath: path), top: top) { result in
                active = nil
                continuation.resume(returning: result)
            }
            active = opener
            opener.present()
        }
    }
}

private final class DocumentOpener: NSObject, UIDocumentInteractionControllerDelegate {
    private let controller: UIDocumentInteractionController
    private weak var top: UIViewController?
    private var completion: ((OpenResult) -> Void)?

    init(url: URL, top: UIViewController, completion: @escaping (OpenResult) -> Void) {
        controller = UIDocumentInteractionController(url: url)
        self.top = top
        self.completion = completion
        super.init()
        controller.delegate = self
    }

    func present() {
        if controller.presentPreview(animated: true) { return }
        if let view = top?.view, controller.presentOpenInMenu(from: CGRect(x: 500, y: 20, width: 100, height: 100), in: view, animated: true) { return }
        finish()
    }

    private func finish() {
        completion?(OpenResult(type: .done, message: "done"))
        completion = nil
    }

    func documentInteractionControllerViewControllerForPreview(_ controller: UIDocumentInteractionController) -> UIViewController {
        Presenter.topViewController() ?? top ?? UIViewController()
    }

    func documentInteractionControllerDidEndPreview(_ controller: UIDocumentInteractionController) {
        finish()
    }

    func documentInteractionControllerDidDismissOpenInMenu(_ controller: UIDocumentInteractionController) {
        finish()
    }
}

enum PathProvider {
    static func getTemporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
    }

    static func getApplicationDocumentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
}

@Observable
final class ImageCache {
    static let shared = ImageCache()
    @ObservationIgnored private let cache = NSCache<NSURL, UIImage>()

    func image(for url: URL) -> UIImage? { cache.object(forKey: url as NSURL) }
    func store(_ image: UIImage, for url: URL) { cache.setObject(image, forKey: url as NSURL) }
}

struct CachedNetworkImage<Placeholder: View, ErrorView: View>: View {
    let imageUrl: String
    var contentMode: ContentMode = .fill
    var httpHeaders: [String: String] = [:]
    @ViewBuilder var placeholder: () -> Placeholder
    @ViewBuilder var errorWidget: () -> ErrorView

    @State private var image: UIImage?
    @State private var failed = false

    init(
        imageUrl: String,
        contentMode: ContentMode = .fill,
        httpHeaders: [String: String] = [:],
        @ViewBuilder placeholder: @escaping () -> Placeholder = { Color.clear },
        @ViewBuilder errorWidget: @escaping () -> ErrorView = { Color.clear }
    ) {
        self.imageUrl = imageUrl
        self.contentMode = contentMode
        self.httpHeaders = httpHeaders
        self.placeholder = placeholder
        self.errorWidget = errorWidget
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode)
            } else if failed {
                errorWidget()
            } else {
                placeholder()
            }
        }
        .task(id: imageUrl) { await load() }
    }

    private func load() async {
        guard let url = URL(string: imageUrl) else { failed = true; return }
        if let cached = ImageCache.shared.image(for: url) { image = cached; return }
        var request = URLRequest(url: url)
        for (k, v) in httpHeaders { request.setValue(v, forHTTPHeaderField: k) }
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            guard (200..<300).contains(status), let img = UIImage(data: data) else { failed = true; return }
            ImageCache.shared.store(img, for: url)
            image = img
        } catch {
            failed = true
        }
    }
}
