import SpriteKit
import UIKit
import LeechCore

/// One touch owns one sucker until release. Physics drives the body between them.
final class JungleScene: SKScene {
    private let groundY: CGFloat = 125
    private var segments: [SKShapeNode] = []
    private var anchors: [Int: SKPhysicsJointFixed] = [:]
    private var fingers: [UITouch: Int] = [:]
    private var fingerGoals: [Int: CGPoint] = [:]
    private var targets: [SKShapeNode] = []
    private var ledger = MealLedger(hostCount: 3)
    private var attachedHosts: [Int: Int] = [:]
    private var hostMeters: [SKLabelNode] = []
    private var lastTime: TimeInterval = 0
    private var finished = false
    private let score = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let caption = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private let worldAnchor = SKNode()
    private let reach: CGFloat = 185

    override func didMove(to view: SKView) {
        guard segments.isEmpty else { return }
        view.isMultipleTouchEnabled = true
        backgroundColor = UIColor(red: 0.035, green: 0.13, blue: 0.13, alpha: 1)
        physicsWorld.gravity = CGVector(dx: 0, dy: -9.8)
        physicsBody = SKPhysicsBody(edgeLoopFrom: frame)
        physicsBody?.categoryBitMask = 1
        worldAnchor.physicsBody = SKPhysicsBody(circleOfRadius: 1)
        worldAnchor.physicsBody?.categoryBitMask = 0
        worldAnchor.physicsBody?.collisionBitMask = 0
        worldAnchor.physicsBody?.isDynamic = false
        addChild(worldAnchor)
        buildJungle()
        buildLeech()
        label("LEECH, PLEASE.", at: CGPoint(x: 65, y: 610), size: 48, color: .white)
        label("THAILAND  /  THE FOREST FLOOR", at: CGPoint(x: 68, y: 574), size: 16, color: .systemMint)
        score.position = CGPoint(x: 1130, y: 620)
        score.horizontalAlignmentMode = .right
        score.fontSize = 25
        score.zPosition = 20
        addChild(score)
        caption.position = CGPoint(x: 600, y: 535)
        caption.fontSize = 20
        caption.fontColor = .systemYellow
        caption.zPosition = 20
        caption.text = "Tiny leech. Enormous appetite. Questionable destiny."
        addChild(caption)
        label("HOLD A SUCKER • DRAG NEAR A SURFACE • RELEASE TO LATCH", at: CGPoint(x: 65, y: 66), size: 18, color: .white)
        label("Use two fingers to stretch and inch along. Both released in midair? Gravity has opinions.", at: CGPoint(x: 65, y: 38), size: 15, color: .systemMint)
        attach(0)
        attach(segments.count - 1)
    }

    private func label(_ text: String, at point: CGPoint, size: CGFloat, color: UIColor) {
        let node = SKLabelNode(fontNamed: "AvenirNext-Bold")
        node.text = text
        node.position = point
        node.fontSize = size
        node.fontColor = color
        node.horizontalAlignmentMode = .left
        node.zPosition = 10
        addChild(node)
    }

