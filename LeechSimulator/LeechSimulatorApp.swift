import SwiftUI
import SpriteKit

@main
struct LeechSimulatorApp: App {
    var body: some Scene {
        WindowGroup { GameView().statusBarHidden().persistentSystemOverlays(.hidden) }
    }
}

struct GameView: View {
    @Environment(\.scenePhase) private var phase
    @State private var scene = Self.makeScene()
    @State private var started = false
    @State private var paused = false

    private static func makeScene() -> JungleScene {
        let scene = JungleScene(size: CGSize(width: 1200, height: 700))
        scene.scaleMode = .aspectFit
        return scene
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            SpriteView(scene: scene, isPaused: !started || paused || phase != .active,
                       options: [.ignoresSiblingOrder])
                .ignoresSafeArea()
            if started && !paused {
                Button {
                    scene.releaseFingers()
                    paused = true
                } label: {
                    Label("Pause", systemImage: "pause.fill")
                }
                .accessibilityHint("Pause the jungle and show game controls")
                .buttonStyle(.borderedProminent)
                .tint(.black.opacity(0.65))
                .padding(16)
            }
            if !started || paused {
                Color.black.opacity(0.82).ignoresSafeArea()
                VStack(spacing: 14) {
                    Text("LEECH, PLEASE.")
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .foregroundStyle(.pink)
                    Text(paused ? "A brief pause in the drama." : "Thailand. Monsoon season. Breakfast awaits.")
                        .font(.headline)
                    Text("Use two fingers to control your two suckers.\nDrag one end, then release near the ground or a host to latch.\nAlternate ends to crawl. Feed on all three hosts to win.")
                        .multilineTextAlignment(.center)
                    HStack(spacing: 24) {
                        Button(paused ? "Resume the drama" : "Enter the jungle") {
                            started = true
                            paused = false
                        }
                        .buttonStyle(.borderedProminent).tint(.pink)
                        if paused {
                            Button("Start fresh") {
                                scene = Self.makeScene()
                                paused = false
                            }.buttonStyle(.bordered)
                        }
                    }
                    Text("Yellow sucker = latched • White sucker = your finger")
                        .font(.caption).foregroundStyle(.mint)
                }
                .padding(24)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color(red: 0.025, green: 0.08, blue: 0.08))
        .onChange(of: phase) { _, newPhase in
            if newPhase != .active && started {
                scene.releaseFingers()
                paused = true
            }
        }
    }
}
