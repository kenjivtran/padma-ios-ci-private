import XCTest
@testable import WakaLocal

final class ProfileLinkTests: XCTestCase {
    func testLocalProfilesRoundTrip() {
        XCTAssertEqual(ProfileLink.ids.count, 5)
        for (local, core) in ProfileLink.ids {
            XCTAssertEqual(ProfileLink.local(core), local)
        }
        XCTAssertEqual(ProfileLink.local("userTrial"), "acct-user-d")
        XCTAssertEqual(ProfileLink.local("userExpired"), "acct-user-c")
        XCTAssertEqual(ProfileLink.local("guest"), "acct-guest")
    }
    func testUnknownProfileHasNoFallback() {
        XCTAssertNil(ProfileLink.local("unknown"))
        XCTAssertNil(ProfileLink.ids["unknown"])
    }
}
