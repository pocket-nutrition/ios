// SPDX-License-Identifier: MPL-2.0

/// A cooking method's cooked/raw weight ratio, and whether Knowledge measured it for that method.
public struct ResolvedYield: Equatable, Sendable {
    public let factor: Double
    /// True when the factor was borrowed from another method rather than measured for this one.
    public let estimated: Bool

    public init(factor: Double, estimated: Bool) {
        self.factor = factor
        self.estimated = estimated
    }
}

/// Same kind of cooking, closest first: water-based or dry heat. Pinned by the `resolve-yield` suite.
private let nearestMethods: [String: [String]] = [
    "boiled": ["steamed"],
    "steamed": ["boiled"],
    "grilled": ["roasted", "fried"],
    "roasted": ["grilled", "fried"],
    "fried": ["grilled", "roasted"],
]

/// Resolves a cooking method's yield from what Knowledge provides, and only from that.
///
/// The order is load-bearing:
///
/// 1. `raw` means no conversion, answered before any lookup, even when the food carries yields.
/// 2. The method's own key is measured. The server files a generic `cooked` yield under the food's
///    default method too, so rice's 2.23 answers `boiled` here.
/// 3. The nearest method of the same kind (steamed for boiled, roasted for grilled…) is borrowed,
///    marked estimated: rice weighed after steaming is not raw rice.
/// 4. The generic `cooked` key is the last estimate.
/// 5. Nothing: nil. A missing yield is a gap to report through the feedback channel and fix in
///    Knowledge, and the row then offers no "weighed after cooking" choice.
///
/// Mirrors `resolve_yield` in the ml router and is pinned by the `resolve-yield` suite.
public func resolveYield(_ yieldFactors: [String: Double], method: String) -> ResolvedYield? {
    if method == "raw" { return ResolvedYield(factor: 1, estimated: false) }
    if let own = yieldFactors[method], own > 0 { return ResolvedYield(factor: own, estimated: false) }
    for nearest in nearestMethods[method] ?? [] {
        if let borrowed = yieldFactors[nearest], borrowed > 0 {
            return ResolvedYield(factor: borrowed, estimated: true)
        }
    }
    if let generic = yieldFactors["cooked"], generic > 0 {
        return ResolvedYield(factor: generic, estimated: method != "cooked")
    }
    return nil
}

/// The factor weight conversions multiply by: `resolveYield`'s, or 1 (no conversion) when Knowledge
/// has no yield. Pinned by the `yield-factor` suite of the shared behavioural corpus.
public func resolveYieldFactor(_ yieldFactors: [String: Double], method: String) -> Double {
    resolveYield(yieldFactors, method: method)?.factor ?? 1
}
