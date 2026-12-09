import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public struct MealLedger {
    public let hostCount: Int
    public private(set) var portions: [Double]
    public var total: Double { portions.reduce(0, +) }
    public var isComplete: Bool { portions.allSatisfy { $0 >= 100 } }

    public init(hostCount: Int) {
        precondition(hostCount > 0)
        self.hostCount = hostCount
        portions = Array(repeating: 0, count: hostCount)
    }

    /// A host feeds once per frame even if both suckers are attached to it.
    public mutating func feed(hosts: Set<Int>, deltaTime: Double) {
        guard deltaTime.isFinite, deltaTime > 0 else { return }
        let amount = min(deltaTime, 1.0 / 15.0) * 25
        for host in hosts where portions.indices.contains(host) {
            portions[host] = min(100, portions[host] + amount)
            if portions[host] > 99.999999 { portions[host] = 100 }
        }
    }
}

public struct Attachment {
    public let point: CGPoint
    /// nil denotes ground; only an explicit host attachment feeds the leech.
    public let host: Int?
}

public enum SuckerGeometry {
    public static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }

    public static func attachment(near point: CGPoint, groundY: CGFloat, worldWidth: CGFloat,
                                  hosts: [CGRect], radius: CGFloat = 18,
                                  snapDistance: CGFloat = 35) -> Attachment? {
        var candidates: [Attachment] = []
        let ground = CGPoint(x: point.x, y: groundY + radius)
        // Ground must be exposed: never snap inside an expanded host collision body.
        if point.x >= radius && point.x <= worldWidth - radius,
           !hosts.contains(where: { $0.insetBy(dx: -radius, dy: -radius).contains(ground) }) {
            candidates.append(Attachment(point: ground, host: nil))
        }
        for (index, rect) in hosts.enumerated() {
            let r = rect.insetBy(dx: -radius, dy: -radius)
            let y = min(max(point.y, r.minY), r.maxY)
            let x = min(max(point.x, r.minX), r.maxX)
            // Exclude the underside, which is embedded in the ground.
            for edge in [CGPoint(x: r.minX, y: y), CGPoint(x: r.maxX, y: y), CGPoint(x: x, y: r.maxY)]
                where edge.y >= groundY + radius && edge.x >= radius && edge.x <= worldWidth - radius {
                candidates.append(Attachment(point: edge, host: index))
            }
        }
        return candidates.filter { distance(point, $0.point) <= snapDistance }
            .min { distance(point, $0.point) < distance(point, $1.point) }
    }
}
