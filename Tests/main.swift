import Foundation
import simd
func near(_ a: Float,_ b: Float,_ tolerance: Float = 0.0001) { precondition(abs(a-b) <= tolerance, "\(a) != \(b)") }
var flight = ArrowFlight(position: SIMD3<Float>(0, 5, 0), velocity: SIMD3<Float>(0, 0, -20))
for _ in 0..<60 { flight.advance(by: 1.0/60, wind: 2) }
near(flight.position.x, 1, 0.001)
near(flight.position.y, 0.095, 0.001)
near(flight.position.z, -20, 0.001)
near(flight.velocity.y, -9.81, 0.001)
let shot = Ballistics.velocity(direction: SIMD3<Float>(0,0,-2), draw: 1)
near(simd_length(shot),40)
let point = Ballistics.crossing(from: SIMD3<Float>(0,2,-10), to: SIMD3<Float>(2,4,-12), planeZ: -11)!
near(point.x,1); near(point.y,3); near(point.z,-11)
precondition(Ballistics.crossing(from: SIMD3<Float>(0,2,-12), to: SIMD3<Float>(2,4,-10), planeZ: -11) == nil)
precondition(Ballistics.points(radialDistance:0,radius:1)==100)
precondition(Ballistics.points(radialDistance:0.3,radius:1)==70)
precondition(Ballistics.points(radialDistance:0.5,radius:1)==40)
precondition(Ballistics.points(radialDistance:0.9,radius:1)==20)
precondition(Ballistics.points(radialDistance:1.1,radius:1)==0)
print("PASS: wind, gravity, integration, launch velocity, plane crossing, score")
