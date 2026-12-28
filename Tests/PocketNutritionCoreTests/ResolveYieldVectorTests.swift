// SPDX-License-Identifier: MPL-2.0

import Testing

import PocketNutritionCore

/// Asserts `resolveYield` against the `resolve-yield` suite of the shared corpus.
/// Exact equality, as for `yield-factor`: the function selects a Knowledge value, it does no arithmetic.
@Suite("resolve-yield vectors")
struct ResolveYieldVectorTests {

    @Test("every case in the resolve-yield suite holds")
    func resolveYieldSuiteHoldsForEveryCase() throws {
        let suite = try VectorCorpus.load("resolve-yield")
        let declared = try VectorCorpus.index().suites["resolve-yield"]
        #expect(suite.cases.count == declared, "resolve-yield case count disagrees with index.json")
        #expect(!suite.cases.isEmpty, "the resolve-yield suite is empty")

        var mismatches: [String] = []
        for testCase in suite.cases {
            guard let rawFactors = testCase.input["yieldFactors"] as? [String: Any],
                  let method = testCase.input["method"] as? String else {
                mismatches.append("resolve-yield/\(testCase.id): malformed input")
                continue
            }
            var factors: [String: Double] = [:]
            for (key, value) in rawFactors {
                guard let factor = VectorCorpus.double(value) else { continue }
                factors[key] = factor
            }
            guard factors.count == rawFactors.count else {
                mismatches.append("resolve-yield/\(testCase.id): a yield factor is not a number")
                continue
            }

            let expected: ResolvedYield?
            if let object = testCase.expected as? [String: Any] {
                guard let factor = VectorCorpus.double(object["factor"] as Any),
                      let estimated = object["estimated"] as? Bool else {
                    mismatches.append("resolve-yield/\(testCase.id): malformed expected")
                    continue
                }
                expected = ResolvedYield(factor: factor, estimated: estimated)
            } else {
                expected = nil
            }

            let actual = resolveYield(factors, method: method)
            if actual != expected {
                mismatches.append(
                    "resolve-yield/\(testCase.id): (\(factors), \"\(method)\") -> "
                        + "\(String(describing: actual)), expected \(String(describing: expected)) — \(testCase.why)"
                )
            }
        }

        #expect(mismatches == [], "resolve-yield vectors that do not hold")
    }
}
