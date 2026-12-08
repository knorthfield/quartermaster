import Foundation
import FoundationModels

/// What the on-device Apple Intelligence model understood from a search text.
/// The parts are short phrases. `SearchQueryParser` changes them into dates and sizes,
/// because the model is not reliable at arithmetic.
@Generable(description: "The parts of a search for files on a Mac")
struct SearchUnderstanding {
    @Guide(description: "The kinds of file asked for, from this list only: pdf, screenshot, image, video, audio, spreadsheet, presentation, document, zip, archive, installer, app. Empty if the search names no kind.")
    var kinds: [String]
    @Guide(description: "The time of the files as a short English phrase, such as 'today', 'yesterday', 'last week', 'this month', 'last year', 'august', 'august 2025', '2024', 'older than 6 months' or 'last 30 days'. Null if the search names no time.")
    var date: String?
    @Guide(description: "The smallest size as a number and a unit, such as '5 mb' or '1 gb'. Null if the search gives no lower limit.")
    var minimumSize: String?
    @Guide(description: "The largest size as a number and a unit, such as '500 kb'. Null if the search gives no upper limit.")
    var maximumSize: String?
    @Guide(description: "Where the files came from: a site or app such as 'gmail', 'google drive', 'slack', 'github' or 'example.com', or a device such as 'iphone' or 'camera'. Null if the search names no source.")
    var source: String?
    @Guide(description: "The other words to find in the name or the text of the files. Do not repeat the kind, time, size or source here.")
    var words: [String]
}

enum IntelligentSearch {
    static var isAvailable: Bool { SystemLanguageModel.default.availability == .available }

    private static let instructions = """
        You read a search that a person typed to find files on a Mac. Divide it into its parts. \
        Do not answer the person and do not add parts that are not in the search.
        Example: "big movies i got through email this spring that mention budget" gives kinds ["video"], \
        date null, minimumSize "500 mb", source "gmail", words ["budget"].
        Example: "invoices my accountant sent me last month" gives kinds [], date "last month", words ["invoice"].
        """

    static func understand(_ text: String) async throws -> SearchUnderstanding {
        let session = LanguageModelSession(instructions: instructions)
        return try await session.respond(to: text, generating: SearchUnderstanding.self,
                                         options: GenerationOptions(temperature: 0)).content
    }
}
