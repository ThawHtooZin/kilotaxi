import AppKit
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let source = root.appendingPathComponent("assets/branding/brother_kilo.jpg")
let imageSource = CGImageSourceCreateWithURL(source as CFURL, nil)!
let logo = CGImageSourceCreateImageAtIndex(imageSource, 0, nil)!

func render(size: Int, logoScale: CGFloat) -> CGImage {
    let context = CGContext(data: nil, width: size, height: size,
        bitsPerComponent: 8, bytesPerRow: size * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let side = CGFloat(size)
    context.setFillColor(CGColor(gray: 0.025, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: side, height: side))
    let diameter = side * logoScale
    let rect = CGRect(x: (side - diameter) / 2, y: (side - diameter) / 2,
                      width: diameter, height: diameter)
    context.saveGState()
    context.addEllipse(in: rect)
    context.clip()
    context.interpolationQuality = .high
    context.draw(logo, in: rect)
    context.restoreGState()
    return context.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) {
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    precondition(CGImageDestinationFinalize(destination))
}

let ios = root.appendingPathComponent("ios/Runner/Assets.xcassets/AppIcon.appiconset")
let contents = try JSONSerialization.jsonObject(with: Data(contentsOf: ios.appendingPathComponent("Contents.json"))) as! [String: Any]
for entry in contents["images"] as! [[String: Any]] {
    guard let name = entry["filename"] as? String, let size = entry["size"] as? String else { continue }
    let points = Double(size.split(separator: "x")[0])!
    let scale = Double((entry["scale"] as? String ?? "1x").dropLast())!
    writePNG(render(size: Int(points * scale), logoScale: 0.96), to: ios.appendingPathComponent(name))
}
let android = root.appendingPathComponent("android/app/src/main/res")
for (density, size) in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)] {
    writePNG(render(size: size, logoScale: 0.96), to: android.appendingPathComponent("mipmap-\(density)/ic_launcher.png"))
}
let adaptive = android.appendingPathComponent("drawable-nodpi")
try FileManager.default.createDirectory(at: adaptive, withIntermediateDirectories: true)
writePNG(render(size: 432, logoScale: 0.64), to: adaptive.appendingPathComponent("ic_launcher_foreground.png"))
