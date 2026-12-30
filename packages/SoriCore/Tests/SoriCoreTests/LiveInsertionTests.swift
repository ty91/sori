import Testing
@testable import SoriCore

struct LiveInsertionTests {
    @Test func insertsOnlyWhatIsNew() {
        var insertion = LiveInsertion()
        #expect(insertion.advance(to: "안녕", after: nil) == "안녕")
        #expect(insertion.advance(to: "안녕", after: "녕") == "")
        #expect(insertion.advance(to: "안녕하세요. 반가워요", after: "녕") == "하세요. 반가워요")
    }

    @Test func separatesFromExistingTextOnce() {
        var insertion = LiveInsertion()
        #expect(insertion.advance(to: " 네", after: ".") == " 네")
        #expect(insertion.advance(to: " 네 좋아요", after: "네") == " 좋아요")
    }

    @Test func holdsTrailingSpaceUntilMoreTextArrives() {
        var insertion = LiveInsertion()
        #expect(insertion.advance(to: "좋아요. ", after: nil) == "좋아요.")
        #expect(insertion.advance(to: "좋아요. 다음", after: ".") == " 다음")
    }

    @Test func ignoresWhitespaceOnlyText() {
        var insertion = LiveInsertion()
        #expect(insertion.advance(to: "  ", after: "다") == "")
    }
}
