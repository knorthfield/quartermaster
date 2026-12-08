import Foundation
import Testing
@testable import Quartermaster

@Test func appModuleLoads() {
    #expect(Bundle.main.bundleIdentifier == "com.krisnorthfield.Quartermaster")
}
