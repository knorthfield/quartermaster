import Foundation
import Testing
@testable import Quartermaster

@Test(arguments: CleanUpRule.allCases)
func spotlightAcceptsThePredicate(of rule: CleanUpRule) {
    let query = NSMetadataQuery()
    query.predicate = rule.predicate()
    query.searchScopes = rule.scopes
    #expect(query.predicate != nil)
}

@Test func anInstallerIsOldAfterThirtyDays() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let predicate = CleanUpRule.oldInstallers.predicate(now: now)
    func installer(daysOld: Double) -> [String: Any] {
        ["kMDItemContentTypeTree": "public.disk-image", "kMDItemDateAdded": now.addingTimeInterval(-daysOld * 86_400)]
    }
    #expect(predicate.evaluate(with: installer(daysOld: 31)))
    #expect(!predicate.evaluate(with: installer(daysOld: 29)))
}
