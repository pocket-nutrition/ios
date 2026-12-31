// SPDX-License-Identifier: MPL-2.0

import UIKit

/// The status bar's clock and icons over a dark header.
///
/// Left to itself, iOS 26 picks them from what it sees under the bar, and does not always look again: a
/// page with a dark header, shown a second time or just rebuilt, kept dark icons on its band until it was
/// scrolled. So over a dark header the app says it itself: light. The system asks the controller at the root
/// of the scene's topmost window, and SwiftUI keeps the root of its own window to itself, so the answer
/// comes from a window of the app's, empty and laid over the pages, that takes no touch.
///
/// Under a light header there is no such window, and the pages decide as they always did.
@MainActor
final class StatusBar {

    static let shared = StatusBar()

    /// Whether the pages' header is dark: the theme's, set where the theme is given to the pages.
    var isOverDarkHeader = false {
        didSet { update() }
    }

    /// While something light covers the pages from edge to edge: the launch animation, on its ground.
    var isCovered = false {
        didSet { update() }
    }

    private var window: UIWindow?

    private func update() {
        guard isOverDarkHeader && !isCovered else {
            window?.isHidden = true
            window = nil
            return
        }
        guard window == nil else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        let window = Window(windowScene: scene)
        window.windowLevel = Self.level
        window.backgroundColor = .clear
        window.isUserInteractionEnabled = false
        window.accessibilityElementsHidden = true
        window.rootViewController = LightStatusBarController()
        window.isHidden = false
        self.window = window
    }

    /// Over the pages and over the windows a server link opens on them (`ServerLinkFlow`), which dim the
    /// header without hiding it.
    private static let level = UIWindow.Level.normal + 3

    /// Never the key window: the keyboard and the alerts stay with the pages.
    private final class Window: UIWindow {
        override var canBecomeKey: Bool { false }
    }

    private final class LightStatusBarController: UIViewController {
        override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    }
}
