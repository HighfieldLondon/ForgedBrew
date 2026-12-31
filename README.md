# ForgedBrew

**A tough, beautiful GUI for Homebrew on macOS.**

ForgedBrew turns Homebrew — the command-line package manager millions of Mac
users rely on — into a fast, native Mac app you can actually see. Discover and
install apps, keep everything up to date, organize your software, and keep your
Mac healthy and secure — all without touching the Terminal.

> Built for macOS · Apple Silicon · SwiftUI · powered by Homebrew

---

## Screenshots

| | |
|---|---|
| ![Home — Discover, Featured & Trending](docs/screenshots/01-home.png) | ![Browse the full catalog](docs/screenshots/02-browse.png) |
| **Home** — Discover, Featured & Trending | **Browse** — the full catalog |
| ![Browse by category with sort & filters](docs/screenshots/06-category-browse.png) | ![Installed apps & formulae](docs/screenshots/03-installed.png) |
| **Categories** — filter & sort the catalog | **Installed** — everything Homebrew manages |
| ![Homebrew Updates](docs/screenshots/04-updates.png) | ![Maintenance & security tools](docs/screenshots/05-maintenance.png) |
| **Updates** — apply updates individually or all at once | **Maintenance** — health, diagnostics & security |
| ![Settings](docs/screenshots/07-settings.png) | ![About](docs/screenshots/08-settings-about.png) |
| **Settings** — appearance, startup & updates | **About** — version & attribution |
| ![Built-in User Manual](docs/screenshots/09-user-manual.png) | ![Welcome screen](docs/screenshots/10-welcome.png) |
| **User Manual** — searchable, with annotated wireframes | **Welcome** — first-run onboarding |

---

## What's new in 2.5.2

**A fix for the app closing when it should stay in the menu bar.**

- **Closing the window no longer quits ForgedBrew when Supercharge is installed.**
  With Supercharge installed, and its option to quit an app when the red close
  button is clicked turned on, ForgedBrew would close along with its menu bar icon.
  This is now fixed: the window closes and ForgedBrew stays in the menu bar. Quit
  from the Dock, log out, restart and shut down still work as they should.

---

## What's new in 2.5.1

**Further enhancements and features: a full security and reliability pass.**

- **Safer handling of your admin password.** It's kept more tightly while Homebrew
  runs, and its temporary helper files are removed after every use.
- **Nothing is deleted without asking.** ForgedBrew now confirms before uninstalling
  from an app's page, removing all unused packages, removing a Homebrew duplicate, or
  clearing quarantine from every file. Apps it removes with admin rights always go to
  the Trash.
- **It asks before quitting mid-install,** so an update isn't cut off halfway. Log
  out, restart and shut down are no longer held up when the menu bar icon is on, and
  Quit from the Dock really quits.
- **Vulnerability Scan checks the version you have installed,** not the newest one,
  and says so when some packages couldn't be checked.
- **Failures are reported accurately.** Success and failure now follow Homebrew's own
  result. A failed install stays on screen longer, with a **Show Logs** button for
  the full output.
- **Notes are safe.** A note can no longer be lost by saving too quickly, and notes
  on command-line tools now appear in Notes & Tags.
- **Missing details are back:** licenses, Auto-Updates, minimum macOS and
  dependencies on app pages.
- **Updates from third-party taps are found,** and pinned formulae no longer appear
  as updates that can never finish.
- **Brewfile export includes your taps,** and import adds them back.
- **The Taps page buttons work,** and Add Tap explains what went wrong.
- **Update All respects your search.** While filtering, it updates only what's shown.
- **A much smaller, tidier database.** Packages Homebrew has removed leave the
  catalog, and the search index no longer grows over time. On a long-used Mac this
  can free several hundred megabytes. The catalog refreshes once after updating.
- Smaller fixes for the menu bar status, the Mac Store/Other Apps list, beta
  versions shown as updates, and blank thumbnails.

---

## What's new in 2.5.0

**More control over what ForgedBrew tells you about, and a fix for the menu bar
after a restart.**

