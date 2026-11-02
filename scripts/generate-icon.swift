// Renders the Sumline app icon into Sumline/Assets.xcassets/AppIcon.appiconset.
// Usage: swift scripts/generate-icon.swift
import AppKit

let output = URL(fileURLWithPath: "Sumline/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func bar(_ context: CGContext, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, fill: CGColor) {
    context.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerWidth: height / 2, cornerHeight: height / 2, transform: nil))
    context.setFillColor(fill)
    context.fillPath()
}

/// Drawn on a 1024 grid (macOS icon template: 824 pt plate inset by 100), y grows downward.
func render(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    let scale = CGFloat(pixels) / 1024
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: scale, y: -scale)

    let plate = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: 10), blur: 28, color: color(0x000000, 0.35))
    context.addPath(plate)
    context.setFillColor(color(0x161C28))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(plate)
    context.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(0x243044), color(0x121722)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])

    // Text lines on the left, results on the right, divided like the app's two columns.
    let rows: [(text: CGFloat, result: CGFloat)] = [(300, 130), (240, 175), (280, 100)]
    for (index, row) in rows.enumerated() {
        let y = 300 + CGFloat(index) * 112
        bar(context, x: 196, y: y, width: row.text, height: 46, fill: color(0xD3DAE6, 0.82))
        bar(context, x: 828 - row.result, y: y, width: row.result, height: 46, fill: color(0x8CDE2E))
    }
    context.setFillColor(color(0xFFFFFF, 0.12))
    context.fill(CGRect(x: 606, y: 270, width: 6, height: 470))
    // The sum line: a rule and a bolder total under the results.
    context.setFillColor(color(0xFFFFFF, 0.35))
    context.fill(CGRect(x: 640, y: 652, width: 188, height: 8))
    bar(context, x: 618, y: 690, width: 210, height: 62, fill: color(0xA6F04A))
    context.restoreGState()

    return rep.representation(using: .png, properties: [:])!
}

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try render(pixels: points * scale).write(to: output.appending(path: name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys]).write(to: output.appending(path: "Contents.json"))
print("Wrote \(images.count) icon images to \(output.path)")
