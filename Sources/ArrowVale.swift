import SwiftUI
import SceneKit
import UIKit
import simd

private let forest = UIColor(red: 0.10, green: 0.26, blue: 0.27, alpha: 1)
private let gold = UIColor(red: 0.99, green: 0.76, blue: 0.35, alpha: 1)
private let paper = UIColor(red: 0.84, green: 0.93, blue: 0.87, alpha: 1)
private let ink = Color(red: 0.035, green: 0.10, blue: 0.13)
private let mint = Color(red: 0.68, green: 0.96, blue: 0.86)

@main
struct ArrowValeApp: App {
    var body: some Scene {
        WindowGroup { RangeScreen().preferredColorScheme(.dark) }
    }
}

enum RangeMode: String, CaseIterable, Identifiable {
    case practice = "Treino", challenge = "Desafio"
    var id: String { rawValue }
}

final class RangeGame: ObservableObject {
    let scene = SCNScene()
    let camera = SCNNode()
    let target = SCNNode()
    private let bow = SCNNode()
    private var stringNodes: [SCNNode] = []
    private var dots: [SCNNode] = []
    private var flying: ArrowFlight?
    private var arrow: SCNNode?
    private var arrowsInScene: [SCNNode] = []
    private var timer: Timer?
    private var lastTick: TimeInterval = 0
    private var began: TimeInterval = 0
    private var elapsed: Float = 0
    private var shotDirection = SIMD3<Float>(0, 0.08, -1)
    private let origin = SIMD3<Float>(0.1, 1.72, 5.35)
    private let targetZ: Float = -11.0
    private let targetY: Float = 2.1
    private let targetRadius: Float = 0.92
    private var windCounter = 0

    @Published var mode: RangeMode = .practice
    @Published var score = 0
    @Published var shots = 0
    @Published var best = 0
    @Published var wind: Float = 0.6
    @Published var moving = true
    @Published var holding = false
    @Published var draw: Float = 0
    @Published var message = "Toque e segure para mirar"
    @Published var lastPoints: Int? = nil
    @Published var finished = false
    @Published var inFlight = false
    @Published var aim: CGPoint? = nil

    init() {
        best = UserDefaults.standard.integer(forKey: "arrowvale.best")
        makeWorld()
    }

    deinit { timer?.invalidate() }

