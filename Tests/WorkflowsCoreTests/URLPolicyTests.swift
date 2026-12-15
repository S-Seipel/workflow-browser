import Foundation
import XCTest
@testable import WorkflowsCore

final class URLPolicyTests: XCTestCase {
    func testAddressBarResolvesSecureHostsAndLoopbackDevelopmentURLs() {
        XCTAssertEqual(URLPolicy.navigableURL(from: " example.com/path?q=swift ")?.absoluteString, "https://example.com/path?q=swift")
        XCTAssertEqual(URLPolicy.navigableURL(from: "localhost:3000/api")?.absoluteString, "http://localhost:3000/api")
        XCTAssertEqual(URLPolicy.navigableURL(from: "127.0.0.1:8080")?.scheme, "http")
        XCTAssertEqual(URLPolicy.navigableURL(from: "app.localhost:3000")?.scheme, "http")
        XCTAssertEqual(URLPolicy.navigableURL(from: "[::1]:8080/")?.scheme, "http")
        XCTAssertEqual(URLPolicy.navigableURL(from: "::1")?.absoluteString, "http://[::1]")
        XCTAssertEqual(URLPolicy.navigableURL(from: "https://localhost:8443")?.scheme, "https")
    }

    func testSearchTermsAreEncodedAsOneQueryValue() throws {
        let phrase = "Swift async & await + actors"
        let url = try XCTUnwrap(URLPolicy.navigableURL(from: phrase))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.host, "www.google.com")
        XCTAssertEqual(components.queryItems, [URLQueryItem(name: "q", value: phrase)])
        let operatorURL = try XCTUnwrap(URLPolicy.navigableURL(from: "site:github.com Swift"))
        XCTAssertEqual(URLComponents(url: operatorURL, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, "site:github.com Swift")
    }

    func testNavigationDoesNotExecuteExternalOrActiveContentSchemes() {
        for input in ["javascript:alert(1)", "file:///etc/passwd", "data:text/html,hello", "mailto:person@example.test", "", "  "] {
            XCTAssertNil(URLPolicy.navigableURL(from: input), input)
        }
        XCTAssertEqual(URLPolicy.navigableURL(from: "about:blank")?.absoluteString, "about:blank")
    }

    func testPersistenceRemovesUserInfoButKeepsOrdinaryQueriesAndHashRoutes() throws {
        let url = try XCTUnwrap(URL(string: "https://user:password@example.test/search?q=swift&page=2#/results"))
        XCTAssertEqual(URLPolicy.persistentURL(url), "https://example.test/search?q=swift&page=2#/results")
        let codeSearch = try XCTUnwrap(URL(string: "https://example.test/search?code=swift&language=es"))
        XCTAssertEqual(URLPolicy.persistentURL(codeSearch), codeSearch.absoluteString)
        let ordinaryHash = try XCTUnwrap(URL(string: "https://example.test/#/search?q=swift&page=2"))
        XCTAssertEqual(URLPolicy.persistentURL(ordinaryHash), ordinaryHash.absoluteString)
        let encodedValue = try XCTUnwrap(URL(string: "https://example.test/#/search?q=hello%26token%3Dexample"))
        XCTAssertEqual(URLPolicy.persistentURL(encodedValue), encodedValue.absoluteString)
    }

    func testKnownAuthenticationSecretsAreExcludedFromDocuments() throws {
        let addresses = [
            "https://example.test/callback?code=secret&state=nonce",
            "https://example.test/?code=secret&state=nonce",
            "https://example.test/oauth?code=secret",
            "https://example.test/login?client_id=client&redirect_uri=https%3A%2F%2Fexample.test",
            "https://example.test/?access_token=secret",
            "https://example.test/?%61ccess_token=secret",
            "https://example.test/?client-secret=secret",
            "https://example.test/#id_token=secret&state=nonce",
            "https://example.test/#/callback?access_token=secret",
            "https://example.test/#/callback?code=secret",
            "https://example.test/?SAMLResponse=secret",
            "https://example.test/download?X-Amz-Signature=secret"
        ]
        for address in addresses {
            let url = try XCTUnwrap(URL(string: address))
            XCTAssertNil(URLPolicy.persistentURL(url), address)
        }
    }

    func testTransientNavigationRemainsUsableInMemoryButNotRestorable() throws {
        let address = "https://example.test/callback?code=secret&state=nonce"
        let navigable = try XCTUnwrap(URLPolicy.navigableURL(from: address))
        XCTAssertEqual(navigable.absoluteString, address)
        XCTAssertNil(URLPolicy.persistentURL(navigable))
    }

    func testPersistenceRejectsNonWebSchemesAndAcceptsOnlyBlankAboutPage() throws {
        for address in ["file:///tmp/report.html", "data:text/plain,hello", "about:config", "custom://example.test/"] {
            XCTAssertNil(URLPolicy.persistentURL(try XCTUnwrap(URL(string: address))))
        }
        XCTAssertEqual(URLPolicy.persistentURL(try XCTUnwrap(URL(string: "about:blank"))), "about:blank")
    }
}
