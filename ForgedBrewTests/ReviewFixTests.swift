import Foundation
import Testing
@testable import ForgedBrew

// Tests for the fixes that came out of the December 2026 code review. Each one
// pins a bug that shipped: the test fails on the old behaviour.

struct VulnerabilityScanVersionTests {
    @Test func installedVersionWinsOverLatest() {
        // An outdated package must be checked at the version on this Mac.
        #expect(BrewCLIService.versionToScan(installed: "1.40.0", latest: "1.51.0") == "1.40.0")
    }

    @Test func fallsBackToLatestWhenInstalledUnknown() {
        #expect(BrewCLIService.versionToScan(installed: nil, latest: "1.51.0") == "1.51.0")
        #expect(BrewCLIService.versionToScan(installed: "", latest: "1.51.0") == "1.51.0")
    }

    @Test func homebrewRebuildSuffixIsDropped() {
        #expect(BrewCLIService.versionToScan(installed: "3.4.1_2", latest: nil) == "3.4.1")
    }

    @Test func underscoresThatAreNotARebuildSuffixStay() {
        #expect(BrewCLIService.versionToScan(installed: "2026_a", latest: nil) == "2026_a")
        #expect(BrewCLIService.versionToScan(installed: "1.0_", latest: nil) == "1.0_")
    }

    @Test func caskInstalledVersionIsDecoded() throws {
        let json = #"{"token":"demo","version":"2.0,99","installed":"1.5,80"}"#
        let cask = try JSONDecoder().decode(BrewInfoCask.self, from: Data(json.utf8))
        #expect(cask.installedVersion == "1.5,80")
        #expect(cask.version == "2.0,99")
    }

    @Test func failedLookupsAreNotAnAllClear() {
        let failed = PackageVulnerabilityResult(
            kind: "formula", packageName: "curl", installedVersion: "8.0",
            repoURL: "https://github.com/curl/curl.git", vulns: [], scanError: "offline"
        )
        let report = VulnerabilityScanReport(results: [failed], scannedAt: Date())
        #expect(!report.isAllClear)
        #expect(!report.headline.lowercased().hasPrefix("no known vulnerabilities"))
    }
}

struct OutdatedMatchingTests {
    @Test func tappedFormulaMatchesItsShortName() throws {
        // `brew outdated` reports "user/tap/foo"; the installed list says "foo".
        let json = #"{"name":"hashicorp/tap/terraform","installed_versions":["1.0"],"current_version":"1.1","pinned":false}"#
        let info = try JSONDecoder().decode(OutdatedFormulaInfo.self, from: Data(json.utf8))
        #expect(info.shortName == "terraform")
    }

    @Test func coreFormulaNameIsUnchanged() throws {
        let json = #"{"name":"wget","installed_versions":["1.0"],"current_version":"1.1","pinned":false}"#
        let info = try JSONDecoder().decode(OutdatedFormulaInfo.self, from: Data(json.utf8))
        #expect(info.shortName == "wget")
    }
}

struct ExitStatusMarkerTests {
    @Test func markerIsRecognised() {
        #expect(BrewCLIService.isExitStatusMarker("\(BrewCLIService.exitStatusMarker) 1."))
        #expect(BrewCLIService.isExitStatusMarker("  \(BrewCLIService.exitStatusMarker) 15."))
    }

    @Test func brewsOwnErrorsAreNotTheMarker() {
        #expect(!BrewCLIService.isExitStatusMarker("Error: Cask 'foo' is unavailable"))
    }

    @Test func markerCountsAsAnErrorLine() {
        // Existing failure checks look for the "error:" prefix.
        #expect(BrewCLIService.exitStatusMarker.lowercased().hasPrefix("error:"))
    }
}

struct BrewfileTests {
    private func package(_ token: String, _ type: PackageType) -> InstalledPackage {
        InstalledPackage(token: token, type: type, installedVersion: "1", isOutdated: false, outdatedInfo: nil)
    }

