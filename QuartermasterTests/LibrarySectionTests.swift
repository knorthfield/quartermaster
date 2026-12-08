import Foundation
import Testing
@testable import Quartermaster

/// `NSMetadataQuery` throws an Objective-C exception for a predicate that it cannot use.
@Test(arguments: LibrarySection.allCases)
func spotlightAcceptsThePredicate(of section: LibrarySection) {
    let query = NSMetadataQuery()
    query.predicate = section.predicate
    query.searchScopes = section.scopes
    #expect(query.predicate != nil)
}
