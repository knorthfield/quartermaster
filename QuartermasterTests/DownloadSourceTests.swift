import Testing
@testable import Quartermaster

@Test func knownHostsHaveNames() {
    #expect(DownloadSource.name(for: ["https://mail-attachment.googleusercontent.com/attachment/u/0/", "https://mail.google.com/"]) == "Gmail")
    #expect(DownloadSource.name(for: ["https://objects.githubusercontent.com/x.zip", "https://github.com/a/b/releases"]) == "GitHub")
    #expect(DownloadSource.name(for: ["https://files.slack.com/files-pri/T0-F0/a.png"]) == "Slack")
}

@Test func otherFilesGetTheHostOfThePage() {
    #expect(DownloadSource.name(for: ["https://cdn.example.net/file.dmg", "https://www.example.com/download"]) == "example.com")
    #expect(DownloadSource.name(for: []) == nil)
    #expect(DownloadSource.name(for: ["not a url"]) == nil)
}

@Test func aNameThatLooksLikeAKnownHostIsNotThatSource() {
    #expect(DownloadSource.name(for: ["https://notgithub.com/a"]) == "notgithub.com")
}
