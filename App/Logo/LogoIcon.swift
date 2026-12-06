// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The app icon, still: where the launch animation ends, every line written and the carrot at rest.
/// Drawn from the same pieces as the launch animation and the loader, so it cannot drift from them.
struct LogoIcon: View {
    /// The icon's side, in points.
    let size: CGFloat

    var body: some View {
        Canvas { context, canvasSize in
            LogoDrawing.draw(LogoDrawing.Pose(), in: &context, size: canvasSize)
        }
        .frame(width: size, height: size)
    }
}
