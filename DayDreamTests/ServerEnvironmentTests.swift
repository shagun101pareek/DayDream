import XCTest
@testable import DayDream

final class ServerEnvironmentTests: XCTestCase {
    func testLocalDevelopmentDefaults() {
        let env = ServerEnvironment.localDevelopment
        XCTAssertEqual(env.apiConfiguration.baseURL.absoluteString, "http://127.0.0.1:3000/api/v1")
        XCTAssertEqual(env.collabWebSocketURL.absoluteString, "ws://127.0.0.1:3000/collab")
        XCTAssertEqual(env.displayHost, "127.0.0.1")
    }

    func testCustomEnvironment() throws {
        let api = try XCTUnwrap(URL(string: "https://api.example.com/api/v1"))
        let ws = try XCTUnwrap(URL(string: "wss://api.example.com/collab"))
        let env = ServerEnvironment.custom(apiBaseURL: api, collabWebSocketURL: ws)
        XCTAssertEqual(env.apiConfiguration.baseURL, api)
        XCTAssertEqual(env.collabWebSocketURL, ws)
        XCTAssertEqual(env.displayHost, "api.example.com")
    }
}
