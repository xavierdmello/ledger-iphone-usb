// Draws the Ledger USB app icon (1024x1024, no alpha). Run: swift design/make_icon.swift <out.png>
import CoreGraphics
import ImageIO
import Foundation
import UniformTypeIdentifiers

let n = 1024
let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.translateBy(x: 0, y: CGFloat(n)); ctx.scaleBy(x: 1, y: -1)  // top-left origin, like SVG
ctx.setFillColor(CGColor(gray: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: n, height: n))
ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.setStrokeColor(CGColor(gray: 1, alpha: 1))

// Ledger-style corner brackets
let (i, len, t): (CGFloat, CGFloat, CGFloat) = (150, 240, 60)
let far = CGFloat(n) - i
for r in [CGRect(x: i, y: i, width: len, height: t), CGRect(x: i, y: i, width: t, height: len),
          CGRect(x: far - len, y: i, width: len, height: t), CGRect(x: far - t, y: i, width: t, height: len),
          CGRect(x: i, y: far - t, width: len, height: t), CGRect(x: i, y: far - len, width: t, height: len),
          CGRect(x: far - len, y: far - t, width: len, height: t), CGRect(x: far - t, y: far - len, width: t, height: len)] {
    ctx.fill(r)
}

// USB symbol
ctx.setLineWidth(30); ctx.setLineCap(.round); ctx.setLineJoin(.round)
func line(_ pts: [(CGFloat, CGFloat)]) {
    ctx.beginPath(); ctx.addLines(between: pts.map { CGPoint(x: $0.0, y: $0.1) }); ctx.strokePath()
}
line([(512, 350), (512, 680)])
line([(512, 600), (410, 510), (410, 450)])
line([(512, 555), (614, 465), (614, 425)])
ctx.beginPath(); ctx.move(to: CGPoint(x: 512, y: 270)); ctx.addLine(to: CGPoint(x: 462, y: 355))
ctx.addLine(to: CGPoint(x: 562, y: 355)); ctx.closePath(); ctx.fillPath()
ctx.fillEllipse(in: CGRect(x: 512 - 46, y: 705 - 46, width: 92, height: 92))
ctx.fillEllipse(in: CGRect(x: 410 - 34, y: 425 - 34, width: 68, height: 68))
ctx.fill(CGRect(x: 582, y: 365, width: 64, height: 64))

let url = URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL
let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil); CGImageDestinationFinalize(dest)
