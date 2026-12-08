import Foundation

/// Reads a plain-English search, such as "pdfs from last week over 5 mb".
struct SearchQueryParser {
    var now = Date()
    var calendar = Calendar.current

    private static let months = ["january", "february", "march", "april", "may", "june", "july", "august",
                                 "september", "october", "november", "december"]
    private static let devices = ["iphone", "ipad", "camera"]
    private static let fillerWords: Set<String> = [
        "a", "an", "the", "my", "from", "in", "on", "with", "and", "of", "that", "containing", "contain",
        "contains", "named", "called", "about", "file", "files", "than",
    ]

    func parse(_ text: String) -> SearchQuery {
        var rest = " " + text.lowercased() + " "
        var query = SearchQuery()
        takeSize(from: &rest, into: &query)
        takeAge(from: &rest, into: &query)
        takeDate(from: &rest, into: &query)
        takeSource(from: &rest, into: &query)
        for kind in SearchKind.allCases {
            let words = kind.words.joined(separator: "|")
            if take("\\b(?:\(words))s?\\b", from: &rest) != nil { query.kinds.append(kind) }
        }
        query.words = rest.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "." && $0 != "-" && $0 != "_" })
            .map(String.init)
            .filter { !Self.fillerWords.contains($0) }
        return query
    }

    /// Makes a query from the parts that the on-device model found. The phrases of the model go
    /// through the same rules as typed text, so dates and sizes are calculated, not generated.
    func query(from understanding: SearchUnderstanding) -> SearchQuery {
        var phrases = understanding.kinds
        if let date = understanding.date?.lowercased(), !date.isEmpty {
            let startsWithMonthOrYear = Self.months.contains { date.hasPrefix($0) } || date.first?.isNumber == true
            phrases.append(startsWithMonthOrYear ? "in " + date : date)
        }
        if let size = understanding.minimumSize, !size.isEmpty { phrases.append("over " + size) }
        if let size = understanding.maximumSize, !size.isEmpty { phrases.append("under " + size) }
        if let source = understanding.source, !source.isEmpty { phrases.append("from " + source) }
        var query = parse(phrases.joined(separator: " "))
        query.words = understanding.words.map { $0.lowercased() }.filter { !$0.isEmpty && !Self.fillerWords.contains($0) }
        return query
    }

    // MARK: Size

    private func takeSize(from rest: inout String, into query: inout SearchQuery) {
        let amount = "(\\d+(?:\\.\\d+)?)\\s*(kb|mb|gb|tb)\\b"
        if let groups = take("(?:over|bigger than|larger than|more than|above|at least|>)\\s*\(amount)", from: &rest) {
            query.minSize = bytes(groups)
        }
        if let groups = take("(?:under|smaller than|less than|below|at most|<)\\s*\(amount)", from: &rest) {
            query.maxSize = bytes(groups)
        }
    }

    private func bytes(_ groups: [String]) -> Int64 {
        let units: [String: Double] = ["kb": 1e3, "mb": 1e6, "gb": 1e9, "tb": 1e12]
        return Int64((Double(groups[0]) ?? 0) * (units[groups[1]] ?? 1))
    }

    // MARK: Dates

    private func takeAge(from rest: inout String, into query: inout SearchQuery) {
        let span = "(\\d+)\\s*(day|week|month|year)s?"
        if let groups = take("\\bolder than\\s+\(span)", from: &rest), let date = date(before: groups) {
            query.before = date
            query.dateLabel = "Older than \(groups[0]) \(groups[1])s"
        } else if let groups = take("\\b(?:newer than|(?:from |in )?(?:the )?(?:last|past))\\s+\(span)", from: &rest),
                  let date = date(before: groups) {
            query.after = date
            query.dateLabel = "Last \(groups[0]) \(groups[1])s"
        }
    }

    private func date(before groups: [String]) -> Date? {
        let components: [String: Calendar.Component] = ["day": .day, "week": .weekOfYear, "month": .month, "year": .year]
        guard let count = Int(groups[0]), let component = components[groups[1]] else { return nil }
        return calendar.date(byAdding: component, value: -count, to: now)
    }

    private func takeDate(from rest: inout String, into query: inout SearchQuery) {
        guard query.dateLabel == nil else { return }
        let preposition = "\\b(?:from |in |on |during )?"
        if take("\(preposition)today\\b", from: &rest) != nil {
            set(calendar.dateInterval(of: .day, for: now), label: "Today", in: &query)
        } else if take("\(preposition)yesterday\\b", from: &rest) != nil {
            set(interval(of: .day, back: 1), label: "Yesterday", in: &query)
        } else if let groups = take("\(preposition)(this|last) (week|month|year)\\b", from: &rest) {
            let components: [String: Calendar.Component] = ["week": .weekOfYear, "month": .month, "year": .year]
            let component = components[groups[1]]!
            set(interval(of: component, back: groups[0] == "last" ? 1 : 0),
                label: "\(groups[0].capitalized) \(groups[1])", in: &query)
        } else if let groups = take("\\b(?:from|in|during) (\(Self.months.joined(separator: "|")))(?: ((?:19|20)\\d{2}))?\\b", from: &rest) {
            let month = Self.months.firstIndex(of: groups[0])! + 1
            let currentYear = calendar.component(.year, from: now)
            // Without a year: the most recent time that this month started.
            let year = Int(groups[1]) ?? (month <= calendar.component(.month, from: now) ? currentYear : currentYear - 1)
            let start = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
            set(calendar.dateInterval(of: .month, for: start), label: "\(groups[0].capitalized) \(year)", in: &query)
        } else if let groups = take("\\b(?:from|in|during) ((?:19|20)\\d{2})\\b", from: &rest) {
            let start = calendar.date(from: DateComponents(year: Int(groups[0]), month: 1, day: 1))!
            set(calendar.dateInterval(of: .year, for: start), label: groups[0], in: &query)
        }
    }

    private func interval(of component: Calendar.Component, back count: Int) -> DateInterval? {
        calendar.date(byAdding: component, value: -count, to: now).flatMap { calendar.dateInterval(of: component, for: $0) }
    }

    private func set(_ interval: DateInterval?, label: String, in query: inout SearchQuery) {
        guard let interval else { return }
        query.after = interval.start
        query.before = interval.end
        query.dateLabel = label
    }

    // MARK: Source

    private func takeSource(from rest: inout String, into query: inout SearchQuery) {
        for (name, hosts) in DownloadSource.known {
            if take("\\bfrom (?:my )?\(NSRegularExpression.escapedPattern(for: name.lowercased()))\\b", from: &rest) != nil {
                query.source = .download(name: name, hosts: hosts)
                return
            }
        }
        if let groups = take("\\bfrom (?:my )?(\(Self.devices.joined(separator: "|")))\\b", from: &rest) {
            query.source = .device(groups[0])
        } else if let groups = take("\\bfrom ((?:[a-z0-9-]+\\.)+[a-z]{2,})\\b", from: &rest) {
            query.source = .download(name: groups[0], hosts: [groups[0]])
        }
    }

    // MARK: Matching

    /// Removes the first match of the pattern from the text. Gives the capture groups ("" for a group with no match).
    private func take(_ pattern: String, from rest: inout String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: rest, range: NSRange(rest.startIndex..., in: rest)),
              let whole = Range(match.range, in: rest) else { return nil }
        let groups = (1..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: rest).map { String(rest[$0]) } ?? ""
        }
        rest.replaceSubrange(whole, with: " ")
        return groups
    }
}
