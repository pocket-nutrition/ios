// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The `pocketnutrition://servers` link. Android's `ServerLinkTest` asserts the same cases.
@Suite("server link")
struct ServerLinkTests {

    private let nutrition = "nutrition=https%3A%2F%2Fapi.example.org"
    private let vault = "vault=https%3A%2F%2Fvault.example.org"
    private let recognition = "recognition=https%3A%2F%2Frecognition.example.org"

    private func parse(_ query: String) -> ServerLink? { parseServerLink("pocketnutrition://servers?\(query)") }

    // MARK: - Reading the link

    @Test("one, two or three servers are read, and only those")
    func readsAnyCombination() throws {
        let one = try #require(parse(vault))
        #expect(one.entries.map(\.server) == [.vault])
        let two = try #require(parse("\(recognition)&\(nutrition)"))
        #expect(two.entries.map(\.server) == [.nutrition, .recognition])
        let three = try #require(parse("\(nutrition)&\(vault)&\(recognition)&recognition_key=s3cret%2B%2F%3D"))
        #expect(three.entries.map(\.address) == ["api.example.org", "vault.example.org", "recognition.example.org"])
        #expect(three.recognitionKey == "s3cret+/=")
    }

    @Test("addresses may be left unencoded, and a plus sign is a plus sign")
    func readsUnencodedValues() {
        #expect(parse("vault=https://vault.example.org")?.vault?.absoluteString == "https://vault.example.org")
        #expect(parse("\(recognition)&recognition_key=a+b")?.recognitionKey == "a+b")
    }

    @Test("the scheme and host ignore case, and a trailing slash is accepted")
    func acceptsLinkVariants() {
        #expect(parseServerLink("POCKETNUTRITION://Servers/?\(vault)") != nil)
    }

    @Test("a port and a path are shown: they are part of where the data goes")
    func showsWholeAddress() {
        #expect(parse("vault=https%3A%2F%2F192.168.1.84%3A8444%2Fv")?.entries.first?.address == "192.168.1.84:8444/v")
        #expect(parse("vault=https%3A%2F%2Fvault.example.org%3A443%2F")?.entries.first?.address == "vault.example.org")
    }

    @Test("an unknown parameter is ignored")
    func ignoresUnknownParameters() {
        #expect(parse("\(vault)&theme=dark&flag&x=%zz")?.entries.map(\.server) == [.vault])
    }

    @Test("no server at all is refused", arguments: ["", "theme=dark", "recognition_key=abc"])
    func refusesNoServer(query: String) {
        #expect(parse(query) == nil)
    }

    @Test("one bad value refuses the whole link", arguments: [
        "vault=http%3A%2F%2Fvault.example.org", "vault=", "vault", "vault=vault.example.org", "vault=https%3A%2F%2F",
        "vault=https%3A%2F%2Fuser%3Apw%40vault.example.org", "vault=https%3A%2F%2Fvault.example.org%3Fx%3D1",
        "vault=https%3A%2F%2Fvault.example.org%23top", "vault=%zz", "vault=https%3A%2F%2Fgood.org%5C%40evil.org",
        "vault=https%3A%2F%2Fpocketnutr%C3%ADtion.org", "vault=https%3A%2F%2Fvault%252Eexample.org",
        "vault=https%3A%2F%2Fa.org%0Ab", "vault=https%3A%2F%2Fa.org&vault=https%3A%2F%2Fb.org",
    ])
    func refusesBadAddress(bad: String) {
        #expect(parse("\(nutrition)&\(bad)") == nil)
        #expect(parse(bad) == nil)
    }

    @Test("an address must be written plainly, so both apps read it the same way", arguments: [
        "vault=https%3A%2F%2Fmy_vault.lan",
        "vault=https%3A%2F%2F999.999.999.999",
        "vault=https%3A%2F%2F1.2.3",
        "vault=https%3A%2F%2Fa..org",
        "vault=https%3A%2F%2Fa.org.",
        "vault=https%3A%2F%2F-a.org",
        "vault=https%3A%2F%2Fa-.org",
        "vault=https%3A%2F%2Fa.1b",
        "vault=https%3A%2F%2F0x7f.1",
        "vault=https%3A%2F%2Fapi.pocketnutrition.org%3Bx.evil.com",
        "vault=https%3A%2F%2Fa.org%2Cb.com",
        "vault=https%3A%2F%2Fa.org%2F%7Bx%7D",
        "vault=https%3A%2F%2Fa.org%2F%252541",
        "vault=https%3A%2F%2Fa.org%3A0",
        "vault=https%3A%2F%2Fa.org%3A99999",
        "vault=https%3A%2F%2Fa.org%3A",
        "vault=https%3A%2F%2F%5B%3A%3A1%5D",
    ])
    func refusesUnusualAddress(bad: String) {
        #expect(parse(bad) == nil)
    }

    @Test("home server addresses are accepted", arguments: [
        "raspberrypi",
        "my-vault.lan:8443",
        "192.168.1.84:8444/v1/",
        "a1.b2.example.org/x_y~z",
    ])
    func acceptsHomeAddress(address: String) {
        #expect(parse("vault=https://\(address)") != nil)
    }

