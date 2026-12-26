import AppKit

@main
enum MakeIcon {
    static func main() {
        var directory: ObjCBool = false
        guard CommandLine.arguments.count == 2,
              FileManager.default.fileExists(atPath: CommandLine.arguments[1], isDirectory: &directory),
              directory.boolValue else {
            fputs("Usage: MakeIcon <existing iconset directory>\n", stderr)
            exit(2)
        }
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        do {
            for points in [16, 32, 128, 256, 512] {
                for scale in [1, 2] {
                    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
                    let icon = render(pixels: points * scale)
                    icon.size = NSSize(width: points, height: points)
                    guard let png = icon.representation(using: .png, properties: [:]) else {
                        throw CocoaError(.fileWriteUnknown)
                    }
                    try png.write(to: output.appendingPathComponent(name), options: .atomic)
                }
            }
        } catch {
            fputs("Cannot write the AmpBull iconset: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    static func render(pixels: Int) -> NSBitmapImageRep {
        BullIcon.bitmap(pixels: pixels, canvas: 1024) { context in
            func rgb(_ hex: Int) -> CGColor {
                CGColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                        blue: CGFloat(hex & 255) / 255, alpha: 1)
            }
            func shade(_ path: CGPath, _ colors: [Int], from start: CGPoint, to end: CGPoint) {
                let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                          colors: colors.map(rgb) as CFArray, locations: nil)!
                context.saveGState()
                context.addPath(path)
                context.clip(using: .evenOdd)
                context.drawLinearGradient(gradient, start: start, end: end,
                                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                context.restoreGState()
            }

            let small = pixels <= 64
            let scale = CGFloat(pixels) / 1024
            let edge: CGFloat = small ? 64 : 100
            let tile = CGMutablePath()
            let radius = 512 - edge
            tile.move(to: CGPoint(x: 512, y: edge))
            for turn in 0..<4 {
                let t = CGAffineTransform(translationX: 512, y: 512).rotated(by: CGFloat(turn) * .pi / 2)
                    .scaledBy(x: radius, y: radius)
                tile.addLine(to: CGPoint(x: 0.36, y: -1), transform: t)
                tile.addCurve(to: CGPoint(x: 1, y: -0.36), control1: CGPoint(x: 0.88, y: -1),
                              control2: CGPoint(x: 1, y: -0.88), transform: t)
            }
            tile.closeSubpath()
            if !small {
                context.saveGState()
                context.setShadow(offset: CGSize(width: 0, height: -12 * scale), blur: 22 * scale,
                                  color: CGColor(gray: 0, alpha: 0.32))
                context.addPath(tile)
                context.fillPath()
                context.restoreGState()
            }
            shade(tile, [0x373D3C, 0x191D1C, 0x0C0D0D], from: CGPoint(x: 450, y: 90), to: CGPoint(x: 560, y: 912))
            context.addPath(tile)
            context.clip()
            if !small {
                context.setStrokeColor(CGColor(gray: 1, alpha: 0.16))
                context.setLineWidth(8)
                context.addPath(tile)
                context.strokePath()
            }

            let width: CGFloat = small ? 760 : 686
            context.translateBy(x: 512 - width / 2, y: 476 - width / 2)
            context.scaleBy(x: width / 18, y: width / 18)
            let bull = BullIcon.path(filled: true)
            if !small {
                context.saveGState()
                context.translateBy(x: 0, y: 0.22)
                context.setShadow(offset: CGSize(width: 0, height: -12 * scale), blur: 24 * scale,
                                  color: CGColor(gray: 0, alpha: 0.65))
                context.setFillColor(rgb(0x9C550B))
                context.addPath(bull)
                context.fillPath(using: .evenOdd)
                context.restoreGState()
            }
            shade(bull, [0xFFF1AB, 0xFFCE55, 0xF5A51D], from: CGPoint(x: 6, y: 2), to: CGPoint(x: 12, y: 17))
        }
    }
}
