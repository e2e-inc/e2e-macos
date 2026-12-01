import SwiftUI

/// Procedurally drawn "photos" so the mock backend can ship rich media without bundling assets.
struct ArtworkView: View {
    let artwork: MockArtwork

    var body: some View {
        Canvas(rendersAsynchronously: true) { context, size in
            ArtworkPainter.paint(artwork, in: &context, size: size)
        }
        .accessibilityLabel(Text("Photo: \(artwork.title)"))
    }
}

struct MediaView: View {
    let media: MediaAttachment

    var body: some View {
        if let data = media.imageData, let image = Platform.image(from: data) {
            Image(platformImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ArtworkView(artwork: media.artwork ?? .lake)
        }
    }
}

private enum ArtworkPainter {
    static func paint(_ artwork: MockArtwork, in context: inout GraphicsContext, size: CGSize) {
        switch artwork {
        case .sunset: sunset(&context, size)
        case .ocean: ocean(&context, size)
        case .city: city(&context, size)
        case .forest: forest(&context, size)
        case .dunes: dunes(&context, size)
        case .aurora: aurora(&context, size)
        case .lake: lake(&context, size)
        case .blossom: blossom(&context, size)
        }
    }

    // MARK: Primitives

    static func sky(_ context: inout GraphicsContext, _ size: CGSize, _ colors: [Color]) {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height))
        )
    }

    static func sun(_ context: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - radius * 3, y: center.y - radius * 3, width: radius * 6, height: radius * 6)),
            with: .radialGradient(Gradient(colors: [color.opacity(0.55), color.opacity(0)]), center: center, startRadius: radius * 0.5, endRadius: radius * 3)
        )
        context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
    }

    static func ridge(_ context: inout GraphicsContext, _ size: CGSize, base: CGFloat, amplitude: CGFloat, peaks: Int, seed: UInt64, colors: [Color], smooth: Bool = false) -> [CGPoint] {
        var generator = SeededGenerator(seed: seed)
        var points: [CGPoint] = []
        let step = size.width / CGFloat(peaks)
        for index in 0...peaks {
            let jitter = CGFloat.random(in: -0.3...0.3, using: &generator) * step
            let x = CGFloat(index) * step + (index == 0 || index == peaks ? 0 : jitter)
            let up = index % 2 == 0 ? CGFloat.random(in: 0.0...0.45, using: &generator) : CGFloat.random(in: 0.55...1.0, using: &generator)
            points.append(CGPoint(x: x, y: size.height * base - up * amplitude * size.height))
        }
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        path.addLine(to: points[0])
        if smooth {
            for index in 1..<points.count {
                let previous = points[index - 1]
                let point = points[index]
                let mid = CGPoint(x: (previous.x + point.x) / 2, y: (previous.y + point.y) / 2)
                path.addQuadCurve(to: mid, control: previous)
                if index == points.count - 1 { path.addQuadCurve(to: point, control: mid) }
            }
        } else {
            for point in points.dropFirst() { path.addLine(to: point) }
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()
        let top = points.map(\.y).min() ?? 0
        context.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: size.height)))
        return points
    }

    static func stars(_ context: inout GraphicsContext, _ size: CGSize, count: Int, maxY: CGFloat, seed: UInt64) {
        var generator = SeededGenerator(seed: seed)
        for _ in 0..<count {
            let x = CGFloat.random(in: 0...size.width, using: &generator)
            let y = CGFloat.random(in: 0...(size.height * maxY), using: &generator)
            let r = CGFloat.random(in: 0.4...1.4, using: &generator) * max(1, size.width / 300)
            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(Double.random(in: 0.4...0.95, using: &generator))))
        }
    }

    static func pine(_ context: inout GraphicsContext, x: CGFloat, baseY: CGFloat, height: CGFloat, color: Color) {
        let width = height * 0.42
        for tier in 0..<3 {
            let tierTop = baseY - height + CGFloat(tier) * height * 0.22
            let tierBottom = tierTop + height * 0.48
            let tierWidth = width * (0.55 + CGFloat(tier) * 0.25)
            var path = Path()
            path.move(to: CGPoint(x: x, y: tierTop))
            path.addLine(to: CGPoint(x: x + tierWidth / 2, y: tierBottom))
            path.addLine(to: CGPoint(x: x - tierWidth / 2, y: tierBottom))
            path.closeSubpath()
            context.fill(path, with: .color(color))
        }
        context.fill(Path(CGRect(x: x - height * 0.025, y: baseY - height * 0.1, width: height * 0.05, height: height * 0.12)), with: .color(color))
    }

    // MARK: Scenes

    static func sunset(_ context: inout GraphicsContext, _ size: CGSize) {
        sky(&context, size, [Color(hex: 0x2E1760), Color(hex: 0xA23B72), Color(hex: 0xF18F01), Color(hex: 0xFFD166)])
        sun(&context, center: CGPoint(x: size.width * 0.62, y: size.height * 0.58), radius: size.width * 0.09, color: Color(hex: 0xFFE8A3))
        _ = ridge(&context, size, base: 0.72, amplitude: 0.22, peaks: 6, seed: 11, colors: [Color(hex: 0x8E3B6E), Color(hex: 0x5B2A5C)])
        _ = ridge(&context, size, base: 0.84, amplitude: 0.2, peaks: 5, seed: 23, colors: [Color(hex: 0x4A1F4F), Color(hex: 0x2B1236)])
        _ = ridge(&context, size, base: 0.98, amplitude: 0.16, peaks: 4, seed: 37, colors: [Color(hex: 0x1E0B26), Color(hex: 0x12061A)], smooth: true)
    }

    static func ocean(_ context: inout GraphicsContext, _ size: CGSize) {
        sky(&context, size, [Color(hex: 0x6CC3E8), Color(hex: 0xB7E3F0), Color(hex: 0xFFD9B8)])
        sun(&context, center: CGPoint(x: size.width * 0.3, y: size.height * 0.5), radius: size.width * 0.07, color: Color(hex: 0xFFF1D6))
        let horizon = size.height * 0.56
        context.fill(
            Path(CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon)),
            with: .linearGradient(Gradient(colors: [Color(hex: 0x2A9DB5), Color(hex: 0x0B5D7A), Color(hex: 0x053B50)]), startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: size.height))
        )
        for line in 0..<9 {
            let y = horizon + CGFloat(line + 1) * (size.height - horizon) / 10
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y))
            let amplitude = 2 + CGFloat(line) * 0.9
            var x: CGFloat = 0
            while x <= size.width {
                path.addLine(to: CGPoint(x: x, y: y + sin(x / (14 + CGFloat(line) * 3) + CGFloat(line)) * amplitude))
                x += 4
            }
            context.stroke(path, with: .color(.white.opacity(0.18 - Double(line) * 0.012)), lineWidth: 1.2)
        }
        context.fill(
            Path(CGRect(x: size.width * 0.27, y: horizon, width: size.width * 0.06, height: size.height - horizon)),
            with: .linearGradient(Gradient(colors: [Color(hex: 0xFFF1D6).opacity(0.7), .clear]), startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: size.height))
        )
        var sail = Path()
        let boatX = size.width * 0.7
        sail.move(to: CGPoint(x: boatX, y: horizon - size.height * 0.12))
        sail.addLine(to: CGPoint(x: boatX + size.width * 0.05, y: horizon - size.height * 0.015))
        sail.addLine(to: CGPoint(x: boatX - size.width * 0.01, y: horizon - size.height * 0.015))
        sail.closeSubpath()
        context.fill(sail, with: .color(.white.opacity(0.92)))
        context.fill(Path(roundedRect: CGRect(x: boatX - size.width * 0.03, y: horizon - size.height * 0.015, width: size.width * 0.1, height: size.height * 0.018), cornerRadius: 3), with: .color(Color(hex: 0x23313A)))
    }

    static func city(_ context: inout GraphicsContext, _ size: CGSize) {
        sky(&context, size, [Color(hex: 0x0B1026), Color(hex: 0x2B1B5A), Color(hex: 0xB8336A)])
        stars(&context, size, count: 70, maxY: 0.45, seed: 5)
        sun(&context, center: CGPoint(x: size.width * 0.78, y: size.height * 0.18), radius: size.width * 0.045, color: Color(hex: 0xF5F3CE))
        var generator = SeededGenerator(seed: 99)
        for layer in 0..<2 {
            var x: CGFloat = -10
            while x < size.width {
                let width = CGFloat.random(in: 0.06...0.13, using: &generator) * size.width
                let height = CGFloat.random(in: (layer == 0 ? 0.3 : 0.15)...(layer == 0 ? 0.62 : 0.42), using: &generator) * size.height
                let rect = CGRect(x: x, y: size.height - height, width: width - 3, height: height)
                context.fill(Path(rect), with: .color(layer == 0 ? Color(hex: 0x1B1640) : Color(hex: 0x0D0A20)))
                let cols = Int(rect.width / 7)
                let rows = Int(rect.height / 10)
                if cols > 0 && rows > 0 {
                    for row in 0..<rows {
                        for col in 0..<cols where Int.random(in: 0..<5, using: &generator) == 0 {
                            let window = CGRect(x: rect.minX + 3 + CGFloat(col) * 7, y: rect.minY + 5 + CGFloat(row) * 10, width: 3, height: 4)
                            context.fill(Path(window), with: .color(Color(hex: layer == 0 ? 0xFFD27F : 0xFFB347).opacity(layer == 0 ? 0.55 : 0.9)))
                        }
                    }
                }
                x += width
            }
        }
    }

    static func forest(_ context: inout GraphicsContext, _ size: CGSize) {
        sky(&context, size, [Color(hex: 0xCFE8D5), Color(hex: 0xE9F2E3), Color(hex: 0xA7C9A9)])
        sun(&context, center: CGPoint(x: size.width * 0.7, y: size.height * 0.22), radius: size.width * 0.06, color: Color(hex: 0xFFFBEA))
        _ = ridge(&context, size, base: 0.6, amplitude: 0.18, peaks: 5, seed: 3, colors: [Color(hex: 0x8DB59A), Color(hex: 0x9EC2A5)], smooth: true)
        let layers: [(Color, CGFloat, ClosedRange<CGFloat>, UInt64)] = [
            (Color(hex: 0x5E8F6D), 0.7, 0.18...0.26, 1),
            (Color(hex: 0x3A6B4C), 0.85, 0.25...0.36, 2),
            (Color(hex: 0x1F4430), 1.02, 0.34...0.5, 3),
        ]
        for (color, base, heights, seed) in layers {
            var generator = SeededGenerator(seed: seed)
            var x: CGFloat = -10
            while x < size.width + 20 {
                let height = CGFloat.random(in: heights, using: &generator) * size.height
                pine(&context, x: x, baseY: size.height * base, height: height, color: color)
                x += CGFloat.random(in: 0.05...0.1, using: &generator) * size.width
            }
            context.fill(Path(CGRect(x: 0, y: size.height * base - 1, width: size.width, height: size.height)), with: .color(color))
        }
    }

    static func dunes(_ context: inout GraphicsContext, _ size: CGSize) {
        sky(&context, size, [Color(hex: 0xF7C59F), Color(hex: 0xFCE3C4), Color(hex: 0xFFF4E1)])
        sun(&context, center: CGPoint(x: size.width * 0.25, y: size.height * 0.3), radius: size.width * 0.08, color: Color(hex: 0xFFFFFF))
        _ = ridge(&context, size, base: 0.66, amplitude: 0.14, peaks: 3, seed: 8, colors: [Color(hex: 0xE9A66B), Color(hex: 0xD98D4F)], smooth: true)
        _ = ridge(&context, size, base: 0.8, amplitude: 0.16, peaks: 3, seed: 18, colors: [Color(hex: 0xD27B3E), Color(hex: 0xB9612C)], smooth: true)
        _ = ridge(&context, size, base: 0.98, amplitude: 0.18, peaks: 2, seed: 28, colors: [Color(hex: 0xA44F22), Color(hex: 0x7F3A17)], smooth: true)
        var generator = SeededGenerator(seed: 4)
        for index in 0..<3 {
            let x = size.width * (0.55 + CGFloat(index) * 0.06)
            let y = size.height * (0.66 + CGFloat.random(in: -0.01...0.01, using: &generator))
            context.fill(Path(ellipseIn: CGRect(x: x, y: y - 6, width: 9, height: 6)), with: .color(Color(hex: 0x5A2E12)))
            context.fill(Path(CGRect(x: x + 1, y: y, width: 1.5, height: 5)), with: .color(Color(hex: 0x5A2E12)))
            context.fill(Path(CGRect(x: x + 6, y: y, width: 1.5, height: 5)), with: .color(Color(hex: 0x5A2E12)))
        }
    }

    static func aurora(_ context: inout GraphicsContext, _ size: CGSize) {
        sky(&context, size, [Color(hex: 0x020B1A), Color(hex: 0x0A2240), Color(hex: 0x123B4A)])
        stars(&context, size, count: 110, maxY: 0.7, seed: 77)
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: max(10, size.width * 0.05)))
            let bands: [(Color, CGFloat, CGFloat)] = [(Color(hex: 0x3DFFB0), 0.28, 0), (Color(hex: 0x00E0FF), 0.36, 1.4), (Color(hex: 0x9D6BFF), 0.2, 2.6)]
            for (color, y, phase) in bands {
                var path = Path()
                var x: CGFloat = -20
                path.move(to: CGPoint(x: x, y: size.height * y))
                while x <= size.width + 20 {
                    path.addLine(to: CGPoint(x: x, y: size.height * y + sin(x / size.width * 5 + phase) * size.height * 0.08))
                    x += 6
                }
                layer.stroke(path, with: .color(color.opacity(0.75)), lineWidth: size.height * 0.09)
            }
        }
        _ = ridge(&context, size, base: 0.82, amplitude: 0.22, peaks: 7, seed: 41, colors: [Color(hex: 0x0E1E2C), Color(hex: 0x061018)])
        _ = ridge(&context, size, base: 1.0, amplitude: 0.1, peaks: 4, seed: 51, colors: [Color(hex: 0xDDE7F0), Color(hex: 0xA9BCCB)], smooth: true)
    }

    static func lake(_ context: inout GraphicsContext, _ size: CGSize) {
        sky(&context, size, [Color(hex: 0x5AA9E6), Color(hex: 0xA9D6F5), Color(hex: 0xE8F4FB)])
        let waterline = size.height * 0.62
        var upper = context
        upper.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: waterline)))
        let mountainSize = CGSize(width: size.width, height: waterline)
        let points = ridge(&upper, mountainSize, base: 1.0, amplitude: 0.62, peaks: 6, seed: 64, colors: [Color(hex: 0x5D6F8A), Color(hex: 0x34465E)])
        for point in points where point.y < waterline * 0.6 {
            var cap = Path()
            cap.move(to: point)
            cap.addLine(to: CGPoint(x: point.x + size.width * 0.05, y: point.y + waterline * 0.12))
            cap.addLine(to: CGPoint(x: point.x - size.width * 0.05, y: point.y + waterline * 0.12))
            cap.closeSubpath()
            upper.fill(cap, with: .color(.white.opacity(0.9)))
        }
        _ = ridge(&upper, mountainSize, base: 1.0, amplitude: 0.25, peaks: 9, seed: 9, colors: [Color(hex: 0x2F5D46), Color(hex: 0x1D3F2E)])

        context.fill(
            Path(CGRect(x: 0, y: waterline, width: size.width, height: size.height - waterline)),
            with: .linearGradient(Gradient(colors: [Color(hex: 0x3F7FA6), Color(hex: 0x1C4A68)]), startPoint: CGPoint(x: 0, y: waterline), endPoint: CGPoint(x: 0, y: size.height))
        )
        var reflection = context
        reflection.opacity = 0.35
        reflection.clip(to: Path(CGRect(x: 0, y: waterline, width: size.width, height: size.height - waterline)))
        reflection.translateBy(x: 0, y: waterline * 2)
        reflection.scaleBy(x: 1, y: -1)
        _ = ridge(&reflection, mountainSize, base: 1.0, amplitude: 0.62, peaks: 6, seed: 64, colors: [Color(hex: 0x5D6F8A), Color(hex: 0x34465E)])
        _ = ridge(&reflection, mountainSize, base: 1.0, amplitude: 0.25, peaks: 9, seed: 9, colors: [Color(hex: 0x2F5D46), Color(hex: 0x1D3F2E)])
        for line in 0..<6 {
            let y = waterline + CGFloat(line + 1) * (size.height - waterline) / 7
            context.stroke(Path(CGRect(x: size.width * 0.1, y: y, width: size.width * 0.8, height: 0.5)), with: .color(.white.opacity(0.15)), lineWidth: 0.8)
        }
    }

    static func blossom(_ context: inout GraphicsContext, _ size: CGSize) {
        sky(&context, size, [Color(hex: 0xBFE3FF), Color(hex: 0xF3E6F7), Color(hex: 0xFFE4EC)])
        var generator = SeededGenerator(seed: 12)
        var branch = Path()
        branch.move(to: CGPoint(x: -10, y: size.height * 0.18))
        branch.addCurve(to: CGPoint(x: size.width * 0.85, y: size.height * 0.62), control1: CGPoint(x: size.width * 0.35, y: size.height * 0.05), control2: CGPoint(x: size.width * 0.5, y: size.height * 0.6))
        branch.move(to: CGPoint(x: size.width * 0.38, y: size.height * 0.26))
        branch.addCurve(to: CGPoint(x: size.width * 0.62, y: size.height * 0.9), control1: CGPoint(x: size.width * 0.5, y: size.height * 0.45), control2: CGPoint(x: size.width * 0.45, y: size.height * 0.7))
        branch.move(to: CGPoint(x: size.width * 0.2, y: size.height * 0.16))
        branch.addCurve(to: CGPoint(x: size.width * 0.35, y: size.height * 0.02), control1: CGPoint(x: size.width * 0.25, y: size.height * 0.1), control2: CGPoint(x: size.width * 0.3, y: size.height * 0.05))
        context.stroke(branch, with: .color(Color(hex: 0x4A3226)), style: StrokeStyle(lineWidth: max(3, size.width * 0.018), lineCap: .round))
        for _ in 0..<90 {
            let t = CGFloat.random(in: 0...1, using: &generator)
            let path = Int.random(in: 0..<3, using: &generator)
            let base: CGPoint
            switch path {
            case 0: base = CGPoint(x: -10 + t * size.width * 0.95, y: size.height * (0.18 + 0.44 * t * t) - sin(t * .pi) * size.height * 0.12)
            case 1: base = CGPoint(x: size.width * (0.38 + 0.24 * t), y: size.height * (0.26 + 0.64 * t))
            default: base = CGPoint(x: size.width * (0.2 + 0.15 * t), y: size.height * (0.16 - 0.14 * t))
            }
            let offset = CGPoint(x: CGFloat.random(in: -0.06...0.06, using: &generator) * size.width, y: CGFloat.random(in: -0.06...0.06, using: &generator) * size.height)
            let radius = CGFloat.random(in: 0.012...0.03, using: &generator) * size.width
            let center = CGPoint(x: base.x + offset.x, y: base.y + offset.y)
            let pink = [Color(hex: 0xFFB7C9), Color(hex: 0xFF8FB1), Color(hex: 0xFFD1DC), Color.white].randomElement(using: &generator)!
            context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(pink.opacity(0.95)))
            context.fill(Path(ellipseIn: CGRect(x: center.x - radius * 0.3, y: center.y - radius * 0.3, width: radius * 0.6, height: radius * 0.6)), with: .color(Color(hex: 0xD6336C).opacity(0.7)))
        }
    }
}
