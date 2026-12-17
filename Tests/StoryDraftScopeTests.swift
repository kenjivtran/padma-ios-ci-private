import XCTest
@testable import WakaLocal

final class StoryDraftScopeTests: XCTestCase {
    func testAccountSwitchRejectsOldEditor() {
        let scope = StoryDraftScope(owner: "a", story: "book", chapter: 1)
        XCTAssertTrue(scope.accepts("a"))
        XCTAssertFalse(scope.accepts("b"))
    }
    func testChapterAndStoryChangeEditorIdentity() {
        let scope = StoryDraftScope(owner: "a", story: "book", chapter: 1)
        XCTAssertNotEqual(scope, StoryDraftScope(owner: "a", story: "book", chapter: 2))
        XCTAssertNotEqual(scope, StoryDraftScope(owner: "a", story: "other", chapter: 1))
    }
}
