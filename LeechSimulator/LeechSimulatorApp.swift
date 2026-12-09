import SwiftUI
import SpriteKit

@main
struct LeechSimulatorApp: App {
    var body: some Scene {
        WindowGroup { GameView().ignoresSafeArea().statusBarHidden() }
    }
}

struct GameView: View {
    @State private var scene: JungleScene = {
        let scene = JungleScene(size: CGSize(width: 1200, height: 700))
        scene.scaleMode = .aspectFit
        return scene
    }()

    var body: some View {
        SpriteView(scene: scene, options: [.ignoresSiblingOrder])
            .background(Color(red: 0.025, green: 0.08, blue: 0.08))
            .ignoresSafeArea()
    }
}
