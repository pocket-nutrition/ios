// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

/// The permission prompts come from the deck, as `contract/swift/<lang>.lproj/InfoPlist.strings`. Xcode still
/// needs them as `INFOPLIST_KEY_*` build settings, a copy that a reworded deck would leave behind.
@Suite("Permission prompts")
struct PermissionPromptTests {

    @Test("the build settings hold the deck's French prompts, in every configuration")
    func buildSettingsMatchTheDeck() throws {
        let prompts = try pairs(in: "contract/swift/fr.lproj/InfoPlist.strings", key: #""?(NS\w+)"?"#)
        let settings = try pairs(in: "PocketNutrition.xcodeproj/project.pbxproj", key: #"INFOPLIST_KEY_(NS\w+)"#)
        #expect(!prompts.isEmpty)
        for (name, text) in prompts {
            let copies = settings.filter { $0.0 == name }.map(\.1)
            #expect(copies.count == 2, "\(name): Debug and Release")
            #expect(copies.allSatisfy { $0 == text }, "\(name)")
        }
    }

    private func pairs(in path: String, key: String) throws -> [(String, String)] {
        let source = try String(contentsOf: VectorCorpus.repositoryRoot.appendingPathComponent(path), encoding: .utf8)
        let line = try Regex<(Substring, Substring, Substring)>("(?m)^\\s*" + key + #"\s*=\s*"(.*)";"#)
        return source.matches(of: line).map { (String($0.1), String($0.2)) }
    }
}
