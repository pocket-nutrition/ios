// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Plays the launch animation once, full screen over the root view, then fades away.
///
/// The root view is built beneath it from the first frame, so nothing waits on the animation: the
/// journal loads and syncs exactly as it would without it. The overlay is decoration only. It takes no
/// touches and VoiceOver skips it, so it never stands between a person and the app, and with Reduce
/// Motion on it is not shown at all.
///
/// Its ground must stay the colour of the system launch screen before it (the `LaunchBackground` colour
/// asset, named in Info.plist), or the hand-over from one to the other flashes. The system draws that screen
/// before the app can read the chosen theme, so both are the default theme's ground, whatever the choice.
struct LaunchOverlay: View {
    /// The icon's side, in points.
    private static let iconSize: CGFloat = 128
    private static let fadeOut = 0.2

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// When the animation started, and so when the overlay goes.
    @State private var start: Date?
    @State private var isFinished = false

    var body: some View {
        if !isFinished && !reduceMotion {
            ZStack {
                PnTheme.default.screenGround
                LaunchAnimationView(start: start, iconSize: Self.iconSize)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.opacity)
            // Its ground is light, whatever the header under it.
            .onAppear { StatusBar.shared.isCovered = true }
            .onDisappear { StatusBar.shared.isCovered = false }
            // Started once the overlay is up in an active scene, not merely on appearing. On a cold launch
            // it appears before the scene is active, while the main thread is still busy starting the app
            // and the system's launch screen still covers it: measured on the simulator, its first frame
            // reached the screen 0.15 s after onAppear, along with the activation, and a clock started
            // on appearing had spun the tile in out of sight.
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .active && start == nil { start = .now }
            }
            .task(id: start) {
                guard start != nil else { return }
                try? await Task.sleep(for: .seconds(LaunchIconArt.duration))
                withAnimation(.easeOut(duration: Self.fadeOut)) { isFinished = true }
            }
        }
    }
}
