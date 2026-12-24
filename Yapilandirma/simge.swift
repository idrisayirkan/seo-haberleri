// Uygulama simgesini çizer: katlanmış gazete sayfası, kiremit manşet. Çalıştır: swift Yapilandirma/simge.swift
import AppKit
let dizin = "Uygulama/Assets.xcassets/AppIcon.appiconset"
try FileManager.default.createDirectory(atPath: dizin, withIntermediateDirectories: true)
func ciz(_ px: Int) -> Data {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()
    func kutu(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ k: CGFloat, _ c: NSColor) { c.setFill(); NSBezierPath(roundedRect: NSRect(x: x, y: 1024 - y - h, width: w, height: h), xRadius: k, yRadius: k).fill() }
    let kirmizi = NSColor(srgbRed: 0.80, green: 0.42, blue: 0.29, alpha: 1), murekkep = NSColor(srgbRed: 0.122, green: 0.118, blue: 0.114, alpha: 1), gri = NSColor(srgbRed: 0.78, green: 0.765, blue: 0.72, alpha: 1)
    let zemin = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: NSColor(srgbRed: 0.98, green: 0.976, blue: 0.961, alpha: 1), ending: NSColor(srgbRed: 0.941, green: 0.933, blue: 0.902, alpha: 1))!.draw(in: zemin, angle: -90)
    zemin.addClip()
    kutu(100, 100, 824, 214, 0, kirmizi)
    ("SEO" as NSString).draw(at: NSPoint(x: 212, y: 1024 - 306), withAttributes: [.font: NSFont.systemFont(ofSize: 168, weight: .heavy), .foregroundColor: NSColor.white, .kern: 2])
    kutu(220, 390, 584, 62, 10, murekkep); kutu(220, 478, 420, 62, 10, murekkep)
    kutu(220, 606, 270, 206, 14, kirmizi)
    for i in 0..<4 { kutu(534, 606 + CGFloat(i) * 56, i == 3 ? 180 : 270, 34, 8, gri) }
    NSGraphicsContext.current?.flushGraphics()
    return r.representation(using: .png, properties: [:])!
}
var g: [String] = []
for b in [16, 32, 128, 256, 512] { for o in [1, 2] {
    let ad = "simge_\(b)x\(o).png"; try ciz(b * o).write(to: URL(fileURLWithPath: "\(dizin)/\(ad)"))
    g.append("{\"idiom\":\"mac\",\"size\":\"\(b)x\(b)\",\"scale\":\"\(o)x\",\"filename\":\"\(ad)\"}") } }
try "{\"images\":[\(g.joined(separator: ","))],\"info\":{\"author\":\"xcode\",\"version\":1}}".write(toFile: "\(dizin)/Contents.json", atomically: true, encoding: .utf8)
