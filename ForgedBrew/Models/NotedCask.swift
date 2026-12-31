import Foundation

// A lightweight view-model row for NotesView: one cask that has a saved note.
// nonisolated so it can cross actor boundaries (DB read -> @MainActor view)
// under the project's SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor setting.
nonisolated struct NotedCask: Identifiable, Sendable, Hashable {
    let token: String
    let displayName: String
    let note: String
    // True when the note belongs to a formula, so the list opens the right
    // detail page.
    var isFormula: Bool = false

    var id: String { token }
}
