// SPDX-License-Identifier: MPL-2.0
// The launch animation's drawing and timing, generated from the logo masters in pocket-nutrition-design
// (foundations/logo, masters.py --ios-launch) with the timing of its HyperFrames composition.
// Regenerate rather than edit.
import SwiftUI

enum LaunchIconArt {
    enum Group { case left, right, lineLeft, lineRight, carrot }

    struct Piece {
        let group: Group
        let fill: UInt32?
        let stroke: UInt32?
        let width: CGFloat
        let path: Path
    }

    /// The drawing's canvas; the tile is a rounded square of it.
    static let canvas: CGFloat = 1024
    static let tileCorner: CGFloat = 229
    static let ground: UInt32 = 0x1F3D29
    /// Where each page turns: the binding's edges.
    static let gutterLeft = CGPoint(x: 499.57, y: 554.24)
    static let gutterRight = CGPoint(x: 524.43, y: 554.24)
    /// The carrot turns about its centre and lands from this offset and angle.
    static let carrotPivot = CGPoint(x: 572.26, y: 473.85)
    static let carrotFrom = (dx: 169.50 as CGFloat, dy: -169.50 as CGFloat, degrees: 18.0)

    /// Timing, in seconds.
    static let duration = 1.0
    static let tile = (start: 0.0, duration: 0.42, overshoot: 1.3)
    static let pages = (start: 0.28, duration: 0.3)
    static let lines = (start: 0.5, step: 0.045, duration: 0.18)
    static let carrot = (start: 0.58, duration: 0.4, overshoot: 1.2)

