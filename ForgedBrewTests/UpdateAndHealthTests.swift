import Foundation
import Testing
@testable import ForgedBrew

struct NewUpdateDetectionTests {
    @Test func noBaselineMeansNothingIsNew() {
        #expect(BackgroundRefreshCoordinator.newUpdates(known: nil, current: ["cask:a"]).isEmpty)
    }

    @Test func swapWithUnchangedCountIsStillNew() {
        // One installed, another arrived: comparing counts used to miss this.
        #expect(BackgroundRefreshCoordinator.newUpdates(known: ["cask:a"], current: ["cask:b"]) == ["cask:b"])
    }

    @Test func fewerUpdatesIsNotNew() {
        #expect(BackgroundRefreshCoordinator.newUpdates(known: ["cask:a", "cask:b"], current: ["cask:a"]).isEmpty)
    }
}

struct DoctorFingerprintTests {
    private func finding(_ detail: String) -> BrewCLIService.DoctorFinding {
        .init(title: "Unbrewed header files were found in /usr/local/include.", detail: detail)
    }

    @Test func sameWarningMatchesAcrossRuns() {
        #expect(finding("/usr/local/include/node/a.h").fingerprint == finding("/usr/local/include/node/a.h").fingerprint)
    }

    @Test func aNewFileChangesTheFingerprint() {
        #expect(finding("node/a.h").fingerprint != finding("node/a.h\nnode/b.h").fingerprint)
    }

    @Test func supportTierFooterIsIgnored() {
        // brew prints this after the LAST warning, so it moves between findings.
        let footer = "\nThis is a Tier 2 configuration:\nhttps://docs.brew.sh/Support-Tiers#tier-2"
        #expect(finding("node/a.h").fingerprint == finding("node/a.h" + footer).fingerprint)
    }
}

@MainActor
struct DismissedHealthWarningsTests {
    @Test func dismissHidesAndRestoreShows() {
        let store = DismissedHealthWarnings.shared
        let known = BrewCLIService.DoctorFinding(title: "test-known", detail: "x")
        let other = BrewCLIService.DoctorFinding(title: "test-other", detail: "y")
        let report = BrewCLIService.DoctorReport(isClean: false, findings: [known, other])
        defer { store.restore([known]) }
        store.dismiss(known)
        #expect(store.active(in: report).map(\.title) == ["test-other"])
        #expect(store.dismissed(in: report).map(\.title) == ["test-known"])
        store.restore([known])
        #expect(store.active(in: report).count == 2)
    }

    @Test func doctorFailureCannotBeDismissed() {
        let store = DismissedHealthWarnings.shared
        let failure = BrewCLIService.DoctorFinding(title: "Could not run brew doctor", detail: "", isDismissible: false)
        store.dismiss(failure)
        #expect(store.active(in: .init(isClean: false, findings: [failure])).count == 1)
    }
}

struct DisabledCaskTests {
    private func cask(_ flags: String) throws -> CaskMetadata {
        try JSONDecoder().decode(CaskMetadata.self, from: Data(#"{"token":"t","name":["T"]\#(flags)}"#.utf8))
    }

    @Test func disabledCasksAreRetiredEvenWhenNotDeprecated() throws {
        #expect(try cask(#","deprecated":false,"disabled":true"#).deprecated)
        #expect(try cask(#","deprecated":true,"disabled":false"#).deprecated)
        #expect(try !cask(#","deprecated":false,"disabled":false"#).deprecated)
        #expect(try !cask("").deprecated)
    }
}
