import AppKit
import simd

/// Orthographic yarn ball. Each wrap is the intersection of parallel
/// planes with a sphere. Rotate the planes, leaving the light in world space.
final class YarnView: NSView {
    var angle: Double = 0 {
        didSet { if angle != oldValue { needsDisplay = true } }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.clear(bounds)
        let side = min(bounds.width, bounds.height)
        guard side > 0 else { return }
        let pixels = Int(ceil(convertToBacking(NSRect(x: 0, y: 0, width: side, height: side)).width))
        let rect = NSRect(x: bounds.midX - side/2, y: bounds.midY - side/2, width: side, height: side)
        if let image = Self.render(size: pixels, angle: angle) {
            context.interpolationQuality = .high
            context.draw(image, in: rect)
        }
    }

    private typealias V = SIMD3<Float>
    private static let light = simd_normalize(V(-0.58, 0.68, 0.8))
    private static let spin = simd_normalize(V(0, 0.31, 1))
    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    private struct Wrap {
        let normal: V, along: V, across: V
        let width: Float, center: Float, dye: Float, lit: Float
        init(_ direction: V, _ q: simd_quatf, _ width: Float, _ center: Float, _ dye: Float) {
            self.normal = q.act(simd_normalize(direction))
            let tangent = simd_normalize(simd_cross(direction, V(0,0,1)))
            self.along = q.act(tangent)
            self.across = simd_cross(normal, along)
            self.width = width
            self.center = center
            self.dye = dye
            self.lit = simd_dot(normal, light)
        }
    }

    private static func shade(_ p: V, wraps: [Wrap]) -> V {
        let nl = simd_dot(p, light)
        var shade: Float = 1
        for wrap in wraps {
            let d = simd_dot(p, wrap.normal)
            let offset = d - wrap.center
            let edge = abs(offset) - wrap.width
            if edge > 0 {
                shade *= min(1, 0.70 + edge * 6)
                continue
            }

            // Rounded cross-section and self-shadow at each groove.
            let strand = offset / 0.18
            let u = 2 * (strand - floor(strand)) - 1
            let v = sqrt(max(0, 1 - u*u))
            let tangent = (wrap.lit - nl*d) / sqrt(max(0.001, 1 - d*d))
            let fibre = max(0, nl*v + tangent*u)
            let diffuse = max(0, 0.46 + 0.54*nl)
            let sheen = fibre*fibre*diffuse
            // A subtle twisted ply, locked to the winding in object space.
            let phase = atan2(simd_dot(p, wrap.along), simd_dot(p, wrap.across))
            shade *= 0.968 + 0.055 * p.z * cos(36 * phase + 3.6 * u)
            shade *= wrap.dye * (0.49 + 0.51*v)
            shade *= 0.66 + 0.34*min(1, 2.9*p.z)
            let base = V(133, 34, 55) + V(136, 82, 46)*diffuse
            return (base + V(55, 71, 62)*sheen)*shade
        }
        return .zero
    }

    static func render(size: Int, angle: Double) -> CGImage? {
        let n = min(128, max(1, size))
        guard angle.isFinite, let c = CGContext(data: nil, width: n, height: n,
            bitsPerComponent: 8, bytesPerRow: n*4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
            let raw = c.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let rotation = simd_quatf(angle: Float(angle.remainder(dividingBy: 2 * .pi)), axis: spin)
        let wraps = [
            Wrap(V(-0.65, 0.76, 0.07), rotation, 0.36, 0.04, 1.0),
            Wrap(V(-0.92, -0.42, 0.21), rotation, 0.54, 0.36, 0.97),
            Wrap(V(0.98, -0.34, 0.38), rotation, 0.54, 0.36, 0.92),
            Wrap(V(0.07, 0.97, 0.20), rotation, 0.90, 0, 0.93),
            Wrap(V(0.74, -0.07, 0.66), rotation, 1.08, 0, 0.95)
        ]
        // Four coverage samples per backing pixel prevent the yarn from
        // shimmering as the arcs move across a small transparent window.
        let diameter = max(1, Float(n) - 1)
        for row in 0..<n {
            for col in 0..<n {
                var color = V.zero
                var count = 0
                for sample in 0..<4 {
                    let x = (Float(2*col + sample%2 - n) + 0.5) / diameter
                    let y = (Float(n - 2*row - sample/2) - 0.5) / diameter
                    let z2 = 1 - x*x - y*y
                    if z2 <= 0 { continue }
                    color += simd_min(V(repeating: 255), shade(V(x, y, sqrt(z2)), wraps: wraps))
                    count += 1
                }
                let i = (row*n + col)*4
                raw[i] = UInt8(color.x*0.25 + 0.5)
                raw[i+1] = UInt8(color.y*0.25 + 0.5)
                raw[i+2] = UInt8(color.z*0.25 + 0.5)
                raw[i+3] = UInt8((255*count + 2)/4)
            }
        }
        return c.makeImage()
    }
}
