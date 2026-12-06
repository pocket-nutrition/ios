// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import UIKit

extension View {
    /// A left or right drag on a row inside a vertical `ScrollView`, which keeps scrolling: `changed` gets
    /// the horizontal translation, `ended` the translation and the horizontal velocity (points per second).
    ///
    /// On iOS 18 and later a UIKit pan that only begins when the drag is mostly horizontal, so a vertical
    /// drag starting on the row still scrolls the page; on iOS 17, a simultaneous SwiftUI drag.
    func onHorizontalSwipe(
        changed: @escaping (CGFloat) -> Void, ended: @escaping (CGFloat, CGFloat) -> Void
    ) -> some View {
        modifier(HorizontalSwipeModifier(changed: changed, ended: ended))
    }
}

private struct HorizontalSwipeModifier: ViewModifier {
    let changed: (CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(HorizontalPan(changed: changed, ended: ended))
        } else {
            content.simultaneousGesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { value in
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        changed(value.translation.width)
                    }
                    .onEnded { value in ended(value.translation.width, value.velocity.width) }
            )
        }
    }
}

@available(iOS 18.0, *)
private struct HorizontalPan: UIGestureRecognizerRepresentable {
    let changed: (CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let dx = recognizer.translation(in: recognizer.view).x
        switch recognizer.state {
        case .began, .changed: changed(dx)
        case .ended, .cancelled, .failed: ended(dx, recognizer.velocity(in: recognizer.view).x)
        default: break
        }
    }

    /// Begins only for a mostly horizontal drag, leaving vertical ones to the scroll view.
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}