    private func buildJungle() {
        // Original vector scenery keeps this starter independent of downloaded assets.
        let moon = SKShapeNode(circleOfRadius: 62)
        moon.fillColor = UIColor(red: 0.8, green: 0.87, blue: 0.57, alpha: 1)
        moon.strokeColor = .clear
        moon.position = CGPoint(x: 980, y: 485)
        moon.zPosition = -8
        addChild(moon)
        for i in 0..<11 {
            let x = CGFloat(i) * 127 + 20
            let trunk = SKShapeNode(rectOf: CGSize(width: 25, height: 600), cornerRadius: 10)
            trunk.position = CGPoint(x: x, y: 380)
            trunk.fillColor = UIColor(red: 0.06, green: 0.23, blue: 0.20, alpha: 1)
            trunk.strokeColor = .clear
            trunk.zPosition = -6
            trunk.zRotation = i.isMultiple(of: 2) ? 0.13 : -0.12
            addChild(trunk)
            for side in [CGFloat(-1), CGFloat(1)] {
                let leaf = SKShapeNode(ellipseOf: CGSize(width: 200, height: 65))
                leaf.fillColor = UIColor(red: 0.08, green: 0.32, blue: 0.23, alpha: 1)
                leaf.strokeColor = .clear
                leaf.position = CGPoint(x: x + side * 45, y: 470 + CGFloat(i % 3) * 65)
                leaf.zRotation = side * 0.5
                leaf.zPosition = -5
                addChild(leaf)
            }
        }
        let ground = SKShapeNode(rect: CGRect(x: 0, y: 90, width: size.width, height: groundY - 90), cornerRadius: 10)
        ground.fillColor = UIColor(red: 0.25, green: 0.29, blue: 0.16, alpha: 1)
        ground.strokeColor = .systemMint
        ground.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: size.width, height: groundY - 90), center: CGPoint(x: size.width / 2, y: (groundY + 90) / 2))
        ground.physicsBody?.isDynamic = false
        ground.physicsBody?.categoryBitMask = 1
        addChild(ground)
        let names = ["BUFFALO", "TOURIST", "JUNGLE GUIDE"]
        let faces = ["🐃", "🧑‍🦱", "🧑‍🌾"]
        for i in 0..<3 {
            let target = SKShapeNode(rectOf: CGSize(width: 100, height: 125), cornerRadius: 28)
            target.position = CGPoint(x: 510 + CGFloat(i) * 250, y: groundY + 62.5)
            target.fillColor = [UIColor.systemBrown, .systemOrange, .systemTeal][i]
            target.strokeColor = UIColor.white.withAlphaComponent(0.4)
            target.physicsBody = SKPhysicsBody(rectangleOf: CGSize(width: 100, height: 125))
            target.physicsBody?.isDynamic = false
            target.physicsBody?.categoryBitMask = 1
            target.zPosition = 2
            addChild(target)
            targets.append(target)
            let face = SKLabelNode(text: faces[i])
            face.fontSize = 52
            face.position.y = 0
            target.addChild(face)
            label(names[i], at: CGPoint(x: target.position.x - 55, y: 300), size: 15, color: .systemMint)
            let meter = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            meter.position = CGPoint(x: target.position.x, y: 275)
            meter.fontSize = 16
            meter.fontColor = .white
            meter.zPosition = 10
            meter.text = "0 / 100"
            addChild(meter)
            hostMeters.append(meter)
        }
    }

    private func buildLeech() {
        for i in 0..<9 {
            let end = i == 0 || i == 8
            let node = SKShapeNode(circleOfRadius: end ? 18 : 14)
            node.position = CGPoint(x: 130 + CGFloat(i) * 19, y: groundY + 18)
            node.fillColor = end ? .systemPink : UIColor(red: 0.57, green: 0.22, blue: 0.40, alpha: 1)
            node.strokeColor = end ? .systemYellow : .systemPink
            node.lineWidth = end ? 4 : 2
            node.zPosition = 5
            let body = SKPhysicsBody(circleOfRadius: end ? 18 : 14)
            body.mass = 0.06
            body.linearDamping = 3
            body.friction = 0.8
            body.restitution = 0.05
            body.categoryBitMask = 2
            body.collisionBitMask = 1 // Body segments never collide with one another.
            node.physicsBody = body
            addChild(node)
            segments.append(node)
            if i > 0, let previous = segments[i - 1].physicsBody {
                let spring = SKPhysicsJointSpring.joint(withBodyA: previous, bodyB: body,
                    anchorA: segments[i - 1].position, anchorB: node.position)
                spring.frequency = 8
                spring.damping = 1.0
                physicsWorld.add(spring)
                let limit = SKPhysicsJointLimit.joint(withBodyA: previous, bodyB: body,
                    anchorA: segments[i - 1].position, anchorB: node.position)
                limit.maxLength = 25
                physicsWorld.add(limit)
            }
        }
        for x in [CGFloat(-6), CGFloat(6)] {
            let eye = SKShapeNode(circleOfRadius: 4)
            eye.fillColor = .white
            eye.strokeColor = .black
            eye.position = CGPoint(x: x, y: 7)
            segments[8].addChild(eye)
        }
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { SuckerGeometry.distance(a, b) }

    private func attach(_ index: Int) {
        guard let hit = SuckerGeometry.attachment(near: segments[index].position,
                  groundY: groundY, worldWidth: size.width, hosts: targets.map { $0.frame }),
              let body = segments[index].physicsBody, let fixed = worldAnchor.physicsBody else {
            segments[index].strokeColor = .systemPink
            return
        }
        let other = index == 0 ? segments.count - 1 : 0
        guard distance(hit.point, segments[other].position) <= 200 else { return }
        segments[index].position = hit.point
        body.velocity = .zero
        let joint = SKPhysicsJointFixed.joint(withBodyA: body, bodyB: fixed, anchor: hit.point)
        physicsWorld.add(joint)
        anchors[index] = joint
        attachedHosts[index] = hit.host
        segments[index].strokeColor = .systemYellow
        if hit.host != nil { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    }

    /// Clear touch ownership on backgrounding/pause; UITouch instances must not survive interruptions.
    func releaseFingers() {
        let held = Array(fingers.values)
        fingers.removeAll()
        fingerGoals.removeAll()
        for index in held { attach(index) }
        lastTime = 0
    }

    private func restartRound() {
        physicsWorld.removeAllJoints()
        removeAllChildren()
        segments.removeAll()
        anchors.removeAll()
        attachedHosts.removeAll()
        fingers.removeAll()
        fingerGoals.removeAll()
        targets.removeAll()
        hostMeters.removeAll()
        ledger = MealLedger(hostCount: 3)
        lastTime = 0
        finished = false
        if let view { didMove(to: view) }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if finished {
            restartRound()
            return
        }
        for touch in touches {
            let p = touch.location(in: self)
            let ends = [0, segments.count - 1].filter { !fingers.values.contains($0) }
            guard let index = ends.min(by: { distance(p, segments[$0].position) < distance(p, segments[$1].position) }),
                  distance(p, segments[index].position) < 90 else { continue }
            fingers[touch] = index
            fingerGoals[index] = segments[index].position
            if let joint = anchors.removeValue(forKey: index) { physicsWorld.remove(joint) }
            attachedHosts.removeValue(forKey: index)
            segments[index].strokeColor = .white
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if let index = fingers[touch] { fingerGoals[index] = touch.location(in: self) }
        }
    }

    private func steerFingers() {
        for (index, p) in fingerGoals {
            guard let body = segments[index].physicsBody else { continue }
            let other = segments[index == 0 ? segments.count - 1 : 0].position
            let ratio = min(reach / max(distance(p, other), 1), 1)
            let goal = CGPoint(x: other.x + (p.x - other.x) * ratio, y: other.y + (p.y - other.y) * ratio)
            body.velocity = CGVector(dx: max(-450, min(450, (goal.x - segments[index].position.x) * 12)),
                                     dy: max(-450, min(450, (goal.y - segments[index].position.y) * 12)))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if let index = fingers.removeValue(forKey: touch) {
                fingerGoals.removeValue(forKey: index)
                attach(index)
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(touches, with: event)
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(currentTime - lastTime, 1.0 / 15.0)
        lastTime = currentTime
        guard !finished, !segments.isEmpty else { return }
        steerFingers()
        let feedingHosts = Set(attachedHosts.values)
        ledger.feed(hosts: feedingHosts, deltaTime: dt)
        for (i, target) in targets.enumerated() {
            hostMeters[i].text = "\(Int(ledger.portions[i])) / 100"
            if ledger.portions[i] >= 100 {
                target.fillColor = .systemGray
            } else if feedingHosts.contains(i) {
                caption.text = ["THE BUFFALO HAS FILED A COMPLAINT.", "ALL-INCLUSIVE NOW INCLUDES YOU.", "THE GUIDE DID NOT BOOK THIS EXCURSION."][i]
                target.fillColor = .systemRed
            } else {
                target.fillColor = [UIColor.systemBrown, .systemOrange, .systemTeal][i]
            }
        }
        score.text = "BREAKFAST  \(Int(ledger.total)) / 300"
        if ledger.isComplete {
            finished = true
            releaseFingers()
            caption.text = "A BLOODY GOOD BREAKFAST. Tap to play again."
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}