> **Thank you to [dorenseanmichael](https://github.com/dorenseanmichael)**, whose
> [feature suggestions](https://github.com/HighfieldLondon/ForgedBrew/issues/4)
> shaped this release. Have an idea of your own?
> [Open an issue](https://github.com/HighfieldLondon/ForgedBrew/issues).

- **Ignore updates for individual apps.** Every app on the Mac Store/Other Apps
  screen has an **Ignore Updates** button. Ignored apps leave the updates list, the
  count and notifications, and you can manage them from the new Ignore List in
  Settings. Homebrew packages still use Park.
- **Turn the update counts off.** Separate switches hide the number on the Dock icon
  and on the menu bar icon. Background checks and notifications carry on as before.
- **Homebrew only, if you prefer.** Turn off **Check apps from outside Homebrew** in
  Settings and ForgedBrew stops checking App Store and directly downloaded apps and
  hides their screens.
- **Dismiss health warnings you've already checked**, in Maintenance or in the menu
  bar. A dismissed warning comes back if its details change, and you can restore it
  at any time. Ordinary Homebrew warnings are also no longer shown in red as if they
  were serious errors.
- **The menu bar count works after a restart.** When ForgedBrew started at login, it
  didn't check for updates until you opened its window. It now checks straight away.
- **The Dock count shows when it should.** It could stay missing even with updates
  waiting. If macOS is hiding it because of your notification settings, Settings now
  says so and takes you to the right place.
- **Update notifications aren't missed** when a new update arrives just as another is
  installed.
- **Trust Management Screening has been removed.** It prepared for Homebrew's
  September 2026 change, which has now happened. Apps Homebrew has disabled no
  longer appear in the catalog. Security Scan and Remove Quarantine are still here.

---

## What's new in 2.4.9

**macOS 27 support.** On macOS 27, ForgedBrew reported Full Disk Access as not
granted no matter what System Settings said — and turning it off and on again
made no difference.

- **Full Disk Access is detected correctly on macOS 27.** macOS 27 moved the
  data ForgedBrew used to check, so the check always failed. It now checks
  in a way that works on macOS 27 and on earlier versions, so a grant you've
  already made shows up as granted. If you saw the "Full Disk Access needed"
  notice after upgrading, updating to this version is the fix — nothing to
  change in System Settings.

---

## What's new in 2.4.8

**Homebrew 7 support.** Homebrew 7 refuses to run until the Xcode license has
been accepted — and that happens again after every major Xcode update. Until
now that left ForgedBrew showing an empty Installed list with no explanation.

- **ForgedBrew tells you when Homebrew can't run, and fixes it.** If the Xcode
  license needs accepting, a clear prompt explains why your apps aren't showing
  and offers **Accept now** — enter your administrator password and ForgedBrew
  accepts the license and refreshes. Prefer Terminal? The exact command is
  shown and copyable.
- **Other Homebrew problems are shown, not hidden.** Whatever Homebrew
  complained about — a network failure, a broken tap — now appears at the top
  of the window in Homebrew's own words, instead of a silently empty list.
- **The menu bar knows too.** The popover's Homebrew Health section flags when
  Homebrew can't run and points you to the fix.

---

<details>
<summary><strong>Earlier releases</strong></summary>

### 2.4.7

**A fix for "ForgedBrew won't open", plus two menu bar improvements.**

- **ForgedBrew opens when you open it.** With the menu bar icon on and the Dock
  icon off, launching ForgedBrew could start it silently in the menu bar with no
  window — and clicking its Dock or Finder icon again did nothing until you quit
  and relaunched. Both causes are fixed: an ordinary launch is no longer mistaken
  for a login launch, and reopening the app always brings back exactly one window.
- **Updates from the menu bar are ready to launch.** Update and Update All & Purge
  Cache in the menu bar popover now also clear the quarantine flag on each updated
  app — the same thing Maintenance ▸ Remove Quarantine does — so you don't need to
  open the main window afterwards.
- **Settings in the menu bar.** A new Settings section in the popover, below
  Appearance, for the settings that matter when you live in the menu bar:
  background update checks and how often they run, notifications for new updates,
  and loading ForgedBrew at login. They're the same settings as in the main
  window, and "All settings…" opens the full Settings window for everything else.
- **Various minor fixes and clean-ups** under the hood.

### 2.4.6

**Minor bug fixes and clean-up.** A small maintenance release, mostly about how
the main window opens and closes.

- **The red close button works on the first click.** If you run ForgedBrew from
  the menu bar with the Dock icon turned off, closing the window used to take
  two clicks — the first one did nothing at all. One click now closes it.
- **No more duplicate windows.** Opening ForgedBrew while it was already running
  could leave you with two identical windows stacked on top of each other. You
  now always get the one window.
- **Various minor fixes and clean-ups** under the hood.

---

### 2.4.5

**Menu bar fixes and polish.** A maintenance release that fixes the menu-bar
update password prompt and tidies up a few rough edges.

- **The menu-bar password prompt stays put.** Applying an update from the
  menu-bar popover right after launch could make the password field flash up
  and vanish before you could type — previously you had to open the main window
  once to make it work. It now stays open in the popover so you can enter your
  password straight away.
- **Various minor fixes and clean-ups** under the hood.

---

### 2.4.4

**Expanded menu bar icon features.** The menu-bar icon is now a compact control
center for Homebrew — check your Mac's health, apply updates, and restyle the
icon without ever opening the main window.

- **A richer menu bar popover.** Clicking the icon opens a tidy popover with
  collapsible sections instead of the old three-item menu:
  - **Homebrew Health** — a live `brew doctor` status ("Homebrew is healthy," or
    a short summary of what needs a look) with a **Re-check** button.
  - **Updates** — how many updates are waiting, with **Update All & Purge Cache**,
    **Refresh All**, and per-package **Update** buttons.
  - **Appearance** — recolour the menu-bar icon on the spot.
  Only one section is open at a time, so the popover stays compact even with
  dozens of outdated packages.
- **Choose your menu bar icon colour.** Amber (the classic), Monochrome, Blue,
  Green, Red, or Purple — set it from the popover's Appearance section or from
  Settings ▸ General & Updates ▸ Appearance. Monochrome is drawn as a template
  image, so macOS matches it to your menu bar automatically and dims it on
  inactive displays.
- **Update straight from the menu bar.** Apply updates without opening the main
  window; ForgedBrew asks for your password right inside the popover when a
  package needs it.
- **Right-click for the quick menu.** A right-click (or two-finger / Control-click)
  still drops the classic Open ForgedBrew · Refresh All · Quit menu for fast access.

---

### 2.4.3

Refinements to the update experience and the Maintenance screen.

- **Mac Store / Other Apps are now awareness-only.** ForgedBrew still detects and
  shows when your non-Homebrew apps (Mac App Store and direct downloads) have an
  update — but it no longer tries to update them in place, because that path was
  unreliable: it could report success without the app actually updating. To
  update one, open the app and use its own updater, or update a Mac App Store app
  in the App Store. Deeper in-place update support is planned for a future release.
- **Consistent update styling.** The per-row Update, Update Selected, and Update
  All buttons on the Homebrew Updates screen now share the same warm Homebrew
  amber, tuned so it reads as calm rather than fluorescent.
- **Tidier Maintenance screen.** brew-doctor Diagnostics now sits beside the
  health ring (less scrolling), and when it finds issues they're listed as clean,
  clearly-bordered cards.
- **Under the hood.** Added an automated test suite covering the risky
  update-detection, security, and version-comparison logic.

---

### 2.4.2

A focused follow-up to 2.4.1 that widens the security scan and fixes a cosmetic
install-date glitch.

- **The Security Scan now covers every installed app.** Previously it checked
  only apps Homebrew installed as casks; it now runs macOS's own signature,
  notarization, and Gatekeeper checks against **every app** in /Applications,
  ~/Applications, and your custom folders — including apps you installed
  yourself and ForgedBrew itself. Results are still listed A–Z and remembered
  for 24 hours, so the larger sweep only re-runs occasionally.
- **No more "Installed Dec 31, 1903."** After an in-app update, ForgedBrew (and
  any app updated in place) could show a nonsensical 1903 install date. The date
  is now read correctly, which also fixes sorting by install date.
- **Clearer quarantine wording.** The quarantine sheet no longer hardcodes
  "/Applications and ~/Applications" — it reflects all the folders ForgedBrew
  actually scans, including your custom ones.

---

### 2.4.1

Sharper, faster **Trust Management Screening** and security scanning ahead of
Homebrew's **September 1, 2026** cask-quarantine change — plus a broad round of
cleanup and refinement across the app.

**Trust Management & security scanning**

- **No more false alarms on large apps.** Big application bundles — Microsoft
  Teams, Word, Excel, Outlook, and Affinity, for example — can take 20–30
  seconds for macOS to fully assess. Those scans now get the time they need, and
  a scan that still can't finish is reported as *inconclusive* rather than as a
  Gatekeeper failure. Healthy, fully-trusted apps no longer appear in the
  at-risk list.
- **Online notarization is now recognized.** Some apps are notarized by Apple
  without stapling the ticket into the app bundle (Microsoft's Office and Edge
  builds, for example). ForgedBrew now reads macOS Gatekeeper's own verdict, so
  these correctly show as **notarized** instead of a false "not notarized"
  warning.
- **Scans are remembered.** Security and Trust results are now saved with a
  **"Last scanned…"** timestamp and a **Re-scan** button. Reopening a scan
  screen shows your most recent results instantly instead of re-running
  everything; a fresh scan kicks off automatically only when the saved one is
  more than 24 hours old.
- **More precise vulnerability severity.** CVE results now carry a proper CVSS
  v3 severity rating instead of falling back to "Unknown" when an advisory
  publishes only a CVSS vector.

These scanning changes only make the verdicts *more* accurate — genuinely
untrusted apps (an invalid signature, or one that was never notarized) are still
flagged exactly as before.

**Cleanup & refinement**

- **Reliable installs from every screen.** Installing a cask or formula from
  Home, Browse, Search, or Favorites now uses the same secure, password-aware
  path as the detail page — so an app that needs administrator rights asks for
  your password instead of silently stalling.
- **⌘Q now quits.** With the menu-bar icon enabled, ⌘Q (and the app menu's Quit)
  now fully quit ForgedBrew; the red close button still tucks it back into the
  menu bar.
- **More accurate update detection.** A build-number suffix on one side of a
  version (e.g. "2.0.1 (4521)") no longer triggers a phantom "update available,"
  while genuine point releases (2.0 → 2.0.1) are reliably detected.
- **Better search.** Multi-word searches match again even when the words aren't
  adjacent, and queries with symbols like `c++` or `node-red` no longer come up
  empty.
- **Faster, lighter catalog.** The formula catalog now revalidates with the
  server and skips a full re-download when nothing changed, and several internal
  caches are bounded so memory stays in check during long sessions.
- **Steadier window restore.** ForgedBrew reopens at the size you left it
  (including after an in-app update) and no longer fights you if you drag the
  sidebar right after launch.
- **Under the hood.** A thorough internal documentation pass plus multiple rounds
  of automated QA hardened correctness, concurrency, and security across the app.

---

### 2.4.0

A round of cleanup, refinement, bug fixes, and improvements:

- **Fixed a stray spinner** that could briefly appear at the top of the
  Maintenance scan sheets during Security, Vulnerability, and other streaming
  scans.
- **More reliable background refresh** — overlapping refreshes no longer drop
  results or leave a stale update badge or notification behind.
- **Tidier, safer install & cleanup** — the install/cleanup log is capped so
  long operations stay responsive, and background `brew cleanup` is now tracked
  and cancelled cleanly when a new operation starts.
- **Fresher details** — analytics, GitHub stars, license, and "last updated"
  dates refresh efficiently instead of occasionally showing stale values, while
  the large catalog stays fast.
- **No more hangs from stuck helpers** — a wedged `mas` or `du` system process
  can no longer stall a scan; these are now timed out and cleaned up.
- **Snappier Installed & Updates lists** on large libraries.
- **More accurate vulnerability severity** — a true "None" rating for items with
  a CVSS score of 0.0, distinct from "Unknown."
- **Security hardening** — added protection against server-side request forgery
  when fetching update info from app metadata, and the optional SerpApi key is
  no longer retained in the on-disk network cache.

---

### 2.3.7

A round of correctness, performance, and reliability polish:

- **More reliable update detection** — apps that bump only their build number
  (common for self-updating apps like browsers and Office) are no longer
  missed, and version comparison handles `v`-prefixed and parenthesised build
  versions correctly.
- **Smoother Installed & Updates lists** — date formatting and the update HUD
  were optimised to do less work while you scroll, so large libraries feel
  snappier.
- **Sturdier networking** — catalog and detail requests now have explicit
  timeouts, so a slow or flaky connection can no longer hang a load for a full
  minute.
- **Lighter memory use** — the in-memory caches for README, About, and
  Wikipedia text are now bounded, keeping memory in check during long browsing
  sessions.
- **Smarter Shortcuts/Siri install** — the "Install Cask" intent now asks for
  confirmation before installing and reports success based on what was actually
  installed, not by guessing from log text.
- **More accurate Open-Source & security info** — GitHub repository detection
  ignores query strings and non-repository links, improving the "Open Source"
  badge and vulnerability lookups.
- **Hardened admin-password handling** and a more accurate description of how
  your password is used, plus a startup-robustness fix so a stale local cache
  entry can never prevent the app from opening.

</details>

---

## Why ForgedBrew

Homebrew is incredibly powerful, but it lives entirely in the Terminal. That
means typing exact package names, remembering commands, and never really
*seeing* what you have installed or what needs attention. ForgedBrew gives
Homebrew a strong, modern face:

- **See everything** — every app and command-line tool Homebrew manages, in one
  place, with icons, descriptions, and version info. You will see a Summary Card View
  and Detailed Card View with everything you need to see within the ForgedBrew GUI!
- **Find anything fast** — search the entire catalog by name, by Homebrew token,
  or by *what an app does* ("password manager", "screenshot").
- **One-click install & update** — ForgedBrew runs Homebrew for you and shows
  live progress. No commands to memorize.
- **Stay healthy & safe** — built-in maintenance and security tools that keep
  your Homebrew install clean and flag risky software.

### A quick vocabulary

ForgedBrew uses Homebrew's own terms, explained in plain language throughout the
app:

- **Cask** — a Mac app installed by Homebrew (for example, VS Code or Firefox).
- **Formula** — a command-line tool installed by Homebrew (for example, `git`
  or `wget`).
- **Tap** — an extra source of Homebrew recipes beyond the official catalog.

---

## Features

### Discover
- **Home** — a curated starting grid of featured and popular apps.
- **Currently Trending · 3-Month Trend · Top Past Year** — discover great
  software ranked by real Homebrew install popularity.
- **Browse All / Categories & Formulae** — browse the full catalog by category,
  including command-line tools (formulae).
- **Search** — always in the toolbar, on every screen. Searches Mac apps (casks)
  and command-line tools (formulae) at once, across names, Homebrew tokens, and
  descriptions, so you can find things by *what they do*, not just what they're
  called. Results rank exact matches and popularity first.

### Organize
- **The detail card** — a rich view of any app or tool: description, version,
  homepage, license, dependencies, disk footprint, screenshots, and a one-click
  Install / Uninstall.
- **Favorites** — heart the apps you care about for quick access.
- **Notes & Tags** — annotate and organize your software your way.
- **Parked** — hold an individual app's updates so it's skipped by "Update All."

### Installed & Updates
- **Installed Apps & Formulae** — everything Homebrew manages on your Mac.
- **Homebrew Updates** — see every available update and apply them individually
  or all at once.
- **Mac Store / Other Apps** — ForgedBrew also surfaces *available* updates for
  apps *outside* Homebrew (Mac App Store and direct downloads), so you can see at
  a glance what's out of date across your whole Mac and open each app to update it.
  Don't want to hear about one? **Ignore Updates** takes it off the list and the count.

### Maintain & Secure
- **Maintenance tools** — keep your Homebrew installation healthy (cleanup,
  diagnostics, orphaned-package detection, duplicate detection, and more). Dismiss
  a health warning you've already checked; it returns only if its details change.
- **Security scanning** — surface Gatekeeper risks, clear quarantine, and flag
  known vulnerabilities so you know what's safe and what isn't.
- **Cache, Backup & Restore** — manage ForgedBrew's on-disk cache and back up /
  restore your setup.

### Settings
- **Appearance** — choose Light, Dark, or System (matches the quick toggle at the
  bottom of the sidebar). ForgedBrew opens in dark mode by default.
- **Load on startup** — open ForgedBrew automatically when you log in.
- **Keep in Dock** — show the icon (with an update-count badge) in the Dock, or
  hide it to keep the Dock clear.
- **Show in menu bar** — add a menu-bar icon with the update count. Click it for a
  popover with Homebrew health, updates (including Update All & Purge Cache), and
  the icon-colour picker; right-click for a quick Open · Refresh All · Quit menu.
  Combined with launch-at-login, ForgedBrew can start quietly in the menu bar.
- **Update counts** — turn the number on the Dock icon or the menu-bar icon off
  separately, without affecting background checks or notifications.
- **Check apps from outside Homebrew** — on by default. Turn it off to skip Mac App
  Store and directly downloaded apps entirely, or use the **Ignore List** to skip
  just a few.
- **Self-updating apps** — optionally include apps that update themselves (Office,
  Chrome, Claude) in update checks.
- **App Locations** — choose which folders ForgedBrew scans for installed apps;
  the standard Applications folders are on by default, plus up to five custom
  folders.
- **APIs (optional)** — app screenshots come from each app's GitHub README and
  repository preview with no setup. You can optionally add a personal SerpApi key
  to also find screenshots for apps that don't publish one. The key is stored
  only on your Mac and is never bundled or shared.

### Polished & private
- Native SwiftUI app with a clean two-pane layout and a complete, built-in
  **User Manual** (searchable, with annotated wireframes of every screen). It
  appears automatically on first install and after each update via the Welcome
  window, and is always one click away from Settings ▸ About.
- Optional menu-bar mode that can start hidden at login.
- Automatic updates via Sparkle.
- Your data lives locally in `~/Library/Application Support/ForgedBrew/`.

---

## Requirements

- macOS (Apple Silicon), including macOS 27.
- [Homebrew](https://brew.sh), including Homebrew 7 — ForgedBrew will guide you if it
  isn't installed yet, and will prompt you (with a one-click fix) if Homebrew is waiting
  on the Xcode license after an Xcode update.

## Installing

1. Download **ForgedBrew.dmg** from the
   [latest release](https://github.com/HighfieldLondon/ForgedBrew/releases/latest).
2. Open the DMG and drag **ForgedBrew** into your **Applications** folder.
3. Double-click to launch.

> **First launch:** macOS will ask once — *"ForgedBrew was downloaded from the
> Internet. Are you sure you want to open it?"* — just click **Open**. This is
> normal and expected for any app downloaded from the web. Because ForgedBrew is
> signed with an Apple Developer ID and notarized by Apple, you get a simple
> one-click confirmation (not a security block), and macOS won't ask again after
> the first open.

ForgedBrew is signed with an Apple Developer ID and **notarized by Apple**, so it
opens normally with a standard double-click — no right-click or security
workaround needed.

## Updates

ForgedBrew updates itself automatically using the Sparkle framework, checking a
signed appcast so you always have the latest version. You can also check on
demand from Settings ▸ General & Updates.

## Development & testing

ForgedBrew is a single-target SwiftUI app — open `ForgedBrew.xcodeproj` in Xcode
and build; no code generation or extra tooling required.

The correctness- and security-critical *pure* logic is covered by a unit-test
suite (Swift Testing) in `ForgedBrewTests/`, which I run locally before cutting a
release:

```sh
xcodebuild test -project ForgedBrew.xcodeproj -scheme ForgedBrew \
  -destination 'platform=macOS'
```

(or press ⌘U in Xcode). It currently covers version comparison (update
detection), the CVSS base-score calculator, terminal/ANSI output parsing, the
SSRF URL guard, bundle install-date handling, new-update detection, and dismissed
health warnings — the spots most prone to subtle regressions. These run locally rather than in CI.

---

## About

ForgedBrew is developed by Highfield-London. Website: **ForgedBrew.com**.

Homebrew and the Homebrew logo are trademarks of the Homebrew project;
ForgedBrew is an independent GUI client and is not affiliated with or endorsed
by the Homebrew project.

© 2026 Highfield-London

## License

ForgedBrew is licensed under the Apache License 2.0.
See the [LICENSE](LICENSE) file for details.

© 2026 Highfield-London