    @Test func exportListsThirdPartyTapsAndSkipsBuiltIns() {
        let text = BrewfileService.generate(
            from: [package("terraform", .formula), package("rectangle", .cask)],
            taps: ["homebrew/core", "homebrew/cask", "hashicorp/tap"]
        )
        #expect(text.contains("tap \"hashicorp/tap\""))
        #expect(!text.contains("homebrew/cask"))
        #expect(!text.contains("homebrew/core"))
        #expect(text.contains("brew \"terraform\""))
        #expect(text.contains("cask \"rectangle\""))
    }

    @Test func exportRoundTripsThroughParse() {
        let text = BrewfileService.generate(
            from: [package("terraform", .formula), package("rectangle", .cask)],
            taps: ["hashicorp/tap"]
        )
        let entries = BrewfileService.parse(text)
        #expect(entries.contains(BrewfileEntry(kind: .tap, name: "hashicorp/tap")))
        #expect(entries.contains(BrewfileEntry(kind: .brew, name: "terraform")))
        #expect(entries.contains(BrewfileEntry(kind: .cask, name: "rectangle")))
    }

    @Test func tapNamesAreValidated() {
        #expect(BrewfileService.isValidTapName("hashicorp/tap"))
        #expect(BrewfileService.isValidTapName("user-1/homebrew-repo.x"))
        #expect(!BrewfileService.isValidTapName("--force"))
        #expect(!BrewfileService.isValidTapName("justonepart"))
        #expect(!BrewfileService.isValidTapName("a/b/c"))
        #expect(!BrewfileService.isValidTapName("https://example.com/repo"))
        #expect(!BrewfileService.isValidTapName("user/-flag"))
        #expect(!BrewfileService.isValidTapName("user/"))
    }
}

struct CaskTokenValidationTests {
    @Test func ordinaryTokensPass() {
        #expect(InstallCaskIntent.isValidCaskToken("rectangle"))
        #expect(InstallCaskIntent.isValidCaskToken("visual-studio-code"))
        #expect(InstallCaskIntent.isValidCaskToken("font-fira-code@beta"))
        #expect(InstallCaskIntent.isValidCaskToken("user/tap/thing"))
    }

    @Test func flagsPathsAndURLsAreRejected() {
        #expect(!InstallCaskIntent.isValidCaskToken("--force"))
        #expect(!InstallCaskIntent.isValidCaskToken("-v"))
        #expect(!InstallCaskIntent.isValidCaskToken("/tmp/evil.rb"))
        #expect(!InstallCaskIntent.isValidCaskToken("https://example.com/evil.rb"))
        #expect(!InstallCaskIntent.isValidCaskToken("two words"))
        #expect(!InstallCaskIntent.isValidCaskToken("user/tap"))
        #expect(!InstallCaskIntent.isValidCaskToken(""))
    }
}

struct CatalogDecodingTests {
    @Test func caskAutoUpdatesAndDependsOnDecode() throws {
        // With the snake_case key strategy these two always came back nil.
        let json = """
        [{"token":"demo","name":["Demo"],"auto_updates":true,
          "depends_on":{"macos":{">=":["14"]},"cask":["helper"]}}]
        """
        let casks = try JSONDecoder().decode([CaskMetadata].self, from: Data(json.utf8))
        #expect(casks.first?.autoUpdates == true)
        #expect(casks.first?.dependsOn?.cask == ["helper"])
        #expect(casks.first?.dependsOn?.macos?.greaterThanOrEqualTo == ["14"])
    }
}

struct AppcastParserTests {
    private func parse(_ items: String) -> [AppUpdateService.SparkleItem] {
        let xml = """
        <?xml version="1.0"?>
        <rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel>
        <title>Demo</title>
        \(items)
        </channel></rss>
        """
        return AppcastParser().parse(data: Data(xml.utf8))
    }

    @Test func betaChannelItemsAreSkipped() {
        let items = parse("""
        <item><title>2.0 beta</title><sparkle:channel>beta</sparkle:channel>
          <sparkle:shortVersionString>2.0</sparkle:shortVersionString>
          <enclosure url="https://example.com/beta.dmg" /></item>
        <item><title>1.5</title>
          <sparkle:shortVersionString>1.5</sparkle:shortVersionString>
          <enclosure url="https://example.com/stable.dmg" /></item>
        """)
        #expect(items.map(\.version) == ["1.5"])
    }

