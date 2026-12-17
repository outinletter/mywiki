// 앱 아이콘(돋보기 + 북마크) 생성: swift docs/icon-search.swift
import AppKit

let size = 1024
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.translateBy(x: 0, y: CGFloat(size)); ctx.scaleBy(x: 1, y: -1)   // 왼쪽 위 원점

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}
let navy = CGGradient(colorsSpace: nil, colors: [color(0x2d3a6e), color(0x121733)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(navy, start: .zero, end: CGPoint(x: size, y: size), options: [])

// 손잡이
ctx.setStrokeColor(color(0xffffff)); ctx.setLineCap(.round); ctx.setLineWidth(112)
ctx.move(to: CGPoint(x: 660, y: 660)); ctx.addLine(to: CGPoint(x: 820, y: 820)); ctx.strokePath()
// 렌즈
let lens = CGRect(x: 190, y: 190, width: 540, height: 540)
ctx.setFillColor(color(0x3a4a8c)); ctx.fillEllipse(in: lens)
ctx.setStrokeColor(color(0xffffff)); ctx.setLineWidth(70); ctx.strokeEllipse(in: lens)
// 글줄
ctx.setFillColor(color(0xffffff))
for (y, w) in [(385.0, 170.0), (458, 250), (531, 200)] {
    ctx.addPath(CGPath(roundedRect: CGRect(x: 335, y: y, width: w, height: 34), cornerWidth: 17, cornerHeight: 17, transform: nil))
    ctx.fillPath()
}
// 북마크 (렌즈 위에 얹음)
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 24, color: CGColor(srgbRed: 0.07, green: 0.05, blue: 0.2, alpha: 0.4))
ctx.setFillColor(color(0xff9f5a))
ctx.addLines(between: [CGPoint(x: 540, y: 150), CGPoint(x: 660, y: 150), CGPoint(x: 660, y: 370),
                       CGPoint(x: 600, y: 325), CGPoint(x: 540, y: 370)])
ctx.closePath(); ctx.fillPath()

let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
try! png.write(to: URL(fileURLWithPath: "MyWiki/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"))
