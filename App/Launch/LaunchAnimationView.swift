// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The launch animation: the app icon puts itself together in one second. The tile spins out of
/// nothing, the notebook opens from its binding, the lines are written in reading order, and the carrot
/// lands across the book.
///
/// The drawing and every number of its timing come from `LaunchIconArt`, generated from the logo masters
/// in pocket-nutrition-design along with the HyperFrames composition this replays
/// (foundations/logo/animation, rendered as renders/launch.mp4). This view only plays them: a change to
/// the motion belongs there, not here. It shares the drawing itself with the loader and the still icon
/// (`LogoDrawing`), and only says where each part stands at each instant.
///
/// Time is measured from `start` rather than counted in frames, so a frame dropped while the app is still
/// loading skips ahead instead of slowing the animation down. Until there is a start, nothing is drawn.
///
/// The view takes all the room it is given and draws the icon in its middle, `iconSize` across. A canvas
/// clips its drawing to its own bounds, and the tile overshoots its size by 6 % while it turns: a canvas
/// the size of the icon would cut its corners off.
struct LaunchAnimationView: View {
    /// When the animation began, or nil while it is yet to.
    let start: Date?
    let iconSize: CGFloat

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let elapsed = start.map { timeline.date.timeIntervalSince($0) } ?? 0
                context.translateBy(x: (size.width - iconSize) / 2, y: (size.height - iconSize) / 2)
                LogoDrawing.draw(Self.pose(at: elapsed), in: &context,
                                 size: CGSize(width: iconSize, height: iconSize))
            }
        }
    }
}

extension LaunchAnimationView {
    private typealias Art = LaunchIconArt

    /// Where every part of the icon stands `t` seconds in.
    nonisolated static func pose(at t: Double) -> LogoDrawing.Pose {
        // The tile grows from nothing as it turns about its centre, passing its size a little.
        let tile = Easing.backOut(Easing.progress(t, start: Art.tile.start, duration: Art.tile.duration),
                                  overshoot: Art.tile.overshoot)
        // The carrot lands whole, from an offset and an angle, fading in as it comes.
        let landing = Easing.progress(t, start: Art.carrot.start, duration: Art.carrot.duration)
        let away = 1 - Easing.backOut(landing, overshoot: Art.carrot.overshoot)
        return LogoDrawing.Pose(
            tileScale: tile,
            tileTurn: .degrees(-180 * (1 - tile)),
            pagesOpen: Easing.cubicOut(Easing.progress(t, start: Art.pages.start, duration: Art.pages.duration)),
            line: { index in
                // In reading order, each line a step after the one before.
                let start = Art.lines.start + Double(index) * Art.lines.step
                let written = Easing.cubicOut(Easing.progress(t, start: start, duration: Art.lines.duration))
                return LogoDrawing.Ink(written: written, opacity: written)
            },
            carrotOpacity: Easing.cubicOut(landing),
            carrotOffset: CGSize(width: Art.carrotFrom.dx * away, height: Art.carrotFrom.dy * away),
            carrotTurn: .degrees(Art.carrotFrom.degrees * away))
    }
}
