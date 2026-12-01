import AVFoundation
import CoreGraphics
import Foundation

let url = URL(fileURLWithPath: CommandLine.arguments[1])
let asset = AVURLAsset(url: url)
let gen = AVAssetImageGenerator(asset: asset)
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
gen.appliesPreferredTrackTransform = true
let duration = CMTimeGetSeconds(asset.duration)
var t = 0.0
while t < duration {
    let time = CMTime(seconds: t, preferredTimescale: 600)
    if let img = try? gen.copyCGImage(at: time, actualTime: nil) {
        let w = img.width, h = img.height
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        let data = ctx.data!.assumingMemoryBound(to: UInt8.self)
        let sy = Double(h) / 2622.0
        var minX = Int.max
        var y = Int(690 * sy)
        while y < Int(890 * sy) {
            let row = y
            for x in 0..<w {
                let p = (row * w + x) * 4
                let r = Int(data[p]), g = Int(data[p + 1]), b = Int(data[p + 2])
                if r < 25 && abs(g - 56) < 22 && abs(b - 106) < 22 { if x < minX { minX = x }; break }
            }
            y += 2
        }
        let scale = Double(w) / 1206.0
        print(String(format: "%.4f %@", t, minX == Int.max ? "-" : String(format: "%.1f", Double(minX) / scale / 3.0)))
    }
    t += 1.0 / 120.0
}
