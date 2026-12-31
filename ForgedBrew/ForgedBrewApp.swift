import SwiftUI
import AppKit
@preconcurrency import CoreSpotlight

/// Scene id for the app's MAIN window (the sidebar + detail split view).
///
/// The WindowGroup went without an id for a long time, which quietly made the
/// main window unrecoverable: a WindowGroup window is DESTROYED by
/// `performClose` (unlike the reusable `Window`/`Settings` scenes), and with no
/// id nothing could ask SwiftUI to build another one. "Open ForgedBrew" would
/// then find no main window, light the Dock, and show nothing. Giving the group
/// an id is what makes `openWindow(id: MainWindowID)` — and therefore recovery
/// — possible at all. See StartupSettings.openMainWindow.
let MainWindowID = "forgedbrew-main"

/// Identifies which sidebar row is selected. Drives the whole detail pane via
/// `DetailRouter`. Cask categories and the formulae taxonomy are deliberately
/// modeled as distinct cases (see notes inline) so the two package worlds never
/// share filter state.
enum SidebarItem: Hashable, Sendable {
    case home
    case trending
    case recentlyUpdated
    case topPastYear
    case browseAll
    case category(CaskCategory)
    case subcategory(CaskCategory, String)
    // Formulae (CLI packages) live under a single top-level "Formulae" sidebar
    // category. formulaeRoot selects all formulae; formulaSubcategory scopes to
    // one CLI-tool group (e.g. "Databases"). Kept separate from the cask
    // category cases so the two taxonomies never bleed into each other.
    case formulaeRoot
    case formulaSubcategory(String)
    case installed
    case maintenance
    // "Updates" lives as a child row under Maintenance in the sidebar. It opens
    // the split Updates screen (Updates Available on top, Up to Date below).
    case updates
    // "App Updates" lists non-Homebrew apps (App Store, Sparkle, GitHub) that
    // have a newer version available, so the user can Update or Park them
    // without adopting them into Homebrew. Lives under Library in the sidebar.
    case appUpdates
    // Mac Store/Other Apps Updates: same screen as appUpdates, but its own
    // sidebar row so the updates-only entry highlights independently from the
    // total-count row above it (mirrors Installed Homebrew / Homebrew Updates).
    case appUpdatesOnly
    // "Taps" lists the Homebrew source repositories the user has added (extra
    // catalogs beyond core/cask). Sits at the bottom of the Installed and
    // Updates section, under Mac Store/Other Apps Updates. Opens TapsView.
    case taps
    case favorites
    case brewfile
    case notes
    // "Parked" holds packages out of the Updates list / Update All (ForgedBrew's
    // Park feature). Lives under Library in the sidebar.
    case parked
    case settings
}

// NOTE: The real SidebarView now lives in Views/SidebarView.swift (Prompt 11).
// The placeholder that used to be here has been removed to avoid a redeclaration.

// MARK: - Detail Router
// Switches the detail pane on the selected SidebarItem. Built views (Home,
// Browse, Installed, Maintenance) route to their real screens; the discover
// and category items reuse BrowseView (the catalog), and the Phase 3 items
// (Favorites, Brewfile, Notes) show a "coming soon" placeholder for now.
struct DetailRouter: View {
    @Binding var selection: SidebarItem?
    // The sidebar item we last ran applySidebarFilter() for. Used to tell a
    // genuine selection change (real sidebar click) apart from a no-op
    // re-appear (e.g. Back from a detail page, which re-fires the onChange
    // with the SAME value). On a genuine change we force the browse list to
    // refresh even if the change-guarded setters all no-op, which fixes the
    // stale/partial Trending list bug without disturbing scroll restoration.
    @State private var lastAppliedSidebarItem: SidebarItem? = nil
    // A single BrowseViewModel is shared across all catalog-style destinations
    // so scroll position and loaded results persist as the user navigates.
    @Bindable var browseViewModel: BrowseViewModel
    // Bound to the toolbar search field. When non-empty (>= 2 chars) the
    // search results overlay the current section, mirroring the App Store.
    @Binding var searchText: String
    @Environment(AppDataService.self) private var appData

    // When non-nil, the detail page for this cask overlays the current section.
    // Tapping a card sets it; the detail page's Back button clears it.
    @State private var selectedCask: CaskMetadata? = nil

    // Same idea for formulae: tapping a formula card opens its detail page,
    // overlaying the current section; the detail page's Back button clears it.
    @State private var selectedFormula: FormulaMetadata? = nil

    // Persisted scroll anchor for HomeView. HomeView is rebuilt whenever we
    // swap to/from the detail page (the Group below), so its own @State can't
    // survive the round-trip. Holding the anchor here (DetailRouter persists
    // across that swap) lets Home restore its scroll position on Back.
    @State private var homeScrollAnchor: CaskMetadata.ID? = nil

    // Dedicated view model for search so live queries never clobber the
    // browse catalog's loaded/filtered state.
    @State private var searchViewModel = BrowseViewModel()

    // True when the user has typed enough to run a catalog search.
    private var isSearching: Bool {
        searchText.trimmingCharacters(in: .whitespaces).count >= 2
    }

    // The inventory sections (Installed, Homebrew Updates, Mac App Store & other
    // apps) own real lists of what is on THIS Mac, so their toolbar search must
    // filter that list in place rather than swapping in the global catalog
    // search overlay. For these sections the search text is handed down to the
    // section view as a page-local filter binding instead.
    private var isLocalSearchSection: Bool {
        switch selection {
        case .installed, .updates, .appUpdates, .appUpdatesOnly, .taps: return true
        default: return false
        }
    }

    // The category/subcategory the current sidebar selection represents, if any.
    // Used to scope search: searching while inside a category constrains results
    // to that category (with a one-tap "Search all" escape in the results view).
    private var scopeCategory: CaskCategory? {
        switch selection {
        case .category(let cat): return cat
        case .subcategory(let cat, _): return cat
        default: return nil
        }
    }
    private var scopeSubcategory: String? {
        if case .subcategory(_, let sub) = selection { return sub }
        return nil
    }