    /// In drawing order. Line pieces run from the binding outwards on the left page and from the
    /// binding on the right page, so the left ones are revealed from their end.
    static let pieces: [Piece] = [
    Piece(group: .left, fill: 0x3E7A4E, stroke: 0x3E7A4E, width: 36.16, path: Path { p in
            p.move(to: CGPoint(x: 499.57, y: 384.74))
            p.addQuadCurve(to: CGPoint(x: 456.74, y: 318.41), control: CGPoint(x: 499.57, y: 339.54))
            p.addCurve(to: CGPoint(x: 87.69, y: 258.41), control1: CGPoint(x: 368.72, y: 281.35), control2: CGPoint(x: 242.04, y: 260.78))
            p.addQuadCurve(to: CGPoint(x: 71.98, y: 274.00), control: CGPoint(x: 71.98, y: 258.18))
            p.addLine(to: CGPoint(x: 71.98, y: 755.38))
            p.addQuadCurve(to: CGPoint(x: 87.69, y: 771.54), control: CGPoint(x: 71.98, y: 771.20))
            p.addCurve(to: CGPoint(x: 457.76, y: 836.97), control1: CGPoint(x: 242.61, y: 775.83), control2: CGPoint(x: 369.73, y: 796.85))
            p.addQuadCurve(to: CGPoint(x: 499.57, y: 814.14), control: CGPoint(x: 499.57, y: 859.34))
            p.closeSubpath()
        }),
    Piece(group: .right, fill: 0x3E7A4E, stroke: 0x3E7A4E, width: 36.16, path: Path { p in
            p.move(to: CGPoint(x: 524.43, y: 384.74))
            p.addQuadCurve(to: CGPoint(x: 567.26, y: 318.41), control: CGPoint(x: 524.43, y: 339.54))
            p.addCurve(to: CGPoint(x: 936.31, y: 258.41), control1: CGPoint(x: 655.28, y: 281.35), control2: CGPoint(x: 781.96, y: 260.78))
            p.addQuadCurve(to: CGPoint(x: 952.02, y: 274.00), control: CGPoint(x: 952.02, y: 258.18))
            p.addLine(to: CGPoint(x: 952.02, y: 755.38))
            p.addQuadCurve(to: CGPoint(x: 936.31, y: 771.54), control: CGPoint(x: 952.02, y: 771.20))
            p.addCurve(to: CGPoint(x: 566.24, y: 836.97), control1: CGPoint(x: 781.39, y: 775.83), control2: CGPoint(x: 654.27, y: 796.85))
            p.addQuadCurve(to: CGPoint(x: 524.43, y: 814.14), control: CGPoint(x: 524.43, y: 859.34))
            p.closeSubpath()
        }),
    Piece(group: .left, fill: 0xD8CDB6, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 499.57, y: 366.66))
            p.addQuadCurve(to: CGPoint(x: 456.74, y: 300.33), control: CGPoint(x: 499.57, y: 321.46))
            p.addCurve(to: CGPoint(x: 87.69, y: 240.33), control1: CGPoint(x: 368.72, y: 263.27), control2: CGPoint(x: 242.04, y: 242.70))
            p.addQuadCurve(to: CGPoint(x: 71.98, y: 255.92), control: CGPoint(x: 71.98, y: 240.10))
            p.addLine(to: CGPoint(x: 71.98, y: 737.30))
            p.addQuadCurve(to: CGPoint(x: 87.69, y: 753.46), control: CGPoint(x: 71.98, y: 753.12))
            p.addCurve(to: CGPoint(x: 457.76, y: 818.89), control1: CGPoint(x: 242.61, y: 757.75), control2: CGPoint(x: 369.73, y: 778.77))
            p.addQuadCurve(to: CGPoint(x: 499.57, y: 796.06), control: CGPoint(x: 499.57, y: 841.26))
            p.closeSubpath()
        }),
    Piece(group: .right, fill: 0xD8CDB6, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 524.43, y: 366.66))
            p.addQuadCurve(to: CGPoint(x: 567.26, y: 300.33), control: CGPoint(x: 524.43, y: 321.46))
            p.addCurve(to: CGPoint(x: 936.31, y: 240.33), control1: CGPoint(x: 655.28, y: 263.27), control2: CGPoint(x: 781.96, y: 242.70))
            p.addQuadCurve(to: CGPoint(x: 952.02, y: 255.92), control: CGPoint(x: 952.02, y: 240.10))
            p.addLine(to: CGPoint(x: 952.02, y: 737.30))
            p.addQuadCurve(to: CGPoint(x: 936.31, y: 753.46), control: CGPoint(x: 952.02, y: 753.12))
            p.addCurve(to: CGPoint(x: 566.24, y: 818.89), control1: CGPoint(x: 781.39, y: 757.75), control2: CGPoint(x: 654.27, y: 778.77))
            p.addQuadCurve(to: CGPoint(x: 524.43, y: 796.06), control: CGPoint(x: 524.43, y: 841.26))
            p.closeSubpath()
        }),
    Piece(group: .left, fill: 0xFAF7F0, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 499.57, y: 339.54))
            p.addQuadCurve(to: CGPoint(x: 456.74, y: 273.21), control: CGPoint(x: 499.57, y: 294.34))
            p.addCurve(to: CGPoint(x: 87.69, y: 213.21), control1: CGPoint(x: 368.72, y: 236.15), control2: CGPoint(x: 242.04, y: 215.58))
            p.addQuadCurve(to: CGPoint(x: 71.98, y: 228.80), control: CGPoint(x: 71.98, y: 212.98))
            p.addLine(to: CGPoint(x: 71.98, y: 710.18))
            p.addQuadCurve(to: CGPoint(x: 87.69, y: 726.34), control: CGPoint(x: 71.98, y: 726.00))
            p.addCurve(to: CGPoint(x: 457.76, y: 791.77), control1: CGPoint(x: 242.61, y: 730.63), control2: CGPoint(x: 369.73, y: 751.65))
            p.addQuadCurve(to: CGPoint(x: 499.57, y: 768.94), control: CGPoint(x: 499.57, y: 814.14))
            p.closeSubpath()
        }),
    Piece(group: .right, fill: 0xFAF7F0, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 524.43, y: 339.54))
            p.addQuadCurve(to: CGPoint(x: 567.26, y: 273.21), control: CGPoint(x: 524.43, y: 294.34))
            p.addCurve(to: CGPoint(x: 936.31, y: 213.21), control1: CGPoint(x: 655.28, y: 236.15), control2: CGPoint(x: 781.96, y: 215.58))
            p.addQuadCurve(to: CGPoint(x: 952.02, y: 228.80), control: CGPoint(x: 952.02, y: 212.98))
            p.addLine(to: CGPoint(x: 952.02, y: 710.18))
            p.addQuadCurve(to: CGPoint(x: 936.31, y: 726.34), control: CGPoint(x: 952.02, y: 726.00))
            p.addCurve(to: CGPoint(x: 566.24, y: 791.77), control1: CGPoint(x: 781.39, y: 730.63), control2: CGPoint(x: 654.27, y: 751.65))
            p.addQuadCurve(to: CGPoint(x: 524.43, y: 768.94), control: CGPoint(x: 524.43, y: 814.14))
            p.closeSubpath()
        }),
    Piece(group: .lineLeft, fill: nil, stroke: 0x4F8F5C, width: 45.20, path: Path { p in
            p.move(to: CGPoint(x: 397.87, y: 409.49))
            p.addCurve(to: CGPoint(x: 144.30, y: 370.28), control1: CGPoint(x: 328.60, y: 388.69), control2: CGPoint(x: 242.95, y: 375.59))
        }),
    Piece(group: .lineLeft, fill: nil, stroke: 0x4F8F5C, width: 45.20, path: Path { p in
            p.move(to: CGPoint(x: 397.87, y: 523.16))
            p.addCurve(to: CGPoint(x: 144.30, y: 483.28), control1: CGPoint(x: 328.60, y: 502.03), control2: CGPoint(x: 242.95, y: 488.81))
        }),
    Piece(group: .lineLeft, fill: nil, stroke: 0x4F8F5C, width: 45.20, path: Path { p in
            p.move(to: CGPoint(x: 306.57, y: 615.60))
            p.addCurve(to: CGPoint(x: 144.30, y: 596.39), control1: CGPoint(x: 257.52, y: 606.45), control2: CGPoint(x: 203.28, y: 600.00))
        }),
    Piece(group: .lineRight, fill: nil, stroke: 0x4F8F5C, width: 45.20, path: Path { p in
            p.move(to: CGPoint(x: 750.09, y: 496.84))
            p.addCurve(to: CGPoint(x: 879.70, y: 483.28), control1: CGPoint(x: 790.21, y: 490.62), control2: CGPoint(x: 833.60, y: 486.10))
        }),
    Piece(group: .lineRight, fill: nil, stroke: 0x4F8F5C, width: 45.20, path: Path { p in
            p.move(to: CGPoint(x: 750.09, y: 610.17))
            p.addCurve(to: CGPoint(x: 835.63, y: 599.89), control1: CGPoint(x: 777.21, y: 605.99), control2: CGPoint(x: 805.80, y: 602.49))
        }),
    Piece(group: .carrot, fill: 0xE4D9C3, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 614.22, y: 323.09))
            p.addCurve(to: CGPoint(x: 631.47, y: 309.94), control1: CGPoint(x: 616.57, y: 316.25), control2: CGPoint(x: 622.80, y: 312.10))
            p.addCurve(to: CGPoint(x: 663.73, y: 309.08), control1: CGPoint(x: 640.25, y: 307.82), control2: CGPoint(x: 651.47, y: 307.68))
            p.addCurve(to: CGPoint(x: 702.45, y: 317.57), control1: CGPoint(x: 676.03, y: 310.36), control2: CGPoint(x: 689.45, y: 313.32))
            p.addCurve(to: CGPoint(x: 738.81, y: 333.26), control1: CGPoint(x: 715.48, y: 321.71), control2: CGPoint(x: 728.02, y: 327.00))
            p.addCurve(to: CGPoint(x: 763.87, y: 354.05), control1: CGPoint(x: 749.49, y: 339.48), control2: CGPoint(x: 758.33, y: 346.65))
            p.addCurve(to: CGPoint(x: 768.80, y: 377.18), control1: CGPoint(x: 769.35, y: 361.67), control2: CGPoint(x: 771.54, y: 369.52))
            p.addCurve(to: CGPoint(x: 726.72, y: 471.37), control1: CGPoint(x: 757.54, y: 408.33), control2: CGPoint(x: 743.15, y: 440.01))
            p.addCurve(to: CGPoint(x: 669.39, y: 561.29), control1: CGPoint(x: 709.49, y: 502.24), control2: CGPoint(x: 690.09, y: 532.51))
            p.addCurve(to: CGPoint(x: 603.46, y: 640.44), control1: CGPoint(x: 648.15, y: 589.54), control2: CGPoint(x: 625.79, y: 616.11))
            p.addCurve(to: CGPoint(x: 536.54, y: 704.40), control1: CGPoint(x: 580.62, y: 664.12), control2: CGPoint(x: 557.87, y: 685.69))
            p.addCurve(to: CGPoint(x: 477.25, y: 751.24), control1: CGPoint(x: 514.89, y: 722.64), control2: CGPoint(x: 494.75, y: 738.41))
            p.addCurve(to: CGPoint(x: 433.68, y: 780.15), control1: CGPoint(x: 459.52, y: 763.63), control2: CGPoint(x: 444.68, y: 773.40))
            p.addCurve(to: CGPoint(x: 456.67, y: 733.81), control1: CGPoint(x: 439.33, y: 768.68), control2: CGPoint(x: 447.24, y: 752.84))
            p.addCurve(to: CGPoint(x: 487.48, y: 667.56), control1: CGPoint(x: 465.78, y: 714.67), control2: CGPoint(x: 476.19, y: 692.28))
            p.addCurve(to: CGPoint(x: 521.21, y: 587.28), control1: CGPoint(x: 498.20, y: 642.77), control2: CGPoint(x: 509.54, y: 615.68))
            p.addCurve(to: CGPoint(x: 554.28, y: 499.18), control1: CGPoint(x: 532.15, y: 558.88), control2: CGPoint(x: 543.20, y: 529.08))
            p.addCurve(to: CGPoint(x: 585.17, y: 409.06), control1: CGPoint(x: 564.61, y: 469.03), control2: CGPoint(x: 574.90, y: 438.63))
            p.addCurve(to: CGPoint(x: 614.22, y: 323.09), control1: CGPoint(x: 594.64, y: 379.34), control2: CGPoint(x: 604.26, y: 350.27))
            p.closeSubpath()
        }),
    Piece(group: .carrot, fill: 0x6FB07C, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 664.02, y: 320.78))
            p.addCurve(to: CGPoint(x: 599.01, y: 92.56), control1: CGPoint(x: 716.23, y: 256.56), control2: CGPoint(x: 672.97, y: 135.64))
            p.addCurve(to: CGPoint(x: 664.02, y: 320.78), control1: CGPoint(x: 558.86, y: 168.15), control2: CGPoint(x: 585.82, y: 293.71))
            p.closeSubpath()
        }),
    Piece(group: .carrot, fill: 0x6FB07C, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 690.88, y: 329.56))
            p.addCurve(to: CGPoint(x: 878.13, y: 183.79), control1: CGPoint(x: 769.98, y: 353.90), control2: CGPoint(x: 865.88, y: 268.50))
            p.addCurve(to: CGPoint(x: 690.88, y: 329.56), control1: CGPoint(x: 793.00, y: 174.87), control2: CGPoint(x: 686.68, y: 246.90))
            p.closeSubpath()
        }),
    Piece(group: .carrot, fill: 0x8CC795, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 681.84, y: 311.74))
            p.addCurve(to: CGPoint(x: 769.61, y: 43.22), control1: CGPoint(x: 767.06, y: 280.15), control2: CGPoint(x: 805.97, y: 132.38))
            p.addCurve(to: CGPoint(x: 681.84, y: 311.74), control1: CGPoint(x: 687.60, y: 93.69), control2: CGPoint(x: 631.73, y: 235.92))
            p.closeSubpath()
        }),
    Piece(group: .carrot, fill: 0xE07A2F, stroke: nil, width: 0.00, path: Path { p in
            p.move(to: CGPoint(x: 596.14, y: 309.53))
            p.addCurve(to: CGPoint(x: 613.39, y: 296.38), control1: CGPoint(x: 598.49, y: 302.69), control2: CGPoint(x: 604.72, y: 298.54))
            p.addCurve(to: CGPoint(x: 645.65, y: 295.52), control1: CGPoint(x: 622.17, y: 294.26), control2: CGPoint(x: 633.39, y: 294.12))
            p.addCurve(to: CGPoint(x: 684.37, y: 304.01), control1: CGPoint(x: 657.95, y: 296.80), control2: CGPoint(x: 671.37, y: 299.76))
            p.addCurve(to: CGPoint(x: 720.73, y: 319.70), control1: CGPoint(x: 697.40, y: 308.15), control2: CGPoint(x: 709.94, y: 313.44))
            p.addCurve(to: CGPoint(x: 745.79, y: 340.49), control1: CGPoint(x: 731.41, y: 325.92), control2: CGPoint(x: 740.25, y: 333.09))
            p.addCurve(to: CGPoint(x: 750.72, y: 363.62), control1: CGPoint(x: 751.27, y: 348.11), control2: CGPoint(x: 753.46, y: 355.96))
            p.addCurve(to: CGPoint(x: 690.25, y: 497.69), control1: CGPoint(x: 734.22, y: 408.28), control2: CGPoint(x: 713.76, y: 453.42))
            p.addCurve(to: CGPoint(x: 607.51, y: 622.82), control1: CGPoint(x: 665.13, y: 541.08), control2: CGPoint(x: 637.11, y: 583.16))
            p.addCurve(to: CGPoint(x: 511.65, y: 729.51), control1: CGPoint(x: 576.43, y: 661.16), control2: CGPoint(x: 544.01, y: 697.05))
            p.addCurve(to: CGPoint(x: 414.65, y: 812.41), control1: CGPoint(x: 478.42, y: 760.61), control2: CGPoint(x: 445.56, y: 788.39))
            p.addCurve(to: CGPoint(x: 328.83, y: 870.19), control1: CGPoint(x: 383.16, y: 835.28), control2: CGPoint(x: 354.01, y: 854.64))
            p.addCurve(to: CGPoint(x: 266.39, y: 904.47), control1: CGPoint(x: 303.37, y: 885.17), control2: CGPoint(x: 282.03, y: 896.62))
            p.addCurve(to: CGPoint(x: 311.06, y: 850.00), control1: CGPoint(x: 277.53, y: 891.11), control2: CGPoint(x: 292.86, y: 872.58))
            p.addCurve(to: CGPoint(x: 370.52, y: 769.57), control1: CGPoint(x: 328.65, y: 827.09), control2: CGPoint(x: 348.83, y: 799.93))
            p.addCurve(to: CGPoint(x: 435.04, y: 668.56), control1: CGPoint(x: 391.14, y: 738.86), control2: CGPoint(x: 412.98, y: 704.75))
            p.addCurve(to: CGPoint(x: 496.79, y: 553.10), control1: CGPoint(x: 455.73, y: 631.81), control2: CGPoint(x: 476.54, y: 592.85))
            p.addCurve(to: CGPoint(x: 550.82, y: 430.72), control1: CGPoint(x: 515.46, y: 512.72), control2: CGPoint(x: 533.58, y: 471.45))
            p.addCurve(to: CGPoint(x: 596.14, y: 309.53), control1: CGPoint(x: 566.59, y: 389.39), control2: CGPoint(x: 581.60, y: 348.53))
            p.closeSubpath()
        }),
    Piece(group: .carrot, fill: nil, stroke: 0xF2A04E, width: 26.22, path: Path { p in
            p.move(to: CGPoint(x: 626.54, y: 345.98))
            p.addLine(to: CGPoint(x: 620.56, y: 362.09))
            p.addLine(to: CGPoint(x: 614.48, y: 378.17))
            p.addLine(to: CGPoint(x: 608.21, y: 394.08))
            p.addLine(to: CGPoint(x: 601.69, y: 410.02))
            p.addLine(to: CGPoint(x: 595.06, y: 425.92))
            p.addLine(to: CGPoint(x: 588.26, y: 441.65))
            p.addLine(to: CGPoint(x: 581.31, y: 457.45))
            p.addLine(to: CGPoint(x: 574.08, y: 473.03))
            p.addLine(to: CGPoint(x: 566.84, y: 488.62))
            p.addLine(to: CGPoint(x: 559.25, y: 504.21))
            p.addLine(to: CGPoint(x: 551.48, y: 519.62))
            p.addLine(to: CGPoint(x: 543.74, y: 534.92))
            p.addLine(to: CGPoint(x: 535.54, y: 550.19))
            p.addLine(to: CGPoint(x: 527.23, y: 565.43))
            p.addLine(to: CGPoint(x: 518.85, y: 580.52))
            p.addLine(to: CGPoint(x: 510.15, y: 595.51))
            p.addLine(to: CGPoint(x: 501.34, y: 610.46))
            p.addLine(to: CGPoint(x: 492.42, y: 625.38))
            p.addLine(to: CGPoint(x: 483.11, y: 640.05))
            p.addLine(to: CGPoint(x: 473.69, y: 654.69))
            p.addLine(to: CGPoint(x: 464.20, y: 669.18))
            p.addLine(to: CGPoint(x: 454.35, y: 683.67))
            p.addLine(to: CGPoint(x: 444.35, y: 697.88))
            p.addLine(to: CGPoint(x: 434.22, y: 712.16))
        }),
    Piece(group: .carrot, fill: nil, stroke: 0xB0561A, width: 15.93, path: Path { p in
            p.move(to: CGPoint(x: 550.05, y: 458.17))
            p.addQuadCurve(to: CGPoint(x: 585.32, y: 476.11), control: CGPoint(x: 564.26, y: 473.98))
        }),
    Piece(group: .carrot, fill: nil, stroke: 0xB0561A, width: 15.93, path: Path { p in
            p.move(to: CGPoint(x: 583.12, y: 637.79))
            p.addQuadCurve(to: CGPoint(x: 555.53, y: 619.62), control: CGPoint(x: 564.70, y: 635.57))
        }),
    Piece(group: .carrot, fill: nil, stroke: 0xB0561A, width: 15.93, path: Path { p in
            p.move(to: CGPoint(x: 428.42, y: 697.90))
            p.addQuadCurve(to: CGPoint(x: 446.26, y: 712.77), control: CGPoint(x: 432.35, y: 711.32))
        })
    ]
}
