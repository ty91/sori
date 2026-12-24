import Testing
@testable import SoriCore

struct TextJoinTests {
    @Test(arguments: ["?", "다", ".", "a", ")"] as [Character])
    func separatesFromExistingText(_ character: Character) {
        #expect(TextJoin.separator(after: character) == " ")
    }

    @Test(arguments: [nil, " ", "\n", "(", "“", "\u{200B}"] as [Character?])
    func addsNothingWhereSpaceIsUnwanted(_ character: Character?) {
        #expect(TextJoin.separator(after: character) == "")
    }
}