    var body: some View {
        Group {
            if let formula = selectedFormula {
                FormulaDetailView(formula: formula, onBack: { selectedFormula = nil })
            } else if let cask = selectedCask {
                DetailView(cask: cask, onBack: { selectedCask = nil })
            } else if isSearching && !isLocalSearchSection {
                // Catalog-style sections (Home, categories, Browse, formulae)
                // overlay the global search results. Inventory sections fall
                // through to sectionView, which filters its own list locally.
                SearchResultsView(query: $searchText,
                                  viewModel: searchViewModel,
                                  scopeCategory: scopeCategory,
                                  scopeSubcategory: scopeSubcategory,
                                  onCaskTapped: { selectedCask = $0 },
                                  onFormulaTapped: { selectedFormula = $0 },
                                  onBack: { searchText = "" })
            } else {
                sectionView
            }
        }
        // Switching sidebar sections always dismisses an open detail page
        // and clears any in-progress search.
        .onChange(of: selection) { _, _ in
            selectedCask = nil
            selectedFormula = nil
            searchText = ""
        }
        // Deep-link entry points (Spotlight result tap, OpenCaskIntent) publish a
        // request on the shared service; resolve it to an in-app detail page here.
        .onChange(of: appData.pendingDeepLink) { _, _ in
            resolveDeepLink()
        }
        // A Mac App / Other Apps row asked to adopt via the Maintenance flow
        // (rather than inline). Switch the sidebar to Maintenance; MaintenanceView
        // observes the same request and opens the Adopt sheet targeted at the app.
        .onChange(of: appData.adoptNavigationRequest) { _, request in
            if request != nil { selection = .maintenance }
        }
        // Cold launch: a deep-link can arrive before the catalogs finish loading,
        // so re-attempt resolution once casks or formulae become available.
        .onChange(of: appData.casks.count) { _, _ in
            resolveDeepLink()
        }
        .onChange(of: appData.formulae.count) { _, _ in
            resolveDeepLink()
        }
        .onAppear { resolveDeepLink() }
        // CRITICAL: pin the detail column to always fill the available space.
        // The body is a Group, which has no layout of its own and adopts the
        // size of whichever child it shows. When a child changes its ideal
        // height — e.g. the Installed view switching origin-filter segments,
        // which adds/removes rows and an explainer line — the Group reports a
        // new ideal size that bubbles up to the WindowGroup. With
        // windowResizability(.contentMinSize) the window then grows to fit and
        // runs off the bottom of the screen. Forcing maxWidth/maxHeight to
        // infinity makes the detail size stable (always fill), so content
        // changes can never resize the window again.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // Resolves a pending deep-link request to a cask or formula detail page
    // (overlaying the current section; Back returns to it). Clears any active
    // search first so the detail page isn't hidden behind search results.
    //
    // Routing by kind:
    //  • .cask    → look up appData.casks; open the cask detail page.
    //  • .formula → look up appData.formulae; if missing from the browsable
    //               catalog (an installed deprecated/disabled formula), lazy-fetch
    //               it from the API so the detail page still opens.
    //  • .unknown → try casks first, then formulae (bare OpenCaskIntent token).
    //
    // The request is consumed (set to nil) once resolved against a loaded catalog
    // so the .onChange handlers don't loop. If the relevant catalog hasn't loaded
    // yet, the request is LEFT in place and the count .onChange handlers retry.
    private func resolveDeepLink() {
        guard let request = appData.pendingDeepLink else { return }
        let token = request.token

        switch request.kind {
        case .cask:
            guard !appData.casks.isEmpty else { return }   // catalog not ready; retry later
            if let match = appData.casks.first(where: { $0.token == token }) {
                searchText = ""
                selectedCask = match
            }
            appData.pendingDeepLink = nil

        case .formula:
            // If the catalog formula list is loaded, try it first.
            if let match = appData.formulae.first(where: { $0.name == token }) {
                searchText = ""
                selectedFormula = match
                appData.pendingDeepLink = nil
                return
            }
            // Not in the browsable catalog (or catalog not loaded yet). Lazy-fetch
            // from the API so installed deprecated/disabled formulae still open.
            // Consume the request now so the count .onChange handlers don't also
            // fire a duplicate fetch.
            appData.pendingDeepLink = nil
            Task {
                if let fetched = try? await appData.api.fetchFormula(name: token) {
                    searchText = ""
                    selectedFormula = fetched
                }
            }

        case .unknown:
            guard !appData.casks.isEmpty else { return }   // catalog not ready; retry later
            if let cask = appData.casks.first(where: { $0.token == token }) {
                searchText = ""
                selectedCask = cask
                appData.pendingDeepLink = nil
                return
            }
            if let formula = appData.formulae.first(where: { $0.name == token }) {
                searchText = ""
                selectedFormula = formula
            }
            // Consume even if unresolved against the loaded cask catalog so we
            // don't loop. (Unknown is the cask-only intent path; a missing token
            // means no such cask.)
            appData.pendingDeepLink = nil
        }
    }

    @ViewBuilder
    private var sectionView: some View {
        switch selection {
        case .home:
            HomeView(scrollAnchor: $homeScrollAnchor,
                     onCaskTapped: { selectedCask = $0 },
                     onFormulaTapped: { selectedFormula = $0 },
                     onShowSort: { selection = $0 })
        case .installed:
            InstalledView(onPackageTapped: { pkg in
                openDetail(for: pkg)
            }, searchText: $searchText)
        case .maintenance:
            MaintenanceView()
        case .updates:
            UpdatesView(onPackageTapped: { pkg in
                openDetail(for: pkg)
            }, searchText: $searchText)
        case .appUpdates:
            AppUpdatesView(searchText: $searchText)
        case .appUpdatesOnly:
            AppUpdatesView(searchText: $searchText, updatesOnly: true)
        case .taps:
            TapsView(searchText: $searchText)
        case .trending, .recentlyUpdated, .topPastYear, .browseAll, .category, .subcategory:
            BrowseView(viewModel: browseViewModel, onCaskTapped: { selectedCask = $0 })
                .onChange(of: selection, initial: true) { _, newValue in
                    applySidebarFilter(newValue)
                }
        case .formulaeRoot:
            FormulaBrowseView(subcategory: nil, onFormulaTapped: { selectedFormula = $0 })
        case .formulaSubcategory(let sub):
            FormulaBrowseView(subcategory: sub, onFormulaTapped: { selectedFormula = $0 })
        case .favorites:
            FavoritesView(onCaskTapped: { selectedCask = $0 })
        case .notes:
            NotesView(onPackageTapped: { token, type in
                openDetail(token: token, type: type)
            })
        case .parked:
            ParkedView()
        case .brewfile:
            BrewfileView()
        case .settings:
            // In-app Settings (sidebar): "Save and Exit" returns to Home rather
            // than closing the whole app window.
            SettingsView(onDone: { selection = .home })
        case .none:
            ComingSoonView(title: "Select a section")
        }
    }

    // Opens the detail page for a tapped installed package, routing by its type.
    //  • cask    → resolve the token against the cask catalog → cask detail page.
    //  • formula → resolve the name against the formula catalog; if absent (an
    //               installed deprecated/disabled formula not in the browsable
    //               list), lazy-fetch from the API so the page still opens.
    // Falls back to a no-op only if the cask catalog has no match.
    // Opens a detail page for a (token, type) pair. Used by the Tags pane in
    // Notes & Tags, where a tapped package is identified by token + type.
    private func openDetail(token: String, type: PackageType) {
        switch type {
        case .cask:
            if let match = appData.casks.first(where: { $0.token == token }) {
                selectedFormula = nil
                selectedCask = match
            }
        case .formula:
            if let match = appData.formulae.first(where: { $0.name == token }) {
                selectedCask = nil
                selectedFormula = match
            } else {
                Task {
                    if let fetched = try? await appData.api.fetchFormula(name: token) {
                        selectedCask = nil
                        selectedFormula = fetched
                    }
                }
            }
        }
    }

    private func openDetail(for pkg: InstalledPackage) {
        switch pkg.type {
        case .cask:
            if let match = appData.casks.first(where: { $0.token == pkg.token }) {
                selectedFormula = nil
                selectedCask = match
            }
        case .formula:
            if let match = appData.formulae.first(where: { $0.name == pkg.token }) {
                selectedCask = nil
                selectedFormula = match
            } else {
                let name = pkg.token
                Task {
                    if let fetched = try? await appData.api.fetchFormula(name: name) {
                        selectedCask = nil
                        selectedFormula = fetched
                    }
                }
            }
        }
    }

    // Maps a catalog-style sidebar item to the BrowseViewModel's filters so the
    // shared BrowseView reflects whatever the user picked in the sidebar.
    //
    // IMPORTANT: every assignment goes through the `set...` helpers below, which
    // only write when the value actually CHANGES. This modifier is attached with
    // `.onChange(of: selection, initial: true)`, so it re-fires every time the
    // BrowseView re-appears — including when the user taps Back from a detail
    // page (the detail/section Group rebuilds the BrowseView). The view model's
    // filter `didSet`s reset pagination (flatDisplayLimit) AND wipe the saved
    // `scrollAnchorID`; firing them on an unchanged value on every Back was
    // collapsing the list to page 1 and destroying the anchor, so scroll
    // restoration always snapped to the top. Skipping no-op writes preserves
    // both, which is what makes Back restore the prior scroll position.
    private func applySidebarFilter(_ item: SidebarItem?) {
        // Did the user genuinely move to a different sidebar item, or is this a
        // no-op re-appear (Back from detail) with the same selection?
        let isGenuineChange = (item != lastAppliedSidebarItem)
        lastAppliedSidebarItem = item
        switch item {
        case .trending:
            setCategory(nil); setFOSS(false); setCommercial(false); setSort(.trending)
        case .recentlyUpdated:
            // "3-Month Trend" reuses the existing .recentlyUpdated sidebar tag
            // (kept to avoid touching the SidebarItem identity); it now drives the
            // 90-day install sort instead of the old tapGitHead "newest" order.
            setCategory(nil); setFOSS(false); setCommercial(false); setSort(.allTimePopular)
        case .topPastYear:
            // "Top Past Year" drives the 365-day install sort — the longest
            // popularity window Homebrew analytics expose.
            setCategory(nil); setFOSS(false); setCommercial(false); setSort(.topPastYear)
        case .browseAll:
            // The full A–Z catalog. Force alphabetical so it reads as a complete
            // index rather than inheriting a trending sort from a prior selection.
            setCategory(nil); setFOSS(false); setCommercial(false); setSort(.alphabetical)
        case .category(let cat):
            // Categories sort by trending (30-day installs) so the most popular
            // app in the category surfaces first — best for discovery.
            setFOSS(false); setCommercial(false); setSubcategory(nil); setSort(.trending); setCategory(cat)
        case .subcategory(let cat, let sub):
            setFOSS(false); setCommercial(false); setSort(.trending)
            // Set the subcategory first so the category's didSet doesn't reset it.
            setSubcategory(sub); setCategory(cat)
        default:
            break
        }

        // Safety net for the browse grid. The change-guarded setters above skip
        // re-running applyFilters() when nothing changed value — which is what
        // preserves scroll position on Back. But that same skip can leave the
        // Trending/3-Month/Past-Year list stale or partial if applyFilters()
        // last ran against an incomplete catalog (a load() race at launch).
        // So: on a GENUINE selection change into a browse view, OR whenever the
        // displayed list is empty while the catalog is actually populated,
        // force a fresh in-memory filter/sort and reset pagination. This is
        // pure array work (no DB/network) and only runs on a real transition,
        // never on a Back re-appear with an unchanged selection.
        switch item {
        case .trending, .recentlyUpdated, .topPastYear, .browseAll, .category, .subcategory:
            let listEmptyButCatalogLoaded =
                browseViewModel.filteredCasks.isEmpty && !browseViewModel.casks.isEmpty
            if isGenuineChange || listEmptyButCatalogLoaded {
                browseViewModel.refreshDisplayedList()
            }
        default:
            break
        }
    }

    // Change-guarded setters: assign only when the new value differs, so the view
    // model's filter `didSet`s (which reset pagination + clear scrollAnchorID)
    // don't fire on a no-op re-application when the BrowseView re-appears.
    private func setCategory(_ value: CaskCategory?) {
        if browseViewModel.selectedCategory != value { browseViewModel.selectedCategory = value }
    }
    private func setSubcategory(_ value: String?) {
        if browseViewModel.selectedSubcategory != value { browseViewModel.selectedSubcategory = value }
    }
    private func setFOSS(_ value: Bool) {
        if browseViewModel.showFOSSOnly != value { browseViewModel.showFOSSOnly = value }
    }
    private func setCommercial(_ value: Bool) {
        if browseViewModel.showCommercialOnly != value { browseViewModel.showCommercialOnly = value }
    }
    private func setSort(_ value: SortOrder) {
        if browseViewModel.sortOrder != value { browseViewModel.sortOrder = value }
    }
}

/// Placeholder shown when a section has no real screen yet (or when nothing is
/// selected). A hammer glyph plus a "Coming soon" caption.
struct ComingSoonView: View {
    let title: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "hammer")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title2)
                .fontWeight(.semibold)
            Text("Coming soon")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }
}

