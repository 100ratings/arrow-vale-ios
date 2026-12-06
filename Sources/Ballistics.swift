import Foundation
import simd

struct ArrowFlight {
    var position: SIMD3<Float>
    var velocity: SIMD3<Float>
    var age: Float = 0

    mutating func advance(by dt: Float, wind: Float) {
        let acceleration = SIMD3<Float>(wind, -9.81, 0)
        position += velocity * dt + acceleration * (0.5 * dt * dt)
        velocity += acceleration * dt
        age += dt
    }
}

enum Ballistics {
    static func velocity(direction: SIMD3<Float>, draw: Float) -> SIMD3<Float> {
        simd_normalize(direction) * (18 + 22 * min(max(draw, 0), 1))
    }

    static func crossing(from a: SIMD3<Float>, to b: SIMD3<Float>, planeZ: Float) -> SIMD3<Float>? {
        guard a.z >= planeZ, b.z <= planeZ, a.z != b.z else { return nil }
        let t = (planeZ - a.z) / (b.z - a.z)
        return a + (b - a) * t
    }

    static func points(radialDistance r: Float, radius: Float) -> Int {
        guard radius > 0, r <= radius else { return 0 }
        switch r / radius {
        case 0...0.18: return 100
        case 0...0.40: return 70
        case 0...0.65: return 40
        default: return 20
        }
    }
}
