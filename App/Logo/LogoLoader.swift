// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The app icon as a loading indicator, shown instead of the system's while the server works: voice and
/// photo recognition, a barcode lookup.
///
/// A 1.8 s loop, replaying the HyperFrames composition in pocket-nutrition-design (foundations/logo/loader,
/// rendered as renders/loader.mp4): the notebook writes its five lines in reading order, holds them, then
/// wipes them, while the carrot sways ±3° about its centre. The tile and the pages stay still. With Reduce
/// Motion the icon stands still instead, every line written.
///
/// The loop runs on the wall clock rather than from when the view appeared. A wait that changes stage,
/// such as an upload that becomes a recognition, rebuilds the view showing it: a loader started on
/// appearing would wipe its lines and start over there. On the wall clock it carries on, and two loaders
/// on screen move together.
///
/// For VoiceOver it is one element that says what is being waited for. When those words are also shown
/// beside it, the caller hides them, so they are read once.
struct LogoLoader: View {
    /// The icon's side, in points.
    let size: CGFloat
    /// What is being waited for, read by VoiceOver in place of the drawing.
    let label: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion {
                LogoIcon(size: size)
            } else {
                TimelineView(.animation) { timeline in
                    Canvas { context, canvasSize in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: Loop.cycle)
                        LogoDrawing.draw(Loop.pose(at: t), in: &context, size: canvasSize)
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(label)
    }
}

extension LogoLoader {
    /// One turn of the loop, as the composition plays it. Times are in seconds from the start of a turn.
    enum Loop {
        static let cycle = 1.8
        /// Line `i`, in reading order, is written from `start + i * step` over `duration`, cubic out.
        static let lines = (start: 0.1, step: 0.17, duration: 0.16)
        /// Then every line fades out at once, quadratic in.
        static let wipe = (start: 1.45, duration: 0.25)
        /// How far the carrot sways either side of where it lies, in degrees: there and back once a turn.
        static let sway = 3.0

        /// Where every part of the icon stands `t` seconds into a turn.
        static func pose(at t: Double) -> LogoDrawing.Pose {
            let remaining = 1 - Easing.quadIn(Easing.progress(t, start: wipe.start, duration: wipe.duration))
            let half = cycle / 2
            let swing = t < half ? Easing.sineInOut(t / half) : 1 - Easing.sineInOut((t - half) / half)
            return LogoDrawing.Pose(
                line: { index in
                    let start = lines.start + Double(index) * lines.step
                    let written = Easing.cubicOut(Easing.progress(t, start: start, duration: lines.duration))
                    return LogoDrawing.Ink(written: written, opacity: written * remaining)
                },
                carrotTurn: .degrees(sway * (2 * swing - 1)))
        }
    }
}
