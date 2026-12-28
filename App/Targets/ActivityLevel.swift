// SPDX-License-Identifier: MPL-2.0

/// The four activity levels of the questionnaire, with EFSA's PAL values (spec 05 §4, an allowed constant).
enum ActivityLevel: CaseIterable {
    case sedentary, moderate, active, veryActive

    var pal: Double {
        switch self {
        case .sedentary: 1.4
        case .moderate: 1.6
        case .active: 1.8
        case .veryActive: 2.0
        }
    }
}
