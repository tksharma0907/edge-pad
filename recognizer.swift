// Matches a one-finger stroke against five fixed shapes (no rotation: up stays up).
import Foundation

enum Shape: String, CaseIterable, Identifiable {
    case tick, circle, zed, caret, ell
    var id: String { rawValue }
    var name: String {
        switch self {
        case .tick: return "Tick"
        case .circle: return "Circle"
        case .zed: return "Z"
        case .caret: return "Caret"
        case .ell: return "L"
        }
    }
    // Ideal strokes, y pointing up. Several per shape to allow either direction.
    var templates: [[CGPoint]] {
        func p(_ v: [(Double, Double)]) -> [CGPoint] { v.map { CGPoint(x: $0.0, y: $0.1) } }
        switch self {
        case .tick: return [p([(0, 0.45), (0.3, 0.1), (1, 0.9)]), p([(0, 0.55), (0.35, 0), (1, 1)])]
        case .zed: return [p([(0, 1), (1, 1), (0, 0), (1, 0)])]
        case .caret: return [p([(0, 0), (0.5, 1), (1, 0)]), p([(1, 0), (0.5, 1), (0, 0)])]
        case .ell: return [p([(0, 1), (0, 0), (0.7, 0)]), p([(0, 1), (0, 0), (1, 0)])]
        case .circle:
            // Either way round, starting from any of eight points.
            return (0..<8).flatMap { start in
                [1.0, -1.0].map { turn in
                    (0...32).map { i in
                        let a = Double(start) * .pi / 4 + turn * Double(i) / 32 * 2 * .pi
                        return CGPoint(x: cos(a), y: sin(a))
                    }
                }
            }
        }
    }
}

enum Recognizer {
    private static let samples = 48

    // Evenly spaced points, centred, scaled by the longer side (keeps proportions).
    static func normalise(_ raw: [CGPoint]) -> [CGPoint] {
        let length = zip(raw, raw.dropFirst()).reduce(0.0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        guard length > 0 else { return [] }
        let step = length / Double(samples - 1)
        var out = [raw[0]], travelled = 0.0, previous = raw[0]
        for point in raw.dropFirst() {
            var segment = hypot(point.x - previous.x, point.y - previous.y)
            while travelled + segment >= step && segment > 0 {
                let t = (step - travelled) / segment
                previous = CGPoint(x: previous.x + t * (point.x - previous.x), y: previous.y + t * (point.y - previous.y))
                out.append(previous)
                segment = hypot(point.x - previous.x, point.y - previous.y)
                travelled = 0
            }
            travelled += segment
            previous = point
        }
        while out.count < samples { out.append(raw.last!) }
        out = Array(out.prefix(samples))
        let xs = out.map(\.x), ys = out.map(\.y)
        let size = max(xs.max()! - xs.min()!, ys.max()! - ys.min()!)
        let cx = xs.reduce(0, +) / Double(samples), cy = ys.reduce(0, +) / Double(samples)
        return out.map { CGPoint(x: ($0.x - cx) / size, y: ($0.y - cy) / size) }
    }

    private static let library: [(Shape, [CGPoint])] = Shape.allCases.flatMap { s in s.templates.map { (s, normalise($0)) } }

    // How far the stroke is from being a straight line: width across its main axis over length along it.
    private static func thickness(_ p: [CGPoint]) -> Double {
        let xx = p.reduce(0.0) { $0 + $1.x * $1.x }, yy = p.reduce(0.0) { $0 + $1.y * $1.y }
        let xy = p.reduce(0.0) { $0 + $1.x * $1.y }
        let a = atan2(2 * xy, xx - yy) / 2
        let along = p.map { $0.x * cos(a) + $0.y * sin(a) }, across = p.map { $0.y * cos(a) - $0.x * sin(a) }
        return (across.max()! - across.min()!) / (along.max()! - along.min()!)
    }

    // Relaxed matching, but nothing happens when two shapes are about as close.
    static func match(_ stroke: [CGPoint]) -> Shape? {
        let points = normalise(stroke)
        guard !points.isEmpty, thickness(points) > 0.22 else { return nil }
        var best: [Shape: Double] = [:]
        for (shape, template) in library {
            let d = zip(points, template).reduce(0.0) { $0 + hypot($1.0.x - $1.1.x, $1.0.y - $1.1.y) } / Double(samples)
            best[shape] = min(best[shape] ?? .infinity, d)
        }
        let ranked = best.sorted { $0.value < $1.value }
        guard ranked[0].value < 0.17, ranked[1].value > ranked[0].value * 1.2 else { return nil }
        return ranked[0].key
    }
}
