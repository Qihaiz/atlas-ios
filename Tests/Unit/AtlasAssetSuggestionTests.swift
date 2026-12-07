import XCTest
@testable import Atlas

final class AtlasAssetSuggestionTests: XCTestCase {
    func testExplicitAssetKindWordsAreConservative() {
        let examples: [(String, EntityKind)] = [
            ("日常银行卡", .card), ("旅行信用卡", .card), ("工资借记卡", .card), ("备用储蓄卡", .card),
            ("Travel CREDIT CARD", .card), ("Personal bank card", .card), ("Backup debit-card", .card),
            ("东京服务器", .server), ("家庭云主机", .server), ("测试虚拟主机", .server),
            ("Backup SERVER", .server), ("日本VPS", .server),
            ("音乐订阅", .subscription), ("Monthly subscription", .subscription),
            ("个人域名", .domain), ("Family domain", .domain)
        ]
        for (name, kind) in examples {
            XCTAssertEqual(AssetKindSuggestion.suggest(for: name), kind, name)
        }
        for name in ["discard", "serverless architecture", "subscriber list", "domainname", "card", "显卡", "会员卡", "SIM卡"] {
            XCTAssertNil(AssetKindSuggestion.suggest(for: name), name)
        }
    }

    func testDomainsAndHTTPURLsUseValidatedHosts() {
        let examples = [
            "example.com", "  WWW.Example.COM  ", "my-server.example.org", "server.example.com",
            "xn--fsqu00a.xn--p1ai", "https://example.com", "HTTP://EXAMPLE.COM:8080/path?renew=1#note",
            "https://example.com/subscription/credit-card?server=1", "https://example.com/report.pdf",
            "https://example.zip/backup", "https://example.com/hello%20world",
            "https://example.com/%E4%B8%AD", "https://example.com/path@backup",
            "https://example.com/?contact=me@example.org"
        ]
        for name in examples {
            XCTAssertEqual(AssetKindSuggestion.suggest(for: name), .domain, name)
        }
        for name in ["-example.com", "example-.com", "example..com", "example.c", "example.123", "localhost",
                     "中文.example", "example.com.", String(repeating: "a", count: 64) + ".com"] {
            XCTAssertNil(AssetKindSuggestion.suggest(for: name), name)
        }
    }

    func testIPv4AndMalformedAddressesDoNotFallBackToKeywords() {
        for name in ["192.0.2.42", "0.0.0.0", "255.255.255.255", "http://192.0.2.42:8080/subscription", "https://198.51.100.7"] {
            XCTAssertEqual(AssetKindSuggestion.suggest(for: name), .server, name)
        }
        let rejected = [
            "256.1.1.1", "192.0.2", "192..2.1", "192.0.2.1.5", "192.00.2.1", "-1.2.3.4",
            "1.2.3.4a", "0x7f.0.0.1", "+192.0.2.1", "http://256.0.0.1/server", "http://server",
            "http:///subscription.example.com", "https://user:pass@server.example.com", "https://@example.com",
            "https://user@example.com",
            "https://example.com:abc/server", "https://example.com:65536", "https://example.com:0",
            "https://example.com:/subscription", "https://example.com:12:34", "https://server.example.com/%",
            "https://server.example.com/%G0", "https://server.example.com/%0", "https://example.com/bad path",
            "https://example.com/%00", "https://example.com/%0a", "https://example.com/%7F",
            "https://example.com/server\n", "https://example.com\\server", "ftp://server.example.com",
            "file:///subscription.json", "https://[::1]/", "https://example.com/订阅"
        ]
        for name in rejected {
            XCTAssertNil(AssetKindSuggestion.suggest(for: name), name)
        }
    }

    func testConflictingTypeWordsProduceNoSuggestion() {
        for name in ["信用卡订阅", "服务器域名", "subscription server", "bank card domain", "VPS Subscription", "domain 信用卡"] {
            XCTAssertNil(AssetKindSuggestion.suggest(for: name), name)
        }
        // Repeating evidence for the same category is not a conflict.
        XCTAssertEqual(AssetKindSuggestion.suggest(for: "服务器 VPS"), .server)
        XCTAssertEqual(AssetKindSuggestion.suggest(for: "信用卡 bank card"), .card)
        XCTAssertEqual(AssetKindSuggestion.suggest(for: "域名 domain"), .domain)
    }

    func testContactsBrandsNumbersAndLocalFilesRemainUnclassified() {
        let examples = [
            "Google", "AWS", "ChatGPT Plus", "Netflix", "招商银行", "Visa", "1234567812345678", "１２３４５",
            "me@example.com", "订阅 user@example.com", "银行卡123@example.com", "my server notes.txt",
            "server.json", "server.swift", "credit-card.pdf", "report.zip", "document.docx", "photo.HEIC",
            "backup.tar.gz", "app.ipa", "/Users/user/server", "C:\\server.txt", "生日礼物"
        ]
        for name in examples {
            XCTAssertNil(AssetKindSuggestion.suggest(for: name), name)
        }
    }

    func testUTF8InputLimitRejectsWholeInputWithoutTruncating() {
        let ascii = "subscription " + String(repeating: "x", count: 243)
        let chinese = "订阅" + String(repeating: "x", count: 250)
        let emoji = "订阅" + String(repeating: "🔐", count: 62) + "aa"
        for name in [ascii, chinese, emoji] {
            XCTAssertEqual(name.utf8.count, 256)
            XCTAssertEqual(AssetKindSuggestion.suggest(for: name), .subscription)
            XCTAssertNil(AssetKindSuggestion.suggest(for: name + "x"), "An oversized input must not be classified by a valid prefix.")
        }
        XCTAssertNil(AssetKindSuggestion.suggest(for: "subscription" + String(repeating: " ", count: 245)),
                     "The byte limit applies before whitespace trimming.")
        XCTAssertNil(AssetKindSuggestion.suggest(for: "服务器" + String(repeating: "x", count: 10_000)))
        for name in ["", "   ", "服务器\u{0000}", "订阅\t"] {
            XCTAssertNil(AssetKindSuggestion.suggest(for: name))
        }
    }
}
