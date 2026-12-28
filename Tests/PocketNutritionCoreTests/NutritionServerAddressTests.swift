// SPDX-License-Identifier: MPL-2.0

import Foundation
import Testing

import PocketNutritionCore

/// The nutrition server address field. Android's `ApiSettingsTest` asserts the same cases.
@Suite("nutrition server address")
struct NutritionServerAddressTests {
    @Test("https with a host is accepted")
    func acceptsHttps() {
        #expect(nutritionServerURL("https://api.pocketnutrition.org") != nil)
        #expect(nutritionServerURL("https://192.168.1.5:8443") != nil)
        #expect(nutritionServerURL("HTTPS://my-server.example/api") != nil)
    }

    @Test("http is refused: the app can never reach it")
    func refusesHttp() {
        #expect(nutritionServerURL("http://192.168.1.5:8080") == nil)
        #expect(nutritionServerURL("http://localhost:8080") == nil)
    }

    @Test("blank, bare host, other scheme and missing host are refused")
    func refusesUnusable() {
        #expect(nutritionServerURL("") == nil)
        #expect(nutritionServerURL("192.168.1.5") == nil)
        #expect(nutritionServerURL("ftp://example.org") == nil)
        #expect(nutritionServerURL("https://") == nil)
    }

    @Test("the name a token is made for is the host contacted", arguments: [
        ("https://api.pocketnutrition.org", "api.pocketnutrition.org"),
        ("HTTPS://My-Server.example:443/api/", "my-server.example"),
        ("https://192.168.1.5:8443", "192.168.1.5:8443"),
        ("https://[::1]:8443", "[::1]:8443"),
        ("https://api.pocketnutrition.org@evil.example", "evil.example"),
    ])
    func audience(address: String, expected: String) throws {
        #expect(nutritionServerAudience(try #require(URL(string: address))) == expected)
    }
}