    @Test("an address too long to leave the rest of the confirmation in view is refused")
    func refusesLongAddress() {
        let base = "https://a.org/"
        #expect(parse("vault=" + base + String(repeating: "x", count: 100 - base.count)) != nil)
        #expect(parse("vault=" + base + String(repeating: "x", count: 101 - base.count)) == nil)
    }

    @Test("a key needs a recognition server and must fit in a header")
    func refusesBadKey() {
        #expect(parse("\(vault)&recognition_key=abc") == nil)
        for bad in ["", "a%20b", "a%0Ab", "cl%C3%A9", String(repeating: "k", count: 513)] {
            #expect(parse("\(recognition)&recognition_key=\(bad)") == nil)
        }
        #expect(parse("\(recognition)&recognition_key=a&recognition_key=b") == nil)
        // An unencoded # would silently cut the key short.
        #expect(parse("\(recognition)&recognition_key=abc#def") == nil)
    }

    @Test("other links are not server links")
    func refusesOtherLinks() {
        #expect(parseServerLink("pocketnutrition://dishes?\(vault)") == nil)
        #expect(parseServerLink("pocketnutrition://servers/more?\(vault)") == nil)
        #expect(parseServerLink("https://servers?\(vault)") == nil)
        #expect(isPocketNutritionLink("pocketnutrition://anything"))
        #expect(!isPocketNutritionLink("file:///tmp/a.pndishes"))
        #expect(!isPocketNutritionLink("content://drive/a.pndishes"))
    }

    @Test("a punycode host is shown as punycode, never as the look-alike it stands for")
    func showsPunycode() {
        #expect(parse("vault=https%3A%2F%2Fxn--pocketnutrtion-dlb.org")?.entries.first?.address == "xn--pocketnutrtion-dlb.org")
    }

    @Test("the key is never printed")
    func hidesKey() throws {
        let link = try #require(parse("\(recognition)&recognition_key=s3cret"))
        #expect(!"\(link)".contains("s3cret"))
        #expect(!String(reflecting: link).contains("s3cret"))
        var dumped = ""
        dump(link, to: &dumped)
        #expect(!dumped.contains("s3cret"))
    }

    // MARK: - Applying it

    /// Records what was saved, in order.
    private final class Settings {
        var saved: [String] = []
        var acceptsRecognition = true

        func apply(_ link: ServerLink, linkedVault: String? = nil) -> ServerLinkOutcome {
            applyServerLink(
                link, linkedVault: linkedVault.flatMap { URL(string: $0) },
                saveRecognition: { url, key in
                    guard self.acceptsRecognition else { return false }
                    self.saved.append("recognition \(url.absoluteString) \(key ?? "-")")
                    return true
                },
                saveNutrition: { self.saved.append("nutrition \($0.absoluteString)") },
                saveVault: { self.saved.append("vault \($0.absoluteString)") })
        }
    }

    @Test("only the servers of the link are saved")
    func savesOnlyListedServers() throws {
        let settings = Settings()
        #expect(settings.apply(try #require(parse(nutrition))) == .applied(vault: .unchanged))
        #expect(settings.saved == ["nutrition https://api.example.org"])

        let both = Settings()
        #expect(both.apply(try #require(parse("\(recognition)&\(vault)&recognition_key=k"))) == .applied(vault: .open))
        #expect(both.saved == ["recognition https://recognition.example.org k", "vault https://vault.example.org"])
    }

    @Test("a key that cannot be stored changes nothing")
    func failsWhole() throws {
        let settings = Settings()
        settings.acceptsRecognition = false
        #expect(settings.apply(try #require(parse("\(nutrition)&\(vault)&\(recognition)&recognition_key=k"))) == .failed)
        #expect(settings.saved.isEmpty)
    }

    @Test("a phone linked to another vault keeps it, and the other servers are saved")
    func keepsOtherVault() throws {
        let settings = Settings()
        let outcome = settings.apply(try #require(parse("\(vault)&\(recognition)")), linkedVault: "https://vault.pocketnutrition.org")
        #expect(outcome == .applied(vault: .kept(
            current: "vault.pocketnutrition.org", requested: "vault.example.org", recognitionMayRefuse: true)))
        #expect(settings.saved == ["recognition https://recognition.example.org -"])

        let alone = Settings()
        #expect(alone.apply(try #require(parse(vault)), linkedVault: "https://vault.pocketnutrition.org") == .applied(vault: .kept(
            current: "vault.pocketnutrition.org", requested: "vault.example.org", recognitionMayRefuse: false)))
        #expect(alone.saved.isEmpty)
    }

    @Test("a phone already linked to this vault: nothing changes for it")
    func sameVault() throws {
        for linked in ["https://vault.example.org", "https://VAULT.example.org/", "https://vault.example.org:443"] {
            let settings = Settings()
            #expect(settings.apply(try #require(parse(vault)), linkedVault: linked) == .applied(vault: .unchanged))
            #expect(settings.saved.isEmpty)
        }
        // Another port or path is another vault.
        let settings = Settings()
        #expect(settings.apply(try #require(parse(vault)), linkedVault: "https://vault.example.org:8444") != .applied(vault: .unchanged))
    }

    @Test("a link without a vault says nothing about the linked one")
    func noVaultInLink() throws {
        let settings = Settings()
        #expect(settings.apply(try #require(parse(nutrition)), linkedVault: "https://vault.pocketnutrition.org") == .applied(vault: .unchanged))
    }
}
