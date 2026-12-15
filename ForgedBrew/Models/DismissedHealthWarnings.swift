import Foundation

// MARK: - Dismissed Homebrew Health warnings
//
// The brew-doctor warnings the user has looked at and accepted (say, headers
// from the official Node.js installer). Shared by Maintenance and the menu bar
// popover so dismissing in one place quiets both.
//
// Keyed by the warning's full text, not just its title: if the details change —
// another unbrewed file turns up — it's news again and comes back.
@MainActor
@Observable
final class DismissedHealthWarnings {
    static let shared = DismissedHealthWarnings()

    private static let defaultsKey = "forgedbrewDismissedHealthWarnings"
    private var fingerprints: Set<String>

    private init() {
        fingerprints = Set(UserDefaults.standard.stringArray(forKey: Self.defaultsKey) ?? [])
    }

    // The findings still worth showing / the ones the user has dismissed.
    func active(in report: BrewCLIService.DoctorReport) -> [BrewCLIService.DoctorFinding] {
        report.findings.filter { !isDismissed($0) }
    }
    func dismissed(in report: BrewCLIService.DoctorReport) -> [BrewCLIService.DoctorFinding] {
        report.findings.filter(isDismissed)
    }

    func dismiss(_ finding: BrewCLIService.DoctorFinding) {
        guard finding.isDismissible else { return }
        fingerprints.insert(finding.fingerprint)
        persist()
    }

    func restore(_ findings: [BrewCLIService.DoctorFinding]) {
        fingerprints.subtract(findings.map(\.fingerprint))
        persist()
    }

    private func isDismissed(_ finding: BrewCLIService.DoctorFinding) -> Bool {
        finding.isDismissible && fingerprints.contains(finding.fingerprint)
    }

    private func persist() {
        UserDefaults.standard.set(fingerprints.sorted(), forKey: Self.defaultsKey)
    }
}
