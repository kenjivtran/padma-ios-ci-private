import XCTest
@testable import WakaLocal

final class PodcastOrderingTests: XCTestCase {
    private func episode(_ number: Int, duration: Double = 300) -> PodcastEpisode {
        PodcastEpisode(id: String(number), showID: "one", episodeNumber: number, title: "Test",
                       summary: "", durationSeconds: duration, publishedLabel: "")
    }

    func testNoncontiguousAndReversedEpisodesFollowPlaylistOrder() {
        let list = [episode(101), episode(17), episode(5)]
        for (index, item) in list.enumerated() {
            XCTAssertEqual(PodcastResume.index(of: item, showID: "one", episodes: list), index)
        }
    }

    func testInvalidEpisodeCannotReplaceCurrentPlayback() {
        let list = [episode(101), episode(0), episode(8, duration: .infinity)]
        XCTAssertNil(PodcastResume.index(of: list[0], showID: "two", episodes: list))
        XCTAssertNil(PodcastResume.index(of: episode(7), showID: "one", episodes: list))
        for item in list.dropFirst() {
            XCTAssertNil(PodcastResume.index(of: item, showID: "one", episodes: list))
        }
    }
}
