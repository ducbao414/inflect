// Draws every Inflect icon: swift Tools/make_icons.swift (run from the repository root)
// The mark is the letter "i" with its dot turned into an accent. With the plain dot it means "off".
import AppKit

let out = "Inflect/Resources"

func png(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    draw(context.cgContext)
    context.flushGraphics()
    return rep.representation(using: .png, properties: [:])!
}

func color(_ hex: Int) -> CGColor {
    NSColor(deviceRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1).cgColor
}

// The mark in a 100 x 100 box, origin at the bottom left
func mark(_ c: CGContext, on: Bool, stem: CGColor, accent: CGColor) {
    c.setLineCap(.round)
    c.setLineWidth(17)
    c.setStrokeColor(stem)
    c.move(to: CGPoint(x: 50, y: 16)); c.addLine(to: CGPoint(x: 50, y: 53)); c.strokePath()
    if on {
        c.setStrokeColor(accent)
        c.move(to: CGPoint(x: 47, y: 76)); c.addLine(to: CGPoint(x: 66, y: 90)); c.strokePath()
    } else {
        c.setFillColor(accent)
        c.fillEllipse(in: CGRect(x: 40, y: 71, width: 20, height: 20))
    }
}

func appIcon(_ size: Int) -> Data {
    png(size, size) { c in
        c.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
        let shape = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -10 * CGFloat(size) / 1024), blur: 24 * CGFloat(size) / 1024, color: NSColor.black.withAlphaComponent(0.3).cgColor)
        c.addPath(shape); c.setFillColor(color(0x4338CA)); c.fillPath()
        c.restoreGState()
        c.addPath(shape); c.clip()
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(0x6D5DF6), color(0x3327A8)] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
        c.translateBy(x: 180, y: 160); c.scaleBy(x: 6.5, y: 6.5)
        mark(c, on: true, stem: color(0xFFFFFF), accent: color(0xFFC53D))
    }
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("Inflect-\(getpid()).iconset")
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try! appIcon(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try! appIcon(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", iconset.path, "-o", "\(out)/Icon.icns"]
try! tool.run(); tool.waitUntilExit()
try! FileManager.default.removeItem(at: iconset)

// Menu bar: 22 pt. Colors only show when the monochrome icon option is off.
for (name, on, stem, accent) in [("Status", true, 0x6D5DF6, 0xF59E0B), ("StatusEng", false, 0x8E8E93, 0x8E8E93),
                                 ("StatusHighlighted", true, 0xFFFFFF, 0xFFFFFF), ("StatusHighlightedEng", false, 0xFFFFFF, 0xFFFFFF)] {
    for (suffix, size) in [("", 22), ("@2x", 44)] {
        let data = png(size, size) { c in
            c.scaleBy(x: CGFloat(size) / 100, y: CGFloat(size) / 100)
            mark(c, on: on, stem: color(stem), accent: color(accent))
        }
        try! data.write(to: URL(fileURLWithPath: "\(out)/\(name)\(suffix).png"))
    }
}
exit(tool.terminationStatus)
