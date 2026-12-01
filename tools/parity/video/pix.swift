import AVFoundation
import CoreGraphics
let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let px = Int(Double(CommandLine.arguments[2])! * 3), py = Int(Double(CommandLine.arguments[3])! * 3)
let gen = AVAssetImageGenerator(asset: asset)
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
let duration = CMTimeGetSeconds(asset.duration)
var t = 0.0
while t < duration {
    if let img = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
        let w = img.width, h = img.height
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        let d = ctx.data!.assumingMemoryBound(to: UInt8.self)
        let p = (py * w + px) * 4
        print(String(format: "%.4f %d %d %d", t, d[p], d[p + 1], d[p + 2]))
    }
    t += 1.0 / 120.0
}