// MARK: - Window size guard
//
// AppKit-level safety net that makes the main window physically incapable of
// growing past the screen. SwiftUI's .windowResizability(.contentMinSize)
// lets the detail content drive the window size; a tall List ideal height was
// pushing the window to ~2200pt, running it off the bottom of a 1080p screen.
//
// windowWillResize(_:to:) is called by AppKit BEFORE any resize is applied -
// content-driven OR user drag - and we return a clamped size. Because we
// return a value (rather than calling setFrame during layout) this never
// re-enters the layout/constraint cycle, so it cannot crash the way the old
// didResize+setFrame observers did.
//
// SwiftUI installs its own window delegate, so we wrap it: keep a reference to
// the original delegate and forward every unrecognized selector to it, so all
// of SwiftUI's normal window behavior is preserved.
// Persists the main window's frame under a STABLE UserDefaults key, independent
// of SwiftUI's WindowGroup autosave key (which embeds the full view-type
// signature and is re-minted on every view-tree/content change, orphaning the
// saved size so the window reverts to .defaultSize on each launch). We save on
// resize/move and restore on first show, so the window reopens exactly where and
// how the user left it.
enum WindowFramePersistence {
    static let key = "ForgedBrewMainWindowFrame"
    static let sidebarKey = "ForgedBrewSidebarWidth"

    // While we are programmatically restoring the saved frame/sidebar at launch,
    // the resulting setFrame / divider moves fire windowDidResize. Without this
    // guard those echo-resizes (and SwiftUI's own content-driven resize that
    // lands a tick later) would SAVE the default size back over the user's
    // value. We only re-arm saving once the launch restore has fully settled.
    @MainActor static var isRestoring = false

    @MainActor static func save(_ window: NSWindow) {
        guard !isRestoring else { return }
        // Ignore zero/again-degenerate frames AppKit can momentarily report.
        guard window.frame.width > 1, window.frame.height > 1 else { return }
        // Never persist a frame smaller than the window's own minimum content
        // size: the main window is clamped to contentMinSize and can't legitimately
        // be that small, so such a value can only be a transient/degenerate frame
        // (or a non-main window that slipped through) and would restore as a tiny
        // window. Defense in depth alongside excluding Sparkle/auxiliary windows
        // from this delegate.
        let minContent = window.contentMinSize
        if minContent.width > 1, minContent.height > 1 {
            let minFrame = window.frameRect(forContentRect: NSRect(origin: .zero, size: minContent)).size
            guard window.frame.width >= minFrame.width - 1,
                  window.frame.height >= minFrame.height - 1 else { return }
        }
        UserDefaults.standard.set(NSStringFromRect(window.frame), forKey: key)
        saveSidebarWidth(window)
    }

    // `screenVisibleFrame` lets the caller PIN the target screen for the whole
    // enforcement run (see enforceRestore); when nil we resolve the window's
    // current screen. Pinning matters on multi-display setups where the window's
    // screen can flip mid-setFrame and make restore()/fit() cap to different
    // screens, jittering the window.
    static func restore(_ window: NSWindow, screenVisibleFrame: NSRect? = nil) {
        guard let saved = UserDefaults.standard.string(forKey: key) else { return }
        var rect = NSRectFromString(saved)
        guard rect.width > 1, rect.height > 1 else { return }
        // Floor the restored size to the window's minimum content size (converted
        // to a full frame rect, incl. the title bar). A too-small saved frame —
        // e.g. one accidentally captured from a transient Sparkle window by an
        // older build — must never shrink the main window below what its content
        // needs. This self-heals an already-corrupted saved frame on next launch,
        // so the user doesn't have to drag the window back to size.
        let minContent = window.contentMinSize
        if minContent.width > 1, minContent.height > 1 {
            let minFrame = window.frameRect(forContentRect: NSRect(origin: .zero, size: minContent)).size
            rect.size.width = max(rect.size.width, minFrame.width)
            rect.size.height = max(rect.size.height, minFrame.height)
        }
        // Then clamp the floored size DOWN to the usable screen, using the SAME cap
        // as fitWindowOnScreen()/WindowSizeGuard.cap(). On a short screen the
        // contentMinSize floor above can exceed what the screen allows; without
        // this clamp restore() (flooring up) and the enforce-timer's fit() pass
        // (capping down) would disagree and visibly jitter the window for the whole
        // ~3s enforcement window. Reconciling them here makes a single pass stable.
        if let visible = screenVisibleFrame ?? (window.screen ?? NSScreen.main)?.visibleFrame {
            rect.size.width = min(rect.size.width, visible.width)
            rect.size.height = min(rect.size.height, max(480, visible.height - 12))
        }
        window.setFrame(rect, display: true)
    }

    // Find the sidebar split view AppKit creates for NavigationSplitView. It is
    // the first NSSplitView in the window's content view hierarchy.
    static func findSplitView(_ window: NSWindow) -> NSSplitView? {
        guard let content = window.contentView else { return nil }
        var stack: [NSView] = [content]
        while let v = stack.popLast() {
            if let split = v as? NSSplitView { return split }
            stack.append(contentsOf: v.subviews)
        }
        return nil
    }

    static func saveSidebarWidth(_ window: NSWindow) {
        guard let split = findSplitView(window),
              split.isVertical,
              split.arrangedSubviews.count >= 2 else { return }
        let w = split.arrangedSubviews[0].frame.width
        guard w > 1 else { return }
        UserDefaults.standard.set(Double(w), forKey: sidebarKey)
    }

    static func restoreSidebarWidth(_ window: NSWindow) {
        guard let split = findSplitView(window),
              split.isVertical,
              split.arrangedSubviews.count >= 2 else { return }
        let saved = UserDefaults.standard.double(forKey: sidebarKey)
        // If the user never adjusted it, default to a width that shows the full
        // sidebar labels (matches navigationSplitViewColumnWidth ideal/upper).
        let target: CGFloat = saved > 1 ? CGFloat(saved) : 360
        split.setPosition(target, ofDividerAt: 0)
    }