    func start() {
        guard timer == nil else { return }
        lastTick = ProcessInfo.processInfo.systemUptime
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() { timer?.invalidate(); timer = nil; cancelAim() }

    func reset() {
        cancelAim()
        arrow?.removeFromParentNode(); arrow = nil; flying = nil; inFlight = false
        arrowsInScene.forEach { $0.removeFromParentNode() }; arrowsInScene.removeAll()
        score = 0; shots = 0; lastPoints = nil; finished = false; windCounter = 0
        message = "Toque e segure para mirar"
        wind = 0.6
    }

    func changeMode(_ value: RangeMode) { mode = value; reset() }

    func aimAt(_ point: CGPoint, size: CGSize) {
        guard !finished, !inFlight, size.width > 1, size.height > 1 else { return }
        if !holding { holding = true; began = ProcessInfo.processInfo.systemUptime; draw = 0; lastPoints = nil }
        aim = point
        let a = Float(size.width / size.height)
        let tangent: Float = tan(52 * .pi / 360)
        let x = Float((point.x / size.width) * 2 - 1) * a * tangent
        let y = Float(1 - (point.y / size.height) * 2) * tangent
        shotDirection = simd_normalize(SIMD3<Float>(x, y, -1))
        updatePreview()
    }

    func release() {
        guard holding, !finished, !inFlight else { cancelAim(); return }
        let power = max(draw, 0.12)
        let velocity = Ballistics.velocity(direction: shotDirection, draw: power)
        cancelAim()
        let n = makeArrow()
        n.simdPosition = origin
        orient(n, velocity: velocity)
        scene.rootNode.addChildNode(n)
        arrow = n
        flying = ArrowFlight(position: origin, velocity: velocity)
        inFlight = true
        shots += 1
        message = "Flecha em voo"
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func cancelAim() {
        holding = false; draw = 0; aim = nil
        dots.forEach { $0.isHidden = true }
        updateBow(draw: 0)
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(Float(now - lastTick), 0.05); lastTick = now
        elapsed += dt
        if moving {
            target.position.x = sin(elapsed * (mode == .challenge ? 1.1 : 0.72)) * 1.85
        } else { target.position.x = 0 }
        if holding {
            draw = min(Float(now - began) / 1.15, 1)
            updatePreview()
            updateBow(draw: draw)
        }
        guard var flight = flying, let n = arrow else { return }
        let old = flight.position
        flight.advance(by: dt, wind: wind)
        n.simdPosition = flight.position; orient(n, velocity: flight.velocity)
        if let hit = Ballistics.crossing(from: old, to: flight.position, planeZ: targetZ) {
            let dx = hit.x - target.position.x, dy = hit.y - targetY
            let points = Ballistics.points(radialDistance: sqrt(dx*dx + dy*dy), radius: targetRadius)
            n.simdPosition = hit
            if points > 0 {
                n.removeFromParentNode()
                target.addChildNode(n); n.simdPosition = SIMD3<Float>(dx, dy, 0.05)
                arrowsInScene.append(n)
                if arrowsInScene.count > 18 { arrowsInScene.removeFirst().removeFromParentNode() }
            } else { n.removeFromParentNode() }
            complete(points)
        } else if flight.age > 3 || flight.position.y < 0 {
            n.removeFromParentNode(); complete(0)
        } else { flying = flight }
    }

    private func complete(_ points: Int) {
        flying = nil; arrow = nil; inFlight = false; score += points; lastPoints = points
        if mode == .challenge {
            if score > best { best = score; UserDefaults.standard.set(best, forKey: "arrowvale.best") }
            if shots >= 10 { finished = true; message = "Rodada concluída"; return }
        }
        message = points == 100 ? "Centro perfeito!" : points > 0 ? "+\(points) pontos" : "Fora do alvo"
        if points > 0 { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        windCounter += 1
        // Deterministic varied wind, so reset always starts from the same position.
        wind = [Float(0.6), -1.6, 2.2, -0.8, 1.4][windCounter % 5]
    }

    private func updatePreview() {
        // Predict the shot from the current draw, not just a decorative straight line.
        let vel = Ballistics.velocity(direction: shotDirection, draw: max(draw, 0.12))
        for (i, n) in dots.enumerated() {
            let t = Float(i + 1) * 0.075
            let p = origin + vel * t + SIMD3<Float>(wind, -9.81, 0) * (0.5 * t * t)
            n.simdPosition = p; n.isHidden = p.z < targetZ || p.y < 0.1
        }
    }

    private func material(_ color: UIColor, roughness: CGFloat = 0.8) -> SCNMaterial {
        let m = SCNMaterial(); m.diffuse.contents = color; m.roughness.contents = roughness; m.lightingModel = .physicallyBased; return m
    }
    private func node(_ g: SCNGeometry, _ color: UIColor, _ p: SIMD3<Float>) -> SCNNode {
        g.materials = [material(color)]; let n = SCNNode(geometry: g); n.simdPosition = p; return n
    }
    private func rod(_ a: SIMD3<Float>, _ b: SIMD3<Float>, radius: CGFloat, color: UIColor) -> SCNNode {
        let v = b-a; let n = node(SCNCylinder(radius: radius, height: CGFloat(simd_length(v))), color, (a+b)/2)
        n.simdOrientation = simd_quatf(from: SIMD3<Float>(0,1,0), to: simd_normalize(v)); return n
    }
    private func orient(_ n: SCNNode, velocity: SIMD3<Float>) {
        if simd_length_squared(velocity) > 0.001 { n.simdOrientation = simd_quatf(from: SIMD3<Float>(0,0,-1), to: simd_normalize(velocity)) }
    }

    private func makeArrow() -> SCNNode {
        let n = SCNNode()
        n.addChildNode(rod(SIMD3<Float>(0,0,0.43), SIMD3<Float>(0,0,-0.32), radius: 0.013, color: UIColor(red:0.77,green:0.67,blue:0.44,alpha:1)))
        let tip=node(SCNCone(topRadius:0,bottomRadius:0.035,height:0.12), paper, SIMD3<Float>(0,0,-0.39)); tip.eulerAngles.x = -.pi/2; n.addChildNode(tip)
        for i in 0..<3 { let f=node(SCNBox(width:0.10,height:0.007,length:0.15,chamferRadius:0.003),gold,SIMD3<Float>(0,0,0.32)); f.eulerAngles.z=Float(i)*2*Float.pi/3; n.addChildNode(f) }
        return n
    }

    private func makeWorld() {
        scene.background.contents = UIColor(red:0.23,green:0.40,blue:0.47,alpha:1)
        scene.fogStartDistance = 29; scene.fogEndDistance = 85; scene.fogColor = UIColor(red:0.32,green:0.48,blue:0.53,alpha:1)
        camera.camera = SCNCamera(); camera.camera?.fieldOfView = 52; camera.camera?.projectionDirection = .vertical; camera.camera?.zFar = 120; camera.camera?.zNear = 0.05
        camera.simdPosition = SIMD3<Float>(0,1.72,5.35)
        scene.rootNode.addChildNode(camera)
        let ambient=SCNNode(); ambient.light=SCNLight(); ambient.light?.type = .ambient; ambient.light?.intensity = 370; ambient.light?.color = UIColor(red:0.74,green:0.85,blue:1,alpha:1); scene.rootNode.addChildNode(ambient)
        let sun=SCNNode(); sun.light=SCNLight(); sun.light?.type = .directional; sun.light?.intensity=1050; sun.light?.color=UIColor(red:1,green:0.91,blue:0.72,alpha:1); sun.eulerAngles=SCNVector3(-0.8,-0.8,0); scene.rootNode.addChildNode(sun)
        let floor=node(SCNPlane(width:100,height:100), UIColor(red:0.19,green:0.32,blue:0.30,alpha:1), SIMD3<Float>(0,-0.03,-24)); floor.eulerAngles.x = -.pi/2; scene.rootNode.addChildNode(floor)
        let lane = node(SCNBox(width:4.2,height:0.035,length:26,chamferRadius:0.015), UIColor(red:0.35,green:0.43,blue:0.37,alpha:1), SIMD3<Float>(0,0,-6)); scene.rootNode.addChildNode(lane)
        for side in [-1,1] {
            for i in 0..<11 {
                let x = Float(side)*(4.2 + Float((i*7)%3)*1.2)
                let z = -Float(i)*4.3 + 3
                let trunk=node(SCNCylinder(radius:0.09,height:1.45), UIColor(red:0.32,green:0.28,blue:0.21,alpha:1), SIMD3<Float>(x,0.73,z)); scene.rootNode.addChildNode(trunk)
                for j in 0..<3 { let canopy=node(SCNCone(topRadius:0,bottomRadius: CGFloat(0.9-Double(j)*0.17),height:1.45), forest, SIMD3<Float>(x,1.4+Float(j)*0.65,z)); scene.rootNode.addChildNode(canopy) }
            }
            for i in 0..<6 {
                let peak = SCNCone(topRadius:0.15,bottomRadius:CGFloat(6+i%3),height:CGFloat(11+i%4*3)); peak.radialSegmentCount=5
                let n=node(peak, UIColor(red:0.25,green:0.36,blue:0.39,alpha:1), SIMD3<Float>(Float(side)*(13+Float(i)*5),Float(5+i%4),-24-Float(i)*6)); n.eulerAngles.y=Float(i)*0.42; scene.rootNode.addChildNode(n)
            }
        }
        for side in [-1,1] {
            let post = node(SCNBox(width:0.16,height:2.75,length:0.16,chamferRadius:0.03),forest,SIMD3<Float>(Float(side)*3.10,1.375,targetZ-0.18)); scene.rootNode.addChildNode(post)
            let lamp = node(SCNSphere(radius:0.13), gold,SIMD3<Float>(Float(side)*3.10,2.78,targetZ-0.18)); scene.rootNode.addChildNode(lamp)
        }
        let rail=node(SCNBox(width:6.4,height:0.12,length:0.12,chamferRadius:0.02),forest,SIMD3<Float>(0,2.9,targetZ-0.24)); scene.rootNode.addChildNode(rail)
        target.simdPosition=SIMD3<Float>(0,targetY,targetZ); scene.rootNode.addChildNode(target)
        let rings:[(CGFloat,UIColor)] = [(0.98,UIColor(red:0.08,green:0.16,blue:0.17,alpha:1)),(0.92,paper),(0.61,forest),(0.37,UIColor(red:0.39,green:0.82,blue:0.74,alpha:1)),(0.166,gold)]
        for (i,r) in rings.enumerated(){ let d=SCNCylinder(radius:r.0,height:0.035); d.radialSegmentCount=72; let n=node(d,r.1,SIMD3<Float>(0,0,Float(i)*0.012)); n.eulerAngles.x=Float.pi/2; target.addChildNode(n) }
        for i in 0..<20 { let dot=node(SCNSphere(radius:i%4==0 ? 0.033:0.019), gold,SIMD3<Float>(0,0,0)); dot.geometry?.firstMaterial?.emission.contents = gold; dot.isHidden=true; scene.rootNode.addChildNode(dot); dots.append(dot) }
        bow.simdPosition=SIMD3<Float>(-0.49,-0.37,-1.05); camera.addChildNode(bow)
        let bowPoints:[SIMD3<Float>]=[SIMD3<Float>(0,0.58,0.02),SIMD3<Float>(-0.09,0.39,-0.04),SIMD3<Float>(-0.14,0.20,-0.08),SIMD3<Float>(-0.15,0,-0.1),SIMD3<Float>(-0.14,-0.20,-0.08),SIMD3<Float>(-0.09,-0.39,-0.04),SIMD3<Float>(0,-0.58,0.02)]
        for i in 0..<bowPoints.count-1 { bow.addChildNode(rod(bowPoints[i],bowPoints[i+1],radius:i==2 || i==3 ? 0.025:0.018,color:gold)) }
        updateBow(draw:0)
    }

    private func updateBow(draw: Float) {
        stringNodes.forEach { $0.removeFromParentNode() }; stringNodes.removeAll()
        let center=SIMD3<Float>(0,0,0.04 + 0.22*draw)
        for tip in [SIMD3<Float>(0,0.58,0.02),SIMD3<Float>(0,-0.58,0.02)] {
            let n=rod(tip,center,radius:0.003,color:paper); bow.addChildNode(n); stringNodes.append(n)
        }
    }
}

struct SceneSurface: UIViewRepresentable {
    let game: RangeGame
    func makeUIView(context: Context) -> SCNView {
        let v=SCNView(); v.scene=game.scene; v.pointOfView=game.camera; v.backgroundColor = .black; v.isPlaying = true; v.rendersContinuously = true; v.preferredFramesPerSecond = 60; v.antialiasingMode = .multisampling4X; v.allowsCameraControl = false; return v
    }
    func updateUIView(_ uiView: SCNView, context: Context) {}
}

struct RangeScreen: View {
    @StateObject private var game = RangeGame()
    @State private var showHelp = true

    var body: some View {
        GeometryReader { geo in
            ZStack {
                SceneSurface(game: game)
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { game.aimAt($0.location, size: geo.size) }
                        .onEnded { _ in game.release() })
                if let aim = game.aim { reticle.position(aim).allowsHitTesting(false) }
                VStack(spacing: 0) {
                    header
                    Spacer()
                    footer
                }
                if showHelp || game.finished { helpOverlay }
            }
            .background(ink)
        }
        .ignoresSafeArea()
        .onAppear { game.start() }
        .onDisappear { game.stop() }
        .statusBar(hidden: true)
        .persistentSystemOverlays(.hidden)
    }

    private var reticle: some View {
        ZStack {
            Circle().stroke(mint, lineWidth: 1.5).frame(width: 35, height: 35)
            Rectangle().fill(mint).frame(width: 1, height: 12)
            Rectangle().fill(mint).frame(width: 12, height: 1)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("ARROW VALE").font(.system(size: 13, weight: .heavy, design: .monospaced)).tracking(3).foregroundStyle(mint)
                Text("Vale do crepúsculo").font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.65))
            }
            Spacer()
            stat("PONTOS", "\(game.score)")
            stat("FLECHAS", game.mode == .challenge ? "\(game.shots)/10" : "\(game.shots)")
            stat("RECORDE", "\(game.best)")
            Spacer()
            iconButton("arrow.counterclockwise", label: "Reiniciar") { game.reset() }
            iconButton("questionmark", label: "Como jogar") { showHelp.toggle() }
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 48)
        .background(LinearGradient(colors: [ink.opacity(0.93), ink.opacity(0.02)], startPoint: .top, endPoint: .bottom))
    }

    private var footer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            windPanel
            Spacer()
            chargePanel
            Spacer()
            modePanel
        }
        .padding(.horizontal, 48)
        .padding(.bottom, 17)
    }

    private var windPanel: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("VENTO \(game.wind >= 0 ? "→" : "←")  \(abs(game.wind), specifier: "%.1f")")
                .font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(mint)
            Button { game.moving.toggle() } label: {
                Label(game.moving ? "Móvel" : "Fixo", systemImage: game.moving ? "arrow.left.and.right" : "scope")
                    .font(.system(size: 12, weight: .semibold)).padding(.vertical, 7).padding(.horizontal, 10)
                    .background(Color.white.opacity(0.1), in: Capsule())
            }.buttonStyle(.plain)
        }.padding(12).background(ink.opacity(0.88), in: RoundedRectangle(cornerRadius: 15))
    }

    private var chargePanel: some View {
        VStack(spacing: 6) {
            Text(game.holding ? "FORÇA \(Int(game.draw * 100))%" : game.message)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(game.lastPoints == 100 ? Color.yellow : Color.white).lineLimit(1)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18))
                Capsule().fill(mint).frame(width: CGFloat(game.draw) * 138)
            }.frame(width: 138, height: 6)
        }.padding(11).background(ink.opacity(0.83), in: RoundedRectangle(cornerRadius: 14)).allowsHitTesting(false)
    }

    private var modePanel: some View {
        HStack(spacing: 4) {
            ForEach(RangeMode.allCases) { mode in
                Button { game.changeMode(mode) } label: {
                    Text(mode.rawValue).font(.system(size: 12, weight: .bold))
                        .padding(.horizontal, 10).padding(.vertical, 9)
                        .background(game.mode == mode ? mint : Color.clear, in: Capsule())
                        .foregroundStyle(game.mode == mode ? ink : Color.white)
                }.buttonStyle(.plain)
            }
        }.padding(5).background(ink.opacity(0.88), in: Capsule())
    }

    private var helpOverlay: some View {
        ZStack {
            Color.black.opacity(0.47).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                Text(game.finished ? "Fim da rodada" : "O vento é seu rival")
                    .font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text(game.finished ? "Você fez \(game.score) pontos em 10 flechas" : "Toque na paisagem, mantenha pressionado para tensionar o arco e arraste para mirar. Solte para disparar. Os pontos dourados mostram a trajetória prevista.")
                    .font(.system(size: 15)).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                Text(game.finished ? "Recorde: \(game.best)" : "Centro = 100 pontos · Desafio = 10 flechas")
                    .font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(mint)
                Button {
                    if game.finished { game.reset() }
                    showHelp = false
                } label: {
                    Text(game.finished ? "Nova rodada" : "Começar").font(.system(size: 15, weight: .heavy))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(mint, in: RoundedRectangle(cornerRadius: 12)).foregroundStyle(ink)
                }.buttonStyle(.plain)
            }
            .padding(22).frame(maxWidth: 385)
            .background(ink, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(mint.opacity(0.25), lineWidth: 1))
            .padding(12)
        }
    }

    private func iconButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold)).frame(width: 36, height: 36)
                .background(ink.opacity(0.84), in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain).accessibilityLabel(label)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .center, spacing: 2) {
            Text(title).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(0.7).foregroundStyle(.white.opacity(0.65))
            Text(value).font(.system(size: 23, weight: .heavy, design: .rounded)).monospacedDigit().foregroundStyle(.white)
        }.frame(minWidth: 56).padding(.horizontal, 8).padding(.vertical, 4)
    }
}
