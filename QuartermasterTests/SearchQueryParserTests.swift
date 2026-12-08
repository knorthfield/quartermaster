import Foundation
import Testing
@testable import Quartermaster

private var utc: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    calendar.firstWeekday = 2
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day))!
}

/// Tuesday 8 December 2026, 12:00 UTC.
private let parser = SearchQueryParser(now: date(2026, 12, 8).addingTimeInterval(12 * 3600), calendar: utc)

@Test func kindDateAndSize() {
    let query = parser.parse("pdfs from last week over 5 mb")
    #expect(query.kinds == [.pdf])
    #expect(query.after == date(2026, 11, 30))
    #expect(query.before == date(2026, 12, 7))
    #expect(query.minSize == 5_000_000)
    #expect(query.words.isEmpty)
    #expect(query.chips == ["PDFs", "Last week", "> 5 MB"])
}

@Test func deviceAndMonth() {
    let query = parser.parse("videos from my iphone in august")
    #expect(query.kinds == [.video])
    #expect(query.source == .device("iphone"))
    #expect(query.after == date(2026, 8, 1))
    #expect(query.before == date(2026, 9, 1))
    #expect(query.words.isEmpty)
}

@Test func aMonthWithoutAYearIsTheMostRecentOne() {
    #expect(parser.parse("photos in december").after == date(2026, 12, 1))
    #expect(parser.parse("photos in january 2024").after == date(2024, 1, 1))
}

@Test func wordsThatAreLeftAreSearchWords() {
    let query = parser.parse("screenshots with wifi password")
    #expect(query.kinds == [.screenshot])
    #expect(query.words == ["wifi", "password"])
}

@Test func sizeAndAge() {
    let query = parser.parse("zips bigger than 1gb older than 6 months")
    #expect(query.kinds == [.zip])
    #expect(query.minSize == 1_000_000_000)
    #expect(query.before == date(2026, 6, 8).addingTimeInterval(12 * 3600))
    #expect(query.after == nil)
    #expect(query.words.isEmpty)
}

@Test func downloadSource() {
    let query = parser.parse("pdfs from gmail")
    #expect(query.kinds == [.pdf])
    #expect(query.source == .download(name: "Gmail", hosts: ["mail.google.com", "mail-attachment.googleusercontent.com"]))
    #expect(parser.parse("images from example.com").source == .download(name: "example.com", hosts: ["example.com"]))
}

@Test func plainWordsOnly() {
    let query = parser.parse("Invoice 2024")
    #expect(query.kinds.isEmpty)
    #expect(query.words == ["invoice", "2024"])
}

@Test func emptyTextIsAnEmptyQuery() {
    #expect(parser.parse("  ").isEmpty)
    #expect(parser.parse("").predicate == nil)
}

@Test(arguments: [
    "pdfs from last week over 5 mb", "videos from my iphone in august", "screenshots with wifi password",
    "zips bigger than 1gb older than 6 months", "pdfs from gmail", "installers under 2 gb from 2025", "report",
])
func spotlightAcceptsTheSearchPredicate(text: String) throws {
    let query = NSMetadataQuery()
    query.predicate = try #require(parser.parse(text).predicate)
    query.searchScopes = [NSMetadataQueryUserHomeScope]
}

@Test func thePartsFromTheModelGoThroughTheSameRules() {
    let understanding = SearchUnderstanding(kinds: ["video"], date: "August", minimumSize: "500 mb", maximumSize: nil,
                                            source: "gmail", words: ["Budget", "the"])
    let query = parser.query(from: understanding)
    #expect(query.kinds == [.video])
    #expect(query.after == date(2026, 8, 1))
    #expect(query.minSize == 500_000_000)
    #expect(query.source == .download(name: "Gmail", hosts: ["mail.google.com", "mail-attachment.googleusercontent.com"]))
    #expect(query.words == ["budget"])
}

@Test func partsThatTheModelLeftEmptyGiveNoFilter() {
    let understanding = SearchUnderstanding(kinds: [], date: nil, minimumSize: nil, maximumSize: nil, source: nil, words: ["invoice"])
    #expect(parser.query(from: understanding) == SearchQuery(words: ["invoice"]))
}