    @Test func deltaEnclosuresDoNotReplaceTheRealDownload() {
        let items = parse("""
        <item><title>1.5</title>
          <enclosure url="https://example.com/full.dmg" sparkle:shortVersionString="1.5" />
          <sparkle:deltas>
            <enclosure url="https://example.com/delta.patch" sparkle:shortVersionString="1.4" />
          </sparkle:deltas></item>
        """)
        #expect(items.count == 1)
        #expect(items.first?.version == "1.5")
        #expect(items.first?.downloadURL?.absoluteString == "https://example.com/full.dmg")
    }

    @Test func buildNumberIsNeverUsedAsTheVersion() {
        let items = parse("""
        <item><title>1.4.3</title>
          <enclosure url="https://example.com/a.dmg" sparkle:version="167" /></item>
        """)
        #expect(items.first?.version == "1.4.3")
    }
}

// Runs real `brew` commands, so it is opt-in:
//   TEST_RUNNER_FORGEDBREW_INTEGRATION=1 xcodebuild test ...
// Neither command changes anything: one names a formula that doesn't exist,
// the other asks to install a formula that is already installed.
struct BrewExitStatusIntegrationTests {
    static var enabled: Bool { ProcessInfo.processInfo.environment["FORGEDBREW_INTEGRATION"] == "1" }

    @Test(.enabled(if: BrewExitStatusIntegrationTests.enabled))
    func failingCommandEndsWithTheExitStatusLine() async {
        var lines: [String] = []
        for await line in await BrewCLIService.shared.installFormula(
            "forgedbrew-no-such-formula-xyz", sudoPassword: nil
        ) { lines.append(line) }
        #expect(lines.last.map(BrewCLIService.isExitStatusMarker) == true)
        #expect(lines.contains { !BrewCLIService.isExitStatusMarker($0) })
    }

    @Test(.enabled(if: BrewExitStatusIntegrationTests.enabled))
    func successfulCommandHasNoExitStatusLine() async throws {
        let installed = try await BrewCLIService.shared.listInstalled()
        let decoded = try JSONDecoder().decode(BrewInfoOutput.self, from: Data(installed.utf8))
        let name = try #require(decoded.formulae.first?.name)
        var lines: [String] = []
        for await line in await BrewCLIService.shared.installFormula(name, sudoPassword: nil) {
            lines.append(line)
        }
        #expect(!lines.contains(where: BrewCLIService.isExitStatusMarker))
    }
}

// 2.5.1 treated every Quit Apple event as the user asking to quit. Window
// utilities send one when the last window closes, which took the app out of
// the menu bar on every red-button click.
struct QuitEventTests {
    @Test func thirdPartyQuitIsNotExplicit() {
        let r = AppDelegate.classifyQuit(senderBundleID: "com.sindresorhus.Supercharge-setapp", reason: 0)
        #expect(!r.isQuit && !r.isSystemSessionEnd)
        let unknown = AppDelegate.classifyQuit(senderBundleID: nil, reason: 0)
        #expect(!unknown.isQuit && !unknown.isSystemSessionEnd)
    }

    @Test func dockQuitIsExplicit() {
        let r = AppDelegate.classifyQuit(senderBundleID: "com.apple.dock", reason: 0)
        #expect(r.isQuit && !r.isSystemSessionEnd)
    }

    @Test func logoutRestartAndShutdownAlwaysEndTheSession() {
        for reason: OSType in [0x6C6F_676F, 0x726C_676F, 0x7265_7374, 0x7368_7574] {
            #expect(AppDelegate.classifyQuit(senderBundleID: nil, reason: reason).isSystemSessionEnd)
        }
        #expect(AppDelegate.classifyQuit(senderBundleID: "com.apple.loginwindow", reason: 0).isSystemSessionEnd)
    }
}
