import Foundation
import CoreGraphics

public enum RingGeometry {
    public static func origin(pointer: CGPoint, size: CGFloat, visibleFrame: CGRect) -> CGPoint {
        CGPoint(x: max(visibleFrame.minX, min(pointer.x - size / 2, visibleFrame.maxX - size)),
                y: max(visibleFrame.minY, min(pointer.y - size / 2, visibleFrame.maxY - size)))
    }
    public static func iconCenter(index: Int, count: Int, radius: CGFloat, center: CGPoint) -> CGPoint {
        guard count > 0 else { return center }
        let angle = Double(index) / Double(count) * .pi * 2 - .pi / 2
        return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
    }
}
