import Foundation

/// The contents of the rules file of one folder.
struct HousekeepingRules: Codable, Equatable {
    var version = 1
    var rules: [HousekeepingRule] = []

    /// The hidden file in the folder that the rules are for.
    static let fileName = ".housekeeping.json"

    static func fileURL(in folder: URL) -> URL { folder.appending(path: fileName) }

    /// Reads a rules file. A person can write it by hand, so comments and trailing commas are permitted.
    init(data: Data) throws {
        let decoder = JSONDecoder()
        decoder.allowsJSON5 = true
        self = try decoder.decode(HousekeepingRules.self, from: data)
    }

    init(rules: [HousekeepingRule] = []) {
        self.rules = rules
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        guard version == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: container,
                                                   debugDescription: "This rules file is for a newer Quartermaster.")
        }
        rules = try container.decode([HousekeepingRule].self, forKey: .rules)
    }

    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self) + Data("\n".utf8)
    }
}

struct HousekeepingRule: Codable, Equatable {
    var name: String
    var enabled = true
    var when = Conditions()
    var then: Action

    /// All the conditions that are set must be true.
    struct Conditions: Codable, Equatable {
        var kinds: [SearchKind]?
        var extensions: [String]?
        var nameContains: String?
        /// The number of days after the file arrived in the folder.
        var olderThanDays: Int?
        var largerThanMB: Double?
        /// A download source: a known name such as "gmail", or a host such as "example.com".
        var from: String?

        /// A rule with no condition would act on all the files. Such a rule never runs.
        var isEmpty: Bool { self == Conditions() }
    }

    enum Action: Equatable {
        /// A folder: relative to the folder of the rules, absolute, or with `~`. Can contain tokens such as `{year}`.
        case moveTo(String)
        case trash
        case addTag(String)
    }

    init(name: String, enabled: Bool = true, when: Conditions = Conditions(), then: Action) {
        self.name = name
        self.enabled = enabled
        self.when = when
        self.then = then
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        when = try container.decode(Conditions.self, forKey: .when)
        then = try container.decode(Action.self, forKey: .then)
    }

    /// One line for the list of rules, such as "Screenshots, older than 1 day → Move to Screenshots/{year}".
    var summary: String {
        var parts: [String] = []
        if let kinds = when.kinds, !kinds.isEmpty { parts.append(kinds.map(\.title).joined(separator: " or ")) }
        if let extensions = when.extensions, !extensions.isEmpty { parts.append(extensions.map { "." + $0 }.joined(separator: " or ")) }
        if let text = when.nameContains, !text.isEmpty { parts.append("name contains “\(text)”") }
        if let days = when.olderThanDays { parts.append("older than \(days) \(days == 1 ? "day" : "days")") }
        if let size = when.largerThanMB { parts.append("larger than \(size.formatted()) MB") }
        if let source = when.from, !source.isEmpty { parts.append("from \(source)") }
        let action = switch then {
        case .moveTo(let path): "Move to \(path)"
        case .trash: "Move to Trash"
        case .addTag(let tag): "Add the tag “\(tag)”"
        }
        return (parts.isEmpty ? "No condition" : parts.joined(separator: ", ")) + " → " + action
    }
}

extension HousekeepingRule.Action: Codable {
    private enum CodingKeys: String, CodingKey {
        case moveTo, trash, addTag
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let path = try container.decodeIfPresent(String.self, forKey: .moveTo) {
            self = .moveTo(path)
        } else if let tag = try container.decodeIfPresent(String.self, forKey: .addTag) {
            self = .addTag(tag)
        } else if try container.decodeIfPresent(Bool.self, forKey: .trash) == true {
            self = .trash
        } else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                    debugDescription: "A rule needs moveTo, trash or addTag."))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .moveTo(let path): try container.encode(path, forKey: .moveTo)
        case .trash: try container.encode(true, forKey: .trash)
        case .addTag(let tag): try container.encode(tag, forKey: .addTag)
        }
    }
}
