import Foundation

/// The site or app that a file was downloaded from, found from its where-from addresses.
enum DownloadSource {
    /// Names for well-known hosts. A host matches if it is equal to an entry or is a subdomain of it.
    static let known: [(name: String, hosts: [String])] = [
        ("Gmail", ["mail.google.com", "mail-attachment.googleusercontent.com"]),
        ("Google Drive", ["drive.google.com", "docs.google.com", "drive.usercontent.google.com"]),
        ("ChatGPT", ["chatgpt.com", "openai.com", "oaiusercontent.com"]),
        ("Claude", ["claude.ai"]),
        ("Canva", ["canva.com"]),
        ("X", ["x.com", "twitter.com", "twimg.com"]),
        ("Slack", ["slack.com", "slack-files.com"]),
        ("WhatsApp", ["whatsapp.com", "whatsapp.net"]),
        ("GitHub", ["github.com", "githubusercontent.com"]),
        ("Dropbox", ["dropbox.com", "dropboxusercontent.com"]),
        ("iCloud", ["icloud.com", "icloud-content.com"]),
        ("Figma", ["figma.com"]),
        ("Notion", ["notion.so"]),
        ("Outlook", ["outlook.live.com", "outlook.office.com"]),
    ]

    /// The name of a known source, or the host of the page. `nil` if the file was not downloaded.
    static func name(for whereFroms: [String]) -> String? {
        let hosts = whereFroms.compactMap { URL(string: $0)?.host()?.lowercased() }
        for host in hosts {
            if let match = known.first(where: { $0.hosts.contains { host == $0 || host.hasSuffix("." + $0) } }) {
                return match.name
            }
        }
        // The page address is last. It tells the user more than the address of a file server.
        guard let host = hosts.last else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    /// The number of files from each source, the source with the most files first.
    static func counts(in items: [FileItem]) -> [(name: String, count: Int)] {
        Dictionary(grouping: items.compactMap { name(for: $0.whereFroms) }, by: { $0 })
            .map { (name: $0.key, count: $0.value.count) }
            .sorted { ($1.count, $0.name) < ($0.count, $1.name) }
    }

    /// `true` if the file came from the source: a known name ("gmail") or a host ("example.com").
    static func isFrom(_ source: String, whereFroms: [String]) -> Bool {
        if name(for: whereFroms)?.caseInsensitiveCompare(source) == .orderedSame { return true }
        guard let wanted = hosts(named: source) else { return false }
        let hosts = whereFroms.compactMap { URL(string: $0)?.host()?.lowercased() }
        return hosts.contains { host in wanted.contains { host == $0 || host.hasSuffix("." + $0) } }
    }

    /// The hosts to search for a source name ("gmail") or a host ("example.com").
    static func hosts(named name: String) -> [String]? {
        if let match = known.first(where: { $0.name.lowercased() == name.lowercased() }) { return match.hosts }
        return name.contains(".") ? [name.lowercased()] : nil
    }
}