    // Enforce the saved frame + sidebar by re-applying them on a short repeating
    // timer, regardless of when SwiftUI's late content-driven resize fires.
    // Saving stays suppressed the whole time so none of these echoes overwrite
    // the user's saved value; we re-arm at the end.
    //
    // We stop EARLY once the frame has stopped moving for a short run (SwiftUI's
    // late resize has settled and our re-apply is a no-op) — but never before a
    // ~0.5s floor, so we still beat SwiftUI's initial layout pass. The 3s deadline
    // is a hard backstop. Early-exit matters because `restoreSidebarWidth` sets
    // the divider every tick: enforcing for the full 3s would stomp a user trying
    // to drag the sidebar right after launch. The target screen is PINNED once for
    // the whole run so restore()/fit() can't cap to different displays mid-run.
    @MainActor static func enforceRestore(on window: NSWindow, fit: @escaping (NSWindow, NSRect?) -> Void) {
        isRestoring = true
        let deadline = Date().addingTimeInterval(3.0)
        let minEnforce = Date().addingTimeInterval(0.5)
        let pinnedVisible = (window.screen ?? NSScreen.main)?.visibleFrame
        // Apply once immediately so the very first paint is already correct.
        restore(window, screenVisibleFrame: pinnedVisible)
        restoreSidebarWidth(window)
        fit(window, pinnedVisible)
        var lastFrame = window.frame
        var stableTicks = 0
        let requiredStableTicks = 10        // ~250ms of no movement = settled
        let timer = Timer(timeInterval: 0.025, repeats: true) { t in
            MainActor.assumeIsolated {
                restore(window, screenVisibleFrame: pinnedVisible)
                restoreSidebarWidth(window)
                fit(window, pinnedVisible)
                let now = window.frame
                let settled = abs(now.origin.x - lastFrame.origin.x) < 1
                    && abs(now.origin.y - lastFrame.origin.y) < 1
                    && abs(now.size.width - lastFrame.size.width) < 1
                    && abs(now.size.height - lastFrame.size.height) < 1
                stableTicks = settled ? stableTicks + 1 : 0
                lastFrame = now
                if (stableTicks >= requiredStableTicks && Date() >= minEnforce)
                    || Date() >= deadline {
                    t.invalidate()
                    // Re-arm saving a tick after enforcement ends so the final
                    // settle is not itself saved as churn.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        isRestoring = false
                    }
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }
}

/// Window delegate that hard-caps the main window to the usable screen and keeps
/// every edge on-screen, wrapping (and forwarding to) SwiftUI's own delegate.
/// See the "Window size guard" block above for the full rationale.
final class WindowSizeGuard: NSObject, NSWindowDelegate {
    // SwiftUI's original window delegate. Weak because the window owns it; we
    // forward all unhandled behavior here so standard window handling is intact.
    weak var forward: NSWindowDelegate?

    init(forwarding original: NSWindowDelegate?) {
        self.forward = original
    }

    // The maximum allowed window size for `window`: the screen's visible width,
    // and its visible height minus a clearance so the title bar never jams under
    // the menu bar. Floored at 480pt tall so a tiny screen can't degenerate it.
    private func cap(for window: NSWindow) -> NSSize {
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame.size
            ?? NSSize(width: 1920, height: 1049)
        // Leave a small clearance below the menu bar so the title bar and the
        // first content row are never flush against (or clipped by) the menu
        // bar. Capping to the exact visibleFrame height let the window grow
        // edge-to-edge tall, which jammed the top chrome into the menu bar.
        let clearance: CGFloat = 12
        return NSSize(width: visible.width,
                      height: max(480, visible.height - clearance))
    }

    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        let maxSize = cap(for: sender)
        var size = frameSize
        size.width = min(size.width, maxSize.width)
        size.height = min(size.height, maxSize.height)
        // If SwiftUI also wants a say, let it clamp further (never larger).
        if let forwarded = forward?.windowWillResize?(sender, to: size) {
            size.width = min(size.width, forwarded.width)
            size.height = min(size.height, forwarded.height)
        }
        return size
    }

    // After any resize completes, nudge the origin so every edge stays on the
    // usable screen. windowWillResize only caps the SIZE; if the window was
    // anchored near the top, capping the height can leave the title bar above
    // the menu bar (off the top) or the bottom below the Dock. AppKit uses a
    // bottom-left origin: clamp x into [minX, maxX - width] and y into
    // [minY, maxY - height]. setFrameOrigin is origin-only and does NOT re-enter
    // the constraint/layout cycle, so this is recursion-safe.
    func windowDidResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        guard let visible = (window.screen ?? NSScreen.main)?.visibleFrame else { return }
        let frame = window.frame
        var origin = frame.origin
        origin.x = min(max(origin.x, visible.minX), visible.maxX - frame.width)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - frame.height)
        if origin != frame.origin {
            window.setFrameOrigin(origin)
        }
        WindowFramePersistence.save(window)
        forward?.windowDidResize?(notification)
    }

    // Persist the window frame on MOVE too, so dragging the window (not just
    // resizing it) is remembered across launches.
    func windowDidMove(_ notification: Notification) {
        if let window = notification.object as? NSWindow {
            WindowFramePersistence.save(window)
        }
        forward?.windowDidMove?(notification)
    }

    // Forward everything else to SwiftUI's original delegate so standard
    // window behavior (close, miniaturize, key/main handling, etc.) is intact.
    override func responds(to aSelector: Selector!) -> Bool {
        if super.responds(to: aSelector) { return true }
        return forward?.responds(to: aSelector) ?? false
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let f = forward, f.responds(to: aSelector) { return f }
        return super.forwardingTarget(for: aSelector)
    }
}

