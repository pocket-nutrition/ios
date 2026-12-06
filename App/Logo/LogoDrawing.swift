// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The app icon drawn from `LaunchIconArt`'s pieces, in a given pose: what the launch animation, the
/// loader and the still icon have in common. Each of them only says where every part of the icon stands
/// at an instant; how the pieces are placed, painted and stacked is decided here, once.
enum LogoDrawing {
    private typealias Art = LaunchIconArt

    /// How much of a page line is written, and how strongly it shows, both from 0 to 1.
    struct Ink {
        var written: Double
        var opacity: Double

        static let full = Ink(written: 1, opacity: 1)
    }

    /// Where every part of the icon stands. The defaults are the icon at rest, as the launch animation
    /// leaves it.
    struct Pose {
        /// The tile's size, 1 at rest, and its turn about its centre.
        var tileScale: Double = 1
        var tileTurn: Angle = .zero
        /// How far the notebook is open, from 0, both pages shut on the binding, to 1.
        var pagesOpen: Double = 1
        /// The ink of each page line, by its place in reading order: the left page's lines, then the
        /// right page's.
        var line: (Int) -> Ink = { _ in .full }
        /// The carrot's opacity, its offset from where it lies, and its turn about its centre.
        var carrotOpacity: Double = 1
        var carrotOffset: CGSize = .zero
        var carrotTurn: Angle = .zero
    }

    /// Draws the icon in `pose`, its 1024-unit canvas fitted to `size` and centred.
    static func draw(_ pose: Pose, in context: inout GraphicsContext, size: CGSize) {
        // A tile of no size is no transform to draw with.
        guard pose.tileScale > 0 else { return }

        // The tile carries everything drawn on it and clips it all: the carrot can come in from outside.
        let fit = min(size.width, size.height) / Art.canvas
        context.translateBy(x: size.width / 2, y: size.height / 2)
        context.scaleBy(x: fit * pose.tileScale, y: fit * pose.tileScale)
        context.rotate(by: pose.tileTurn)
        context.translateBy(x: -Art.canvas / 2, y: -Art.canvas / 2)
        let square = Path(roundedRect: CGRect(x: 0, y: 0, width: Art.canvas, height: Art.canvas),
                          cornerRadius: Art.tileCorner, style: .circular)
        context.clip(to: square)
        context.fill(square, with: .color(Color(pnHex: Art.ground)))

        var lineIndex = 0
        for piece in Art.pieces {
            switch piece.group {
            case .left, .right:
                guard pose.pagesOpen > 0 else { continue }
                // A page turns about its edge of the binding, which in a flat drawing is its width growing.
                let pivot = piece.group == .left ? Art.gutterLeft : Art.gutterRight
                var page = context
                page.translateBy(x: pivot.x, y: pivot.y)
                page.scaleBy(x: pose.pagesOpen, y: 1)
                page.translateBy(x: -pivot.x, y: -pivot.y)
                paint(piece.path, like: piece, in: page)
            case .lineLeft, .lineRight:
                let ink = pose.line(lineIndex)
                lineIndex += 1
                guard ink.written > 0, ink.opacity > 0 else { continue }
                // Written left to right. A left-page line runs from the binding outwards, so it shows from
                // its end; a right-page line from its start.
                let path = piece.group == .lineLeft
                    ? piece.path.trimmedPath(from: 1 - ink.written, to: 1)
                    : piece.path.trimmedPath(from: 0, to: ink.written)
                var pen = context
                pen.opacity *= ink.opacity
                paint(path, like: piece, in: pen)
            case .carrot:
                break  // Drawn last, as one layer.
            }
        }
        drawCarrot(pose, in: context)
    }

    /// The carrot moves whole, its leaves and its shadow with it. Its pieces are drawn as one layer, so
    /// fading it fades the carrot as a whole rather than showing its shadow through it.
    private static func drawCarrot(_ pose: Pose, in context: GraphicsContext) {
        guard pose.carrotOpacity > 0 else { return }
        let pivot = Art.carrotPivot
        var carrot = context
        carrot.opacity *= pose.carrotOpacity
        carrot.translateBy(x: pivot.x + pose.carrotOffset.width, y: pivot.y + pose.carrotOffset.height)
        carrot.rotate(by: pose.carrotTurn)
        carrot.translateBy(x: -pivot.x, y: -pivot.y)
        carrot.drawLayer { layer in
            for piece in Art.pieces where piece.group == .carrot {
                paint(piece.path, like: piece, in: layer)
            }
        }
    }

    /// Fills, then strokes, as the SVG each piece comes from does.
    private static func paint(_ path: Path, like piece: Art.Piece, in context: GraphicsContext) {
        if let fill = piece.fill {
            context.fill(path, with: .color(Color(pnHex: fill)))
        }
        if let stroke = piece.stroke {
            context.stroke(path, with: .color(Color(pnHex: stroke)),
                           style: StrokeStyle(lineWidth: piece.width, lineCap: .round, lineJoin: .round))
        }
    }
}
