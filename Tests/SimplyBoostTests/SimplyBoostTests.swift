import XCTest
@testable import SimplyBoost

final class SimplyBoostTests: XCTestCase {
    private func hex(_ bytes: [UInt8]) -> String { bytes.map { String(format: "%02x", $0) }.joined() }

    func testSHA256KnownVectors() {
        XCTAssertEqual(hex(HMACSHA256.sha256(Array("abc".utf8))),
                       "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        XCTAssertEqual(hex(HMACSHA256.sha256([])),
                       "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    }

    func testHMACRFC4231() {
        XCTAssertEqual(HMACSHA256.hex(key: Array("Jefe".utf8), message: Array("what do ya want for nothing?".utf8)),
                       "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843")
    }

    func testWebhookRoundTrip() {
        let secret = "whsec_test"
        let body = Data(#"{"event":"lead.created"}"#.utf8)
        let header = signatureHeader(secret: secret, rawBody: body, timestamp: 1_700_000_000)
        XCTAssertTrue(verifyWebhook(secret: secret, rawBody: body, header: header, now: 1_700_000_010))
        XCTAssertFalse(verifyWebhook(secret: secret, rawBody: body, header: header, now: 1_700_001_000))
        XCTAssertFalse(verifyWebhook(secret: "other", rawBody: body, header: header, now: 1_700_000_010))
        XCTAssertFalse(verifyWebhook(secret: secret, rawBody: Data("tampered".utf8), header: header, now: 1_700_000_010))
        XCTAssertNil(parseSignatureHeader("garbage"))
    }

    func testLeadTiers() {
        XCTAssertEqual(leadTier(-5), "cold")
        XCTAssertEqual(leadTier(40), "warm")
        XCTAssertEqual(leadTier(82), "hot")
        XCTAssertEqual(clampLeadScore(140), 100)
    }

    func testLeadDecoding() throws {
        let lead = try Lead.fromJSON(Data(#"{"id":"l1","name":"Ada","score":150,"channel":"whatsapp"}"#.utf8))
        XCTAssertEqual(lead.id, "l1")
        XCTAssertEqual(lead.score, 100)
        XCTAssertEqual(lead.email, "")
    }

    func testURLBuilding() {
        let client = SimplyBoost(apiKey: "k")
        XCTAssertEqual(client.url(for: "/leads").absoluteString, "https://simplyboost.io/api/leads")
    }
}
