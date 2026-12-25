import Foundation
import CoreGraphics

public enum Treemap {
    /// Squarify a descending sequence. Start a new strip when another tile
    /// would make the worst aspect ratio in the current strip less square.
    public static func rectangles(_ weights: [Int64], in bounds: CGRect) -> [CGRect] {
        let total = weights.reduce(0.0) { $0 + Double(max(0, $1)) }
        guard total > 0, bounds.width > 0, bounds.height > 0 else { return [] }
        let scale = bounds.width * bounds.height / total
        let areas = weights.map { Double(max(0, $0)) * scale }
        var output: [CGRect] = []
        var remaining = bounds
        var start = 0
        while start < areas.count, areas[start] > 0, remaining.width > 0, remaining.height > 0 {
            let vertical = remaining.width >= remaining.height
            let side = min(remaining.width, remaining.height)
            var end = start
            var sum = 0.0, worst = Double.infinity
            while end < areas.count && areas[end] > 0 {
                let candidate = sum + areas[end]
                let ratio = candidate * candidate / (side * side)
                let score = max(areas[start] / ratio, ratio / areas[end])
                if score > worst { break }
                worst = score
                sum = candidate
                end += 1
            }
            let last = end == areas.count || areas[end] == 0
            let long = max(remaining.width, remaining.height)
            let strip = last ? long : min(long, sum / side)
            var offset = 0.0
            for i in start..<end {
                let length = i == end - 1 ? side - offset : min(side - offset, side * areas[i] / sum)
                if vertical {
                    output.append(CGRect(x: remaining.minX, y: remaining.minY + offset, width: strip, height: length))
                } else {
                    output.append(CGRect(x: remaining.minX + offset, y: remaining.minY, width: length, height: strip))
                }
                offset += length
            }
            remaining = remaining.divided(atDistance: strip, from: vertical ? .minXEdge : .minYEdge).remainder
            start = end
        }
        return output
    }
}