/// App lifecycle owner. Handles first-run appearance defaults, headless/menu-bar
/// launch, the red-X "hide vs. quit" retargeting, window-size/position guarding,
/// the keep-alive termination rules, and session-secret cleanup on quit.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Remove password helper files a crash or force-quit left behind.
        BrewCLIService.sweepAskpassLeftovers()

        // If the database was damaged and had to be rebuilt, say so once: the
        // user's favorites, notes and tags will look like they vanished.
        _ = DatabaseManager.shared
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard let backupPath = DatabaseManager.damagedDatabaseBackupPath else { return }
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "ForgedBrew's database was damaged and has been rebuilt"
            alert.informativeText = "The app catalog will download again. Favorites, notes and tags saved before now are not in the new database. The damaged file was kept at:\n\(backupPath)"
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
        // Default a GENUINE first install to dark mode — but only that.
        // A fresh install has never shown the Welcome window, so
        // "forgedbrewLastWelcomeVersion" is still empty here (this runs before
        // showWelcomeIfNeeded() stamps it). We also require that no appearance
        // value has ever been written, so an explicit Light/Dark choice always
        // wins. Existing users (who already have a stamped welcome version) are
        // left untouched: with no saved appearance value they keep following
        // their prior Light/system look rather than being flipped to dark.
        let defaults = UserDefaults.standard
        let hasShownWelcomeBefore = !(defaults.string(forKey: "forgedbrewLastWelcomeVersion") ?? "").isEmpty
        let hasAppearancePreference = defaults.object(forKey: "forgedbrewPrefersDarkMode") != nil
        if !hasShownWelcomeBefore && !hasAppearancePreference {
            defaults.set(true, forKey: "forgedbrewPrefersDarkMode")
        }
        NSWindow.allowsAutomaticWindowTabbing = false
        // Was this a login-item launch (vs. the user opening the app)? Decides
        // whether to start headless in the menu bar.
        //
        // This used to read NSApplicationLaunchIsDefaultLaunchKey == false, which
        // was the wrong signal: macOS reports false there for ANY non-default
        // launch, and that explicitly includes "the app has saved window state
        // to restore" — i.e. every ordinary Dock/Finder launch that follows a
        // normal quit with a window open. Those launches were misread as login
        // launches and went headless: the window was created and hidden on the
        // spot, and the user saw the app "not open" (reported 2026-09-11, on a
        // Mac where ForgedBrew is not even a login item). Quitting the headless
        // app and relaunching "fixed" it only because a quit with no windows
        // leaves nothing to restore, so the NEXT launch counted as default.
        //
        // The launch Apple event carries the definitive answer: a login-item
        // launch (SMAppService included) tags its kAEOpenApplication event with
        // keyAELaunchedAsLogInItem. Nothing else sets that.
        let launchEvent = NSAppleEventManager.shared().currentAppleEvent
        let isAutomaticLaunch =
            launchEvent?.eventClass == AEEventClass(kCoreEventClass)
            && launchEvent?.eventID == AEEventID(kAEOpenApplication)
            && launchEvent?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
                == OSType(keyAELaunchedAsLogInItem)

        MainActor.assumeIsolated {
            // Re-apply the user's saved "Keep in Dock" preference on every launch
            // so the Dock-visibility choice persists across restarts/installs.
            StartupSettings.applySavedDockVisibilityAtLaunch()
            // Re-create the menu bar extra if the user had it enabled.
            StartupSettings.shared.applySavedMenuBarVisibilityAtLaunch()

            // "Show in menu bar" implies start-hidden: on an automatic (login)
            // launch, slip straight into menu-bar-only mode — no window, no Dock
            // bounce, no focus steal. The menu bar icon is the way back in.
            if isAutomaticLaunch && StartupSettings.shared.shouldStartHeadless {
                StartupSettings.shared.enterHeadlessMode()
            }

            // Start the launch refresh here rather than from the main window: a
            // headless login launch has no window, and the menu bar count still
            // has to fill in.
            Task { await BackgroundRefreshCoordinator.shared.launchRefresh(appData: AppDataService.shared) }
        }

        // Track window visibility so the temporary Dock icon (when Keep in Dock
        // is off) appears while a window is open and drops when it closes.
        NotificationCenter.default.addObserver(
            self, selector: #selector(windowBecameVisible(_:)),
            name: NSWindow.didBecomeMainNotification, object: nil)
        // Note: window close is handled by handleCloseButton(_:), which we
        // retarget the red X onto (see below) — SwiftUI owns the WindowGroup's
        // delegate, so a windowShouldClose(_:) delegate hook never fires.
    }

    // True for the app's auxiliary child windows (the ⌘, Settings window, the
    // User Manual window, the Welcome window). Their red X must close ONLY that
    // child window — it must never be retargeted to the menu-bar hide/terminate
    // path, which is meant solely for the main WindowGroup window. Without this
    // guard, closing the Settings window (when it was the key window) was hiding
    // it through the main-window path and, with the menu bar off, quitting the
    // whole app.
    // Shared with the menu bar layer (StartupSettings/StatusItemTarget), which
    // needs the same answer when hunting for the real main window — a bare
    // `canBecomeMain` predicate happily returns Settings or Welcome, and
    // NSApp.windows order isn't guaranteed.
    static func isAuxiliaryWindow(_ window: NSWindow) -> Bool {
        let id = window.identifier?.rawValue ?? ""
        if id == WelcomeWindowID || id == UserManualWindowID { return true }
        // SwiftUI's Settings scene window identifies as "com.apple.SwiftUI.Settings".
        if id.localizedCaseInsensitiveContains("settings") { return true }
        if window.title == "Settings"
            || window.title == "ForgedBrew User Manual"
            || window.title == "Welcome to ForgedBrew" { return true }
        return false
    }

    private func isAuxiliaryWindow(_ window: NSWindow) -> Bool {
        Self.isAuxiliaryWindow(window)
    }

    // True for any window Sparkle presents (download/install progress, the update
    // alert, the permission prompt). Sparkle owns these via window controllers /
    // delegates that live in the Sparkle framework bundle, so we identify them by
    // their class's defining bundle — robust against localized titles and Sparkle
    // version bumps — and fall back to the `SU`/`SPU` class-name prefix Sparkle
    // uses. This keeps the main-window size guard and frame persistence from ever
    // latching onto a transient Sparkle window. Our own WindowSizeGuard delegate
    // is skipped (it isn't a Sparkle class), so a wrapped main window is unaffected.
    private func isSparkleWindow(_ window: NSWindow) -> Bool {
        func isSparkleClass(_ cls: AnyClass) -> Bool {
            if let id = Bundle(for: cls).bundleIdentifier,
               id.range(of: "sparkle", options: .caseInsensitive) != nil {
                return true
            }
            let name = NSStringFromClass(cls)
            return name.hasPrefix("SU") || name.hasPrefix("SPU")
        }
        if let controller = window.windowController, isSparkleClass(type(of: controller)) {
            return true
        }
        if let delegate = window.delegate, isSparkleClass(type(of: delegate)) {
            return true
        }
        return isSparkleClass(type(of: window))
    }

    @objc private func windowBecameVisible(_ note: Notification) {
        guard let window = note.object as? NSWindow, window.canBecomeMain else {
            return
        }
        MainActor.assumeIsolated {
            // Sparkle's own update windows (download/install progress, the update
            // alert, the permission prompt) must NEVER be mistaken for our main
            // window. If they were, we'd attach the WindowSizeGuard to them, force
            // our 1100x720 contentMinSize onto them, and — worst of all — persist
            // their short frame as ForgedBrewMainWindowFrame, so the app reopens
            // tiny after installing an update. Ignore them outright (and leave the
            // visible-window count alone, since we never observe their close).
            if isSparkleWindow(window) { return }
            // Only the MAIN WindowGroup window gets the red-X retargeting. Leave
            // auxiliary child windows (Settings, User Manual, Welcome) on their
            // normal close behavior so their red X just closes that one window.
            guard !isAuxiliaryWindow(window) else {
                StartupSettings.shared.windowDidBecomeVisible()
                return
            }
            // Retarget the red close button so the red X HIDES the window instead
            // of closing/destroying it when ForgedBrew should live on in the menu
            // bar. We do this at the button level rather than via the window
            // delegate because SwiftUI owns the WindowGroup's delegate and its
            // close path was bypassing windowShouldClose, fully terminating the
            // app (and the menu bar icon with it). Repointing the close button
            // target/action is something SwiftUI does not override.
            if let closeButton = window.standardWindowButton(.closeButton),
               !(closeButton.target === self && closeButton.action == #selector(handleCloseButton(_:))) {
                closeButton.target = self
                closeButton.action = #selector(handleCloseButton(_:))
            }
            // Give the main window a stable autosave name and a sane minimum
            // size. SwiftUIs own window-frame key embeds the full view-type
            // signature, so every content change mints a brand-new key and the
            // saved on-screen position is lost. A fixed name keeps a good
            // position across launches AND code edits.
            // Floor the CONTENT min size at the detail card minimum (scroll
            // column + the fixed 260pt info sidebar + the navigation sidebar +
            // spacing). The window uses .windowResizability(.contentMinSize), so
            // its size tracks the largest content shown. The Home/browse views
            // are narrower/shorter than a detail card, so opening a card used to
            // make the window JUMP BIGGER (and that resize relayout also tucked
            // the sidebar "Discover" header under the title bar). Setting the
            // floor here at the AppKit window level — NOT via a SwiftUI .frame on
            // the split view, which pulls content up under the title bar — makes
            // .contentMinSize resolve to this constant for every view, so the
            // window opens at this size and never grows on navigation. AppKit
            // clamps the upper bound via maxSize / WindowSizeGuard just below.
            window.contentMinSize = NSSize(width: 1100, height: 720)
            // HARD CAP: install an AppKit-level size guard so the window can
            // never grow past the usable screen, no matter how tall the SwiftUI
            // detail content reports its ideal height. windowWillResize returns
            // a clamped size BEFORE every resize (content-driven or user), which
            // is recursion-free (unlike calling setFrame during layout). We wrap
            // SwiftUIs own delegate so its behavior is preserved. Also set
            // maxSize as a second line of defense.
            if let screen = window.screen ?? NSScreen.main {
                let visible = screen.visibleFrame.size
                // Match WindowSizeGuard.cap(): leave clearance below the menu bar.
                window.maxSize = NSSize(width: visible.width,
                                        height: max(480, visible.height - 12))
            }
            if !(window.delegate is WindowSizeGuard) {
                let guardDelegate = WindowSizeGuard(forwarding: window.delegate)
                windowSizeGuards.append(guardDelegate)
                window.delegate = guardDelegate
            }
            // Keep the window inside the visible screen. We do this ONCE, on the
            // next run-loop turn, OUTSIDE AppKits layout/constraint pass. Doing
            // it inside that pass (or from didResize/didMove observers that call
            // setFrame) re-enters the constraint-update cycle and AppKit traps
            // with an uncaught exception, crashing the app. A single deferred
            // pass corrects a late saved/oversized frame without recursing.
            // Restore the user's last size/position (our stable key), then clamp
            // it on-screen. Deferred one runloop tick so it runs AFTER SwiftUI's
            // own default-size pass and therefore wins.
            // Stop SwiftUI/AppKit's own window+splitview state restoration from
            // churning competing keys and re-resizing the window at launch; we
            // own restore via WindowFramePersistence below.
            window.isRestorable = false
            // Restore the user's last size/position AND sidebar width.
            //
            // The hard part is that SwiftUI's .contentMinSize re-evaluates the
            // window size on content layout, and that pass lands at an
            // unpredictable point AFTER first show — so a handful of fixed
            // deferred restores can lose the race and the window opens at the
            // DEFAULT size. Instead we ENFORCE the saved frame with a short
            // repeating timer: every ~25ms we re-apply the saved frame + sidebar
            // for up to ~3s, stopping early once the on-screen frame matches the
            // saved target (within a few points). Saving stays suppressed
            // (isRestoring) for the whole enforcement window so none of these
            // programmatic setFrame echoes — or SwiftUI's late resize — overwrite
            // the user's saved value. We then re-arm saving.
            WindowFramePersistence.enforceRestore(on: window) { [weak self] w, visibleFrame in
                self?.fitWindowOnScreen(w, screenVisibleFrame: visibleFrame)
            }
            StartupSettings.shared.windowDidBecomeVisible()
        }
    }

    // One-shot, run-loop-deferred correction: cap the window to the usable
    // screen and push every edge on-screen. AppKit uses a bottom-left origin,
    // so clamp x into [minX, maxX - width] and y into [minY, maxY - height].
    // NOTE: this is intentionally NOT wired to resize/move notifications -
    // calling setFrame from inside the windows own layout cycle recurses and
    // crashes. Running once, deferred, is enough because the stable autosave
    // name keeps a good frame from then on.
    private func fitWindowOnScreen(_ window: NSWindow, screenVisibleFrame: NSRect? = nil) {
        guard let visible = screenVisibleFrame ?? (window.screen ?? NSScreen.main)?.visibleFrame else { return }
        let clearance: CGFloat = 12
        let maxHeight = max(480, visible.height - clearance)
        let original = window.frame
        var frame = original
        frame.size.width = min(frame.width, visible.width)
        frame.size.height = min(frame.height, maxHeight)
        frame.origin.x = min(max(frame.origin.x, visible.minX), visible.maxX - frame.width)
        frame.origin.y = min(max(frame.origin.y, visible.minY), visible.maxY - frame.height)
        if frame != original {
            window.setFrame(frame, display: true)
        }
    }

    // Red-X close button action. When ForgedBrew should keep living in the menu
    // bar (menu bar on, a live status item, or running headless) and this is the
    // last window, HIDE the window (orderOut) so the WindowGroup scene — and the
    // process — stays alive. Otherwise perform the normal close (which lets the
    // app quit as before when the menu bar is off).

    // Retains the window size guard delegate (NSWindow.delegate is weak).
    private var windowSizeGuards: [WindowSizeGuard] = []

    @objc private func handleCloseButton(_ sender: Any?) {
        MainActor.assumeIsolated {
            // Prefer the window whose close button was ACTUALLY clicked. Falling
            // straight to keyWindow was a coin flip whenever an auxiliary window
            // was in play — it could act on a different window than the one the
            // user clicked.
            guard let window = (sender as? NSView)?.window
                    ?? NSApp.keyWindow ?? NSApp.mainWindow
                    ?? NSApp.windows.first(where: { $0.canBecomeMain && $0.isVisible }) else { return }
            let s = StartupSettings.shared
            let liveInMenuBar = s.showInMenuBar || s.hasStatusItem || s.isRunningHeadless
            // Only OTHER MAIN windows count. Auxiliary windows must be excluded:
            // Welcome auto-opens after every update, and while it was on screen
            // this check saw it as "another window", took the performClose branch
            // below, and DESTROYED the main WindowGroup window — after which
            // "Open ForgedBrew" had nothing to re-show and only lit the Dock.
            let othersOpen = NSApp.windows.contains {
                $0 !== window && $0.canBecomeMain && $0.isVisible
                    && !Self.isAuxiliaryWindow($0)
            }
            if liveInMenuBar && !othersOpen {
                // Hide, don't close: keeps the scene + process alive in the menu
                // bar. The menu bar "Open ForgedBrew" re-shows this same window.
                window.orderOut(nil)
                s.windowDidClose()
            } else {
                // Normal close (menu bar off, or not the last window).
                //
                // close(), NOT performClose(). performClose() simulates a click
                // on the red X — and we retargeted that button's action to THIS
                // method (see windowBecameVisible), so performClose() called
                // straight back into handleCloseButton, which called
                // performClose() again, until the stack ran out. That's a
                // guaranteed SIGSEGV in the stack guard page, not a rare race:
                // any time this branch was reached, the app died. close() tears
                // the window down directly and cannot re-enter the button
                // action.
                window.close()
            }
        }
    }

    // Clicking the Dock icon (or otherwise reopening) when no window is visible
    // should bring ForgedBrew's window back. The return value decides whether
    // SwiftUI ALSO runs its own default reopen — which, with no visible window,
    // creates a fresh WindowGroup window.
    //
    // Two failed attempts at this hook are worth knowing about:
    //
    //   • Through 2.4.5 it returned an unconditional `true` AFTER calling
    //     showMainWindow(). When the window had been destroyed, that rebuilt one
    //     via openWindow(id:) and then let SwiftUI build another — two windows.
    //   • 2.4.6 (`6928861`) flipped it to an unconditional `false`. That stopped
    //     the double-up but broke two other cases: a reopen that lands during
    //     LAUNCH — the root .task has set the openWindow bridge but SwiftUI's
    //     launch window isn't in NSApp.windows yet — rebuilt a second window
    //     next to the one SwiftUI was about to show; and when showMainWindow()
    //     could not deliver a window at all, `false` also suppressed SwiftUI's
    //     fallback, stranding the user with a running app and NO window
    //     (reported 2026-09-11: only quitting and relaunching recovered it).
    //
    // So this hook no longer rebuilds anything itself. Three cases:
    //
    //   1. A hidden window exists (the red X hides rather than closes, so this
    //      is the common case): re-show it here — keeping the .accessory ->
    //      .regular ordering fix from `4634cd3` — and return false so SwiftUI
    //      doesn't double up.
    //   2. No window object yet and we are still inside the launch grace
    //      window: SwiftUI is about to show its own launch window. Do NOTHING
    //      and return false. Verified 2026-09-11 that returning true here makes
    //      SwiftUI's reopen add a SECOND window next to the launch one, exactly
    //      as our bridge used to.
    //   3. No window object, launch long over: it was destroyed (Cmd+W), or
    //      SwiftUI restored zero windows at launch and never made one. Return
    //      true and let SwiftUI's reopen build exactly one. This is what makes
    //      the stranded state unreachable — it needs no bridge and no window.
    //
    // The openWindow bridge is now used only by the menu bar's "Open
    // ForgedBrew", which has no SwiftUI reopen to fall back on.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag else { return true }
        return MainActor.assumeIsolated {
            let s = StartupSettings.shared
            if s.reshowMainWindowIfAlive() { return false }        // 1
            guard !s.isLaunchWindowPending else { return false }   // 2
            return true                                            // 3
        }
    }

    // ForgedBrew quits when its last window closes UNLESS it's living in the menu
    // bar. Whenever "Show in Menu Bar" is on, the menu bar icon is the user's way
    // back to the window, so closing the window should leave the app running in
    // the menu bar — regardless of whether the Dock icon is also kept. (It also
    // stays alive when running headless after a hidden login launch.)
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        let liveInMenuBar = MainActor.assumeIsolated {
            StartupSettings.shared.isRunningHeadless
                || StartupSettings.shared.showInMenuBar
                || StartupSettings.shared.hasStatusItem
        }
        return !liveInMenuBar
    }

    // The real termination gate. macOS/SwiftUI calls this both when the user
    // explicitly quits AND when the last window closes. Returning .terminateNow
    // from the last-window-closed path is what was killing the app (and the
    // menu bar icon) the moment the window's close button hid the last window.
    //
    // Rule: terminate only if the user explicitly asked to quit via the menu
    // bar icon's "Quit ForgedBrew" item (which sets userRequestedQuit), or if the
    // app is NOT living in the menu bar. Otherwise — i.e. the menu bar is on and
    // this quit came from Cmd+Q, the app menu's Quit, or the last window closing
    // — CANCEL termination and just hide all windows, so the menu bar icon stays
    // and "Open ForgedBrew" brings the window back.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let (userQuit, installingUpdate, liveInMenuBar) = MainActor.assumeIsolated {
            (StartupSettings.shared.userRequestedQuit,
             StartupSettings.shared.isInstallingUpdate,
             StartupSettings.shared.isRunningHeadless
                || StartupSettings.shared.showInMenuBar
                || StartupSettings.shared.hasStatusItem)
        }
        // Keep-alive rule: when ForgedBrew should live on in the menu bar, an
        // IMPLICIT exit — the last window closing on its own — is redirected to
        // hiding all windows so the menu bar icon (and the process) stays resident.
        // An EXPLICIT quit always terminates: Cmd+Q and the app menu's "Quit
        // ForgedBrew" set userRequestedQuit via the replaced .appTermination
        // command, and the menu bar icon's Quit item sets it via requestQuit().
        // A Sparkle-initiated relaunch (installingUpdate) must always terminate too,
        // or the update install stalls. The red-X close button never reaches here —
        // it's intercepted by handleCloseButton, which hides to the menu bar.
        //
        // A Quit Apple event from the Dock (its Quit item) or from the system
        // (log out / restart / shut down) is explicit as well. Cancelling those
        // blocked logout ("ForgedBrew interrupted restart") whenever the menu
        // bar icon was on. A Quit event from anything else is NOT treated as
        // explicit: window utilities such as Supercharge send one the moment
        // the last window closes, and honouring it (as 2.5.1 did) quit the app
        // out of the menu bar every time the red button was clicked.
        let quitEvent = Self.currentQuitEvent()
        if quitEvent.isSystemSessionEnd || installingUpdate {
            // Never hold up the system or Sparkle with a question.
            return .terminateNow
        }
        if userQuit || quitEvent.isQuit || !liveInMenuBar {
            let running = MainActor.assumeIsolated { AppDataService.shared.operationsInFlightCount }
            if running > 0, !Self.confirmQuitDuringOperations(count: running) {
                MainActor.assumeIsolated { StartupSettings.shared.userRequestedQuit = false }
                return .terminateCancel
            }
            return .terminateNow
        }
        // Stay alive in the menu bar: hide every window and cancel the quit.
        MainActor.assumeIsolated {
            for window in NSApp.windows where window.canBecomeMain {
                window.orderOut(nil)
            }
            StartupSettings.shared.windowDidClose()
        }
        return .terminateCancel
    }

    // Security: the admin (sudo) password the user may have entered to update
    // privileged casks lives in memory ONLY for the running session. Wipe it on
    // quit so a fresh launch always re-prompts. applicationWillTerminate runs on
    // the main thread, so we can touch the MainActor-isolated singleton directly.
    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppDataService.shared.wipeSessionSudoPassword()
        }
        // An operation cut short by this quit never reaches its own cleanup, so
        // remove any password helper files here.
        BrewCLIService.sweepAskpassLeftovers()
    }

    // What kind of quit, if any, the Apple event being handled right now is.
    // Four-char codes: 'aevt'/'quit' is Quit Application, and its optional
    // 'why?' parameter says the system is ending the session
    // ('logo' log out, 'rlgo' really log out, 'rest' restart, 'shut' shut down).
    private static func currentQuitEvent() -> (isQuit: Bool, isSystemSessionEnd: Bool) {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventClass == 0x6165_7674,   // 'aevt'
              event.eventID == 0x7175_6974       // 'quit'
        else { return (false, false) }
        let reason = event.attributeDescriptor(forKeyword: 0x7768_793F)?.enumCodeValue ?? 0  // 'why?'
        // 'spid' is the sending process; its bundle id says who is asking.
        let senderPID = event.attributeDescriptor(forKeyword: 0x7370_6964)?.int32Value
        let sender = senderPID.flatMap { NSRunningApplication(processIdentifier: $0)?.bundleIdentifier }
        return classifyQuit(senderBundleID: sender, reason: reason)
    }

    // Decides what a Quit Apple event means from who sent it and why.
    // Only the Dock and the system's own session end count as a real request
    // to quit; a Quit from any other app is left to the menu-bar keep-alive rule.
    nonisolated static func classifyQuit(senderBundleID: String?, reason: OSType)
        -> (isQuit: Bool, isSystemSessionEnd: Bool) {
        let sessionEndReasons: Set<OSType> = [0x6C6F_676F, 0x726C_676F, 0x7265_7374, 0x7368_7574]
        if sessionEndReasons.contains(reason) || senderBundleID == "com.apple.loginwindow" {
            return (true, true)
        }
        return (senderBundleID == "com.apple.dock", false)
    }

    // Quitting kills a running brew partway through, which can leave a package
    // half installed. Ask first. Returns true to go ahead with the quit.
    private static func confirmQuitDuringOperations(count: Int) -> Bool {
        MainActor.assumeIsolated {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = count == 1
                ? "An install or update is still running"
                : "\(count) installs or updates are still running"
            alert.informativeText = "Quitting now stops Homebrew partway through and can leave a package half installed. Wait for it to finish if you can."
            alert.addButton(withTitle: "Keep Running")
            alert.addButton(withTitle: "Quit Anyway")
            NSApp.activate(ignoringOtherApps: true)
            return alert.runModal() == .alertSecondButtonReturn
        }
    }
}

