import XCTest
@testable import MacKeyRollCore

final class ReleaseUpdateTests: XCTestCase {
    func testSemanticVersionParsingAndComparison() {
        let v1 = SemanticVersion(string: "v1.0.0")
        let v12 = SemanticVersion(string: "1.2")
        let v121Beta = SemanticVersion(string: "1.2.1-beta.1")

        XCTAssertEqual(v1?.description, "1.0.0")
        XCTAssertEqual(v12?.description, "1.2.0")
        XCTAssertEqual(v121Beta?.description, "1.2.1")
        XCTAssertLessThan(v1!, v12!)
        XCTAssertLessThan(v12!, v121Beta!)
        XCTAssertNil(SemanticVersion(string: "invalid"))
        XCTAssertNil(SemanticVersion(string: "1"))
    }

    func testGitHubReleaseURLParser() {
        let tagURL = URL(string: "https://github.com/ygercan/MacKeyRoll/releases/tag/v1.4.2")!
        XCTAssertEqual(GitHubReleaseURLParser.extractTag(from: tagURL), "v1.4.2")
        XCTAssertFalse(GitHubReleaseURLParser.isReleasesIndexURL(tagURL))

        let indexURL = URL(string: "https://github.com/ygercan/MacKeyRoll/releases")!
        XCTAssertNil(GitHubReleaseURLParser.extractTag(from: indexURL))
        XCTAssertTrue(GitHubReleaseURLParser.isReleasesIndexURL(indexURL))
    }

    func testUpdateCheckSchedulerRespectsOptInAndWeeklyInterval() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)

        XCTAssertFalse(UpdateCheckScheduler.shouldRunAutomaticCheck(isEnabled: false, lastCheckedAt: nil, now: now))
        XCTAssertTrue(UpdateCheckScheduler.shouldRunAutomaticCheck(isEnabled: true, lastCheckedAt: nil, now: now))

        let sixDaysAgo = now.addingTimeInterval(-(6 * 24 * 60 * 60))
        XCTAssertFalse(UpdateCheckScheduler.shouldRunAutomaticCheck(isEnabled: true, lastCheckedAt: sixDaysAgo, now: now))

        let eightDaysAgo = now.addingTimeInterval(-(8 * 24 * 60 * 60))
        XCTAssertTrue(UpdateCheckScheduler.shouldRunAutomaticCheck(isEnabled: true, lastCheckedAt: eightDaysAgo, now: now))
    }
}
