import AppKit
import CoreImage
import ImageIO

let args = CommandLine.arguments
let (iconPath, phonePath, duoPath, outPath) = (args[1], args[2], args[3], args[4])
let W = args.count > 5 ? Int(args[5])! : 3840
let H = args.count > 6 ? Int(args[6])! : 1646
let tall = H > 2000

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
let size = CGSize(width: W, height: H)

let bg = NSGradient(colors: [NSColor(white: 0.13, alpha: 1), NSColor(white: 0.05, alpha: 1)])!
bg.draw(in: NSRect(origin: .zero, size: size), angle: -90)

var rng = SystemRandomNumberGenerator()
for _ in 0 ..< 700 {
    let r = CGFloat.random(in: 1 ... 4.5, using: &rng)
    NSColor(white: 1, alpha: CGFloat.random(in: 0.08 ... 0.55, using: &rng)).setFill()
    NSBezierPath(ovalIn: NSRect(x: .random(in: 0 ... CGFloat(W), using: &rng), y: .random(in: 0 ... CGFloat(H), using: &rng), width: r, height: r)).fill()
}

func drawShot(_ path: String, height: CGFloat, origin: CGPoint, radius: CGFloat) {
    guard let img = NSImage(contentsOfFile: path), let rep = img.representations.first else { return }
    let w = height * CGFloat(rep.pixelsWide) / CGFloat(rep.pixelsHigh)
    let rect = NSRect(x: origin.x, y: origin.y, width: w, height: height)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 90, color: NSColor.black.withAlphaComponent(0.75).cgColor)
    NSColor(white: 0.02, alpha: 1).setFill()
    NSBezierPath(roundedRect: rect.insetBy(dx: -14, dy: -14), xRadius: radius + 14, yRadius: radius + 14).fill()
    ctx.restoreGState()
    ctx.saveGState()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).addClip()
    img.draw(in: rect)
    ctx.restoreGState()
    NSColor(white: 1, alpha: 0.18).setStroke()
    let border = NSBezierPath(roundedRect: rect.insetBy(dx: -14, dy: -14), xRadius: radius + 14, yRadius: radius + 14)
    border.lineWidth = 3
    border.stroke()
}

if tall {
    drawShot(duoPath, height: 1260, origin: CGPoint(x: 1780, y: 760), radius: 70)
    drawShot(phonePath, height: 2120, origin: CGPoint(x: 2760, y: 220), radius: 130)
} else {
    drawShot(duoPath, height: 1080, origin: CGPoint(x: 1930, y: 330), radius: 60)
    drawShot(phonePath, height: 1330, origin: CGPoint(x: 3080, y: 150), radius: 90)
}

if let raw = CIImage(contentsOf: URL(fileURLWithPath: iconPath)),
   let darkened = CIFilter(name: "CIColorControls", parameters: [kCIInputImageKey: raw, kCIInputBrightnessKey: -0.12, kCIInputContrastKey: 1.6])?.outputImage,
   let masked = CIFilter(name: "CIMaskToAlpha", parameters: [kCIInputImageKey: darkened])?.outputImage,
   let cg = CIContext().createCGImage(masked, from: raw.extent) {
    let icon = NSImage(cgImage: cg, size: NSSize(width: 1024, height: 1024))
    let side: CGFloat = tall ? 1480 : 1180
    let src = NSRect(x: 40, y: 220, width: 944, height: 584)
    let dst = NSRect(x: tall ? 200 : 190, y: tall ? 1350 : 680, width: side, height: side * src.height / src.width)
    icon.draw(in: dst, from: src, operation: .sourceOver, fraction: 1)
}

let para = NSMutableParagraphStyle(); para.lineSpacing = 18
let taglineText = tall ? "Cards, decks,\ncollection and loans\nfor Star Wars: Destiny." : "Cards, decks, collection and loans\nfor Star Wars: Destiny."
let tagline = NSAttributedString(string: taglineText, attributes: [
    .font: NSFont.systemFont(ofSize: tall ? 116 : 92, weight: .semibold), .foregroundColor: NSColor.white, .paragraphStyle: para
])
tagline.draw(at: CGPoint(x: 210, y: tall ? 560 : 250))

NSGraphicsContext.restoreGraphicsState()
let opaque = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
opaque.draw(rep.cgImage!, in: CGRect(x: 0, y: 0, width: W, height: H))
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outPath) as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, opaque.makeImage()!, nil)
CGImageDestinationFinalize(dest)
print("wrote \(outPath) \(rep.pixelsWide)x\(rep.pixelsHigh)")