/// App entry point. Defines the scene graph (main WindowGroup with the
/// sidebar/detail split, plus the Settings, User Manual, and Welcome windows),
/// injects the shared services into the environment, and kicks off the launch
/// refresh + badge/background-check wiring.
@main
struct ForgedBrewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var appDataService = AppDataService.shared
    @State private var sidebarSelection: SidebarItem? = .home
    @State private var browseViewModel = BrowseViewModel()
    // Global catalog search text, bound to the toolbar search field.
    @State private var searchText = ""
    // Sparkle auto-update controller (feed/key configured in Info.plist).
    @State private var updater = Updater()

    // Opens the Welcome window programmatically on first run / after an update.
    @Environment(\.openWindow) private var openWindow
    // Handed to the AppKit layer the same way as openWindow (see the .task
    // below): the menu-bar popover's "All settings…" needs to raise the
    // Settings scene, and a nil-targeted `showSettingsWindow:` action from
    // outside the SwiftUI scene graph does not reliably find a responder.
    @Environment(\.openSettings) private var openSettings
    // Persisted record of the last app version that showed the Welcome window.
    // Empty = the app has never shown Welcome (i.e. a fresh first install).
    @AppStorage("forgedbrewLastWelcomeVersion") private var lastWelcomeVersion = ""

    // Current marketing version, e.g. "1.2.0".
    private var currentAppVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    // Shows the Welcome window automatically the first time the app ever runs,
    // and again whenever it runs a version it hasn't greeted the user on yet
    // (i.e. right after an update). Once shown, we stamp the current version so
    // it won't reappear on ordinary relaunches of the same version.
    private func showWelcomeIfNeeded() {
        let version = currentAppVersion
        guard !version.isEmpty else { return }
        guard lastWelcomeVersion != version else { return }
        lastWelcomeVersion = version
        openWindow(id: WelcomeWindowID)
    }

    var body: some Scene {
        WindowGroup(id: MainWindowID) {
            NavigationSplitView {
                SidebarView(selection: $sidebarSelection)
                    // Explicit sidebar column width for deterministic split-view
                    // sizing at launch.
                    .navigationSplitViewColumnWidth(min: 240, ideal: 360, max: 420)
            } detail: {
                DetailRouter(selection: $sidebarSelection,
                             browseViewModel: browseViewModel,
                             searchText: $searchText)
                    // Attach .searchable to the DETAIL content rather than the
                    // NavigationSplitView itself. When it sat on the split view,
                    // AppKit inserted the toolbar NSSearchField during the
                    // window's initial layout pass, which re-entered layout and
                    // produced the once-logged "_NSDetectedLayoutRecursion"
                    // warning at launch. Hosting it on the detail column lets that
                    // column finish its first layout before the search field
                    // participates, which removes the recursion. The binding is
                    // unchanged, so search behavior is identical.
                    .searchable(text: $searchText, placement: .toolbar, prompt: "Search apps, casks, and formulae")
                    // Hide the window toolbar's own background material. The
                    // detail-card fixed header now paints its OWN opaque
                    // windowBackgroundColor that extends up into the title-bar
                    // zone, so a separate visible toolbar background is both
                    // redundant and harmful: on macOS 26 the toolbar background
                    // is what the automatic scroll-edge effect blurs/fades,
                    // ghosting the header icon + title (the reported "black/
                    // opaque bar"). Removing the toolbar background removes the
                    // fade material entirely; the header's solid fill provides a
                    // clean band. No-op visual change for the browse grids, which
                    // already supply their own opaque header background.
                    .toolbarBackground(.hidden, for: .windowToolbar)
                    // macOS 26 applies an automatic "scroll edge effect" — a
                    // blur/fade — to content under the window toolbar. That fade
                    // is what ghosts the top of the detail-card header and the
                    // browse category chips (the reported "opaque bar"). Force
                    // the HARD style on the whole detail column so the toolbar
                    // uses a crisp cutoff (no fade) instead. Propagates to every
                    // descendant scroll view too. No-op before macOS 26.
                    .hardScrollEdge(.top)
            }
            // Spotlight result tap. macOS delivers the tap as a user activity of
            // type CSSearchableItemActionType; the tapped item's unique id
            // ("cask:<token>" / "formula:<token>", per SpotlightIndexer) is in
            // userInfo under CSSearchableItemActivityIdentifier. Forward it to the
            // shared deep-link coordinator, which DetailRouter turns into an in-app
            // detail page.
            .onContinueUserActivity(CSSearchableItemActionType) { activity in
                guard let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return }
                appDataService.requestDeepLink(spotlightID: id)
            }
            // App-wide spinner. Replaces the system circular ProgressView (an
            // AppKit-hosted view) with a pure-SwiftUI arc, which removes the
            // benign macOS layout-recursion / min<=max console warnings the
            // AppKit spinner emits inside flexible containers. Propagates via
            // the environment to every ProgressView in the app.
            .progressViewStyle(.forgedbrew)
            .environment(appDataService)
            .environment(updater)
            .task {
                // Hand SwiftUI's openWindow action down to the AppKit layer. The
                // AppDelegate and the menu bar's StatusItemTarget are plain
                // NSObjects living outside the SwiftUI environment, so they can't
                // reach @Environment(\.openWindow) themselves — without this
                // bridge they can only order EXISTING windows front, which is
                // useless once the WindowGroup window has been destroyed.
                StartupSettings.shared.openMainWindow = { openWindow(id: MainWindowID) }
                StartupSettings.shared.openSettingsWindow = { openSettings() }
                // First run / post-update greeting. Skipped on headless login
                // launches (menu-bar-only start), where no main window is shown;
                // the user will see Welcome the next time they open the app.
                if !StartupSettings.shared.isRunningHeadless {
                    showWelcomeIfNeeded()
                }
                // Full app-wide refresh: Homebrew data AND the Mac/other-app
                // scan, so every panel is populated up front (Bug 4). Shared
                // with the AppDelegate, which starts it at launch because this
                // .task never runs on a windowless login launch. The badge is
                // kept in sync by the coordinator for the same reason.
                await BackgroundRefreshCoordinator.shared.launchRefresh(appData: appDataService)
            }
            // First-run gate: if Homebrew isn't installed, greet the user with
            // a sheet that explains why and offers a one-tap path to install it
            // (brew.sh + the copyable install command). fetchBrewVersion(), run by
            // the launch refresh, sets brewMissing from a fast filesystem check.
            .sheet(isPresented: Bindable(appDataService).brewMissing) {
                HomebrewMissingSheet(
                    isPresented: Bindable(appDataService).brewMissing
                )
            }
            // Second gate: Homebrew IS installed but refuses to run because the
            // Xcode license hasn't been accepted (re-armed by every major Xcode
            // update). Set by AppDataService.noteBrewFailure() when a brew read
            // dies with Homebrew's license message. The sheet accepts it for the
            // user with their admin password, or shows the Terminal command.
            .sheet(isPresented: Bindable(appDataService).xcodeLicenseRequired) {
                XcodeLicenseSheet(
                    isPresented: Bindable(appDataService).xcodeLicenseRequired
                )
                .environment(appDataService)
            }
            // Any OTHER brew failure: show brew's own words at the top of the
            // window instead of leaving the lists silently empty.
            // Attached AFTER .environment(appDataService) in this chain, so the
            // service must be re-injected here — an overlay does not inherit
            // it, and @Environment(AppDataService.self) traps when it's missing.
            .overlay(alignment: .top) {
                BrewErrorBanner()
                    .environment(appDataService)
            }
            .animation(.easeInOut(duration: 0.25), value: appDataService.lastError)
            // Non-blocking "Refreshing your data…" indicator. Shown in the
            // bottom-trailing corner while a full app-wide refresh runs (launch
            // or global rescan) so the user knows panels are still filling in,
            // and removed automatically when refreshEverything() completes. It's
            // an overlay (not a sheet/alert) so the window stays fully usable.
            .overlay(alignment: .center) {
                // Centered so the launch "Refreshing your data…" notice is
                // easy to see — the bottom-trailing corner was easy to miss.
                if appDataService.isRefreshingEverything {
                    RefreshingDataIndicator()
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .animation(.easeInOut(duration: 0.25), value: appDataService.isRefreshingEverything)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1440, height: 860)
        // Pin the main window to a minimum content size instead of the default
        // automatic resizability. Without this, the WindowGroup sizes to the
        // detail content ideal width, which the Installed view (segmented
        // filters + badges + explainer) pushed past the physical screen width.
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                CheckForUpdatesView(updater: updater)
            }
            // Cmd+Q (and the app menu's "Quit ForgedBrew") must TRULY quit, even
            // with the menu-bar icon enabled. We replace the standard Quit item so
            // it flags an explicit user quit (requestQuit) before terminating;
            // otherwise applicationShouldTerminate's menu-bar keep-alive rule would
            // redirect Cmd+Q to merely hiding the window. The red-X close button is
            // unaffected — it still hides to the menu bar (see handleCloseButton).
            CommandGroup(replacing: .appTermination) {
                Button("Quit ForgedBrew") {
                    // requestQuit() flags the explicit quit AND terminates, so the
                    // menu-bar keep-alive rule doesn't redirect this to "hide".
                    StartupSettings.shared.requestQuit()
                }
                .keyboardShortcut("q", modifiers: .command)
            }
            // Replace the default "ForgedBrew Help" item (which points at a help
            // book that does not exist, so it shows "ForgedBrew Help isn't
            // available") with our in-app User Manual window — the same scrollable
            // guide opened from Settings > About > Open User Manual.
            CommandGroup(replacing: .help) {
                Button("ForgedBrew Help") {
                    openWindow(id: UserManualWindowID)
                }
                .keyboardShortcut("?", modifiers: .command)
            }
        }

        // Standard macOS Settings window (ForgedBrew > Settings…, Cmd-,). It hosts
        // the SAME tabbed SettingsView the sidebar row shows, so both doors open
        // identical content. The Settings scene is a sibling of WindowGroup and
        // does NOT inherit its environment, so inject the shared services here.
        Settings {
            SettingsView()
                .environment(appDataService)
                .environment(updater)
                .progressViewStyle(.forgedbrew)
        }

        // In-app User Manual window (opened from Settings ▸ About ▸ Open User
        // Manual via openWindow(id: UserManualWindowID)). A dedicated, resizable,
        // scrollable window so users get the full guide — with screenshots and
        // how-tos — without leaving the app for a README on GitHub. Like the
        // Settings scene, this is a sibling of WindowGroup and does NOT inherit
        // its environment, so inject the shared services here too.
        Window("ForgedBrew User Manual", id: UserManualWindowID) {
            UserManualView()
                .environment(appDataService)
                .environment(updater)
                .progressViewStyle(.forgedbrew)
        }
        .defaultSize(width: 820, height: 760)
        .windowResizability(.contentMinSize)

        // Welcome window. Shown automatically on first install and after each
        // update (see showWelcomeIfNeeded), and openable any time. A sibling of
        // WindowGroup, so it does NOT inherit its environment.
        Window("Welcome to ForgedBrew", id: WelcomeWindowID) {
            WelcomeView()
                .environment(appDataService)
                .environment(updater)
                .progressViewStyle(.forgedbrew)
        }
        .defaultSize(width: 560, height: 620)
        .windowResizability(.contentSize)
    }
}

// MARK: - RefreshingDataIndicator
//
// The small, non-blocking "Refreshing your data…" pill shown in the corner of
// the main window while a full app-wide refresh runs at launch (or after a
// global rescan). It's purely informational — a spinner + label in a capsule
// — so the window stays interactive while panels fill in behind it. The
// parent toggles its visibility on AppDataService.isRefreshingEverything.
private struct RefreshingDataIndicator: View {
    // A deep, restful forest green — easy on the eyes (the earlier bright green
    // was too glaring against the white text).
    private static let darkGreen = Color(red: 0.09, green: 0.34, blue: 0.18)

    var body: some View {
        HStack(spacing: 18) {
            ProgressView()
                .controlSize(.large)
                .tint(.white)
            VStack(alignment: .leading, spacing: 4) {
                Text("Refreshing your data…")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                Text("Updating installed apps, updates, and more.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 24)
        .background(
            Self.darkGreen,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 16, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Refreshing your data")
    }
}
