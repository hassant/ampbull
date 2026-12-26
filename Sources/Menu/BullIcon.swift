import AppKit

enum BullIcon {
    static let active = template(filled: true)
    static let released = template(filled: false)

    private static func template(filled: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18))
        let head = path(filled: filled)
        for scale in [1, 2] {
            let rep = bitmap(pixels: 18 * scale, canvas: 18) { context in
                context.addPath(head)
                context.fillPath(using: .evenOdd)
            }
            rep.size = image.size
            image.addRepresentation(rep)
        }
        image.isTemplate = true
        return image
    }

    // Both the menu template and the iconset use a top-left origin.
    static func bitmap(pixels: Int, canvas: CGFloat, draw: (CGContext) -> Void) -> NSBitmapImageRep {
        let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let scale = CGFloat(pixels) / canvas
        context.translateBy(x: 0, y: CGFloat(pixels))
        context.scaleBy(x: scale, y: -scale)
        draw(context)
        return NSBitmapImageRep(cgImage: context.makeImage()!)
    }

    // Draw half on the 18-point pixel grid. The mirrored cutouts use the even-odd fill rule.
    static func path(filled: Bool) -> CGPath {
        let half = CGMutablePath()
        func move(_ x: CGFloat, _ y: CGFloat) { half.move(to: CGPoint(x: x, y: y)) }
        func line(_ x: CGFloat, _ y: CGFloat) { half.addLine(to: CGPoint(x: x, y: y)) }
        func curve(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ x: CGFloat, _ y: CGFloat) {
            half.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
        }

        move(9, 3.6)
        line(6.6, 3.6)
        curve(5.5, 3.6, 5, 4.25, 4.7, 4.8)
        curve(2.6, 4.6, 1.4, 3.3, 0.2, 1.4)
        curve(0, 4.1, 0.9, 6.2, 3.9, 7)
        line(4, 8)
        line(0.9, 7.95)
        curve(2, 10.1, 2.9, 10.4, 4.3, 10.2)
        line(5.35, 12)
        curve(4, 14.2, 4.9, 16.9, 7, 16.9)
        line(9, 16.9)
        half.closeSubpath()

        if filled {
            move(4.85, 7.12)
            line(8, 8.48)
            line(7.85, 9.72)
            curve(6.1, 9.65, 5.4, 9.2, 4.85, 7.12)
        } else {
            move(9, 5)
            line(6.6, 5)
            curve(4.9, 5.4, 5.2, 8.5, 6.95, 10.9)
            line(9, 10.7)
        }
        half.closeSubpath()

        move(9, 12)
        line(7.4, 12)
        curve(5.5, 12.2, 5.2, 15.6, 7.4, 15.6)
        line(9, 15.6)
        half.closeSubpath()
        half.addEllipse(in: CGRect(x: 6.8, y: 13, width: 1.4, height: 1.6))

        let head = CGMutablePath()
        head.addPath(half)
        head.addPath(half, transform: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 18, ty: 0))
        return head
    }
}
