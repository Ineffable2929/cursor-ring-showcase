import Foundation
import CoreGraphics

public struct CircleRecognizer {
    public var sensitivity: Double
    private struct Sample { let point: CGPoint; let time: TimeInterval }
    private var samples: [Sample] = []
    private var cooldownUntil: TimeInterval = 0
    public init(sensitivity: Double = 0.5) { self.sensitivity = sensitivity }
    public mutating func reset() { samples.removeAll(keepingCapacity: true) }

    public mutating func add(_ point: CGPoint, at time: TimeInterval) -> Bool {
        guard point.x.isFinite, point.y.isFinite, time.isFinite else { reset(); return false }
        guard time >= cooldownUntil else { return false }
        if let last = samples.last, time < last.time { reset() }
        samples.removeAll { time - $0.time > 1.6 }
        if let last = samples.last, hypot(point.x - last.point.x, point.y - last.point.y) < 1.5 {
            return false
        }
        samples.append(Sample(point: point, time: time))
        if samples.count > 256 { samples.removeFirst(samples.count - 256) }
        guard samples.count >= 16 else { return false }
        // Try suffixes so an ordinary movement leading into a circle doesn't spoil it.
        for start in stride(from: 0, through: samples.count - 16, by: 3) {
            let loop = samples[start...]
            guard time - loop.first!.time >= 0.2, isLoop(loop) else { continue }
            reset()
            cooldownUntil = time + 1.25
            return true
        }
        return false
    }

    private func isLoop(_ loop: ArraySlice<Sample>) -> Bool {
        let s = sensitivity.isFinite ? min(1, max(0, sensitivity)) : 0.5
        var minX = CGFloat.infinity, minY = CGFloat.infinity
        var maxX = -CGFloat.infinity, maxY = -CGFloat.infinity
        for sample in loop {
            minX = min(minX, sample.point.x); maxX = max(maxX, sample.point.x)
            minY = min(minY, sample.point.y); maxY = max(maxY, sample.point.y)
        }
        let width = maxX - minX, height = maxY - minY
        let minimumSize = 44 - s * 20
        guard min(width, height) >= minimumSize, max(width, height) <= 190,
              max(width, height) / min(width, height) <= 1.55 + s * 0.35 else { return false }
        let center = CGPoint(x: (minX + maxX) / 2, y: (minY + maxY) / 2)
        let radii: [Double] = loop.map { Double(hypot($0.point.x - center.x, $0.point.y - center.y)) }
        let radius = radii.reduce(0, +) / Double(radii.count)
        let deviation = sqrt(radii.reduce(0) { sum, value in
            let difference = value - radius
            return sum + difference * difference
        } / Double(radii.count))
        guard deviation / radius <= 0.22 + s * 0.12 else { return false }
        let first = loop.first!.point, last = loop.last!.point
        guard hypot(first.x - last.x, first.y - last.y) <= radius * (0.55 + s * 0.2) else { return false }
        var previous: CGFloat?, winding: CGFloat = 0, absoluteTurning: CGFloat = 0
        for sample in loop {
            let angle = atan2(sample.point.y - center.y, sample.point.x - center.x)
            if let previous {
                var delta = angle - previous
                while delta > .pi { delta -= .pi * 2 }
                while delta < -.pi { delta += .pi * 2 }
                // A large jump across the ring is not a smoothly drawn loop.
                guard abs(delta) < 0.8 else { return false }
                winding += delta
                absoluteTurning += abs(delta)
            }
            previous = angle
        }
        return abs(winding) >= 5.55 && absoluteTurning < 8.5
            && abs(winding) / max(absoluteTurning, 0.001) >= 0.87
    }
}
