import Testing
@testable import UsageCore

@Suite("UsageFormat")
struct UsageFormatTests {
    @Test("formats percentages", arguments: [
        (0.016, "1.6%"),
        (0.0, "0.0%"),
        (0.42, "42%"),
        (1.05, "105%"),
    ])
    func percent(ratio: Double, expected: String) {
        #expect(UsageFormat.percent(ratio) == expected)
    }

    @Test("formats token counts", arguments: [
        (950, "950"),
        (12_300, "12.3K"),
        (4_560_000, "4.56M"),
        (142_000_000, "142M"),
    ])
    func tokens(count: Int, expected: String) {
        #expect(UsageFormat.tokens(count) == expected)
    }

    @Test("formats elapsed time", arguments: [
        (20.0, "방금"),
        (300.0, "5분 전"),
        (7_200.0, "2시간 전"),
    ])
    func ago(interval: Double, expected: String) {
        #expect(UsageFormat.ago(interval) == expected)
    }
}
