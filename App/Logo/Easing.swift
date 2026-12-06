// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The curves of the logo's animations, each named after the GSAP ease it stands for in the HyperFrames
/// compositions the apps replay (pocket-nutrition-design, foundations/logo).
enum Easing {
    /// Linear progress through one step of a timeline: 0 until it starts, 1 once it is over.
    static func progress(_ t: Double, start: Double, duration: Double) -> Double {
        min(max((t - start) / duration, 0), 1)
    }

    /// Cubic out, GSAP's power2.out: quick, then settling.
    static func cubicOut(_ x: Double) -> Double {
        1 - pow(1 - x, 3)
    }

    /// Quadratic in, GSAP's power1.in: slow, then quickening.
    static func quadIn(_ x: Double) -> Double {
        x * x
    }

    /// Sine in-out, GSAP's sine.inOut: slow at both ends, like a swing.
    static func sineInOut(_ x: Double) -> Double {
        -(cos(.pi * x) - 1) / 2
    }

    /// Back out, GSAP's back.out(s): passes its target by a little, then settles on it.
    static func backOut(_ x: Double, overshoot s: Double) -> Double {
        let y = x - 1
        return 1 + (s + 1) * y * y * y + s * y * y
    }
}
