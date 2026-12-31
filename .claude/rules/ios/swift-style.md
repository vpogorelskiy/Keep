---
paths:
  - "ios/**/*.swift"
  - "shared/**/*.swift"
  - "android/Sources/*FileStorage/**/*.swift"
  - "android/Sources/ReminderAlarms/**/*.swift"
  - "android/Sources/SpeechInput/**/*.swift"
  - "android/Tests/**/*.swift"
---

# Swift type layout and style

Applies to every class, struct, actor and enum you create or change, tests included. Rules marked
**(checked)** are verified by the edit hook and `bundle exec fastlane lint` on the lines you change.

## Main type body: sections in this order

| # | `// MARK: - …` | What goes there |
|---|---|---|
| — | (no MARK) | `typealias Deps = …` as the first line, when the type has a Deps protocol |
| 1 | `Public Variables` | Everything readable from outside the type: `public`, `internal` (the default), `private(set)` |
| 2 | `Constructors` | `init`s |
| 3 | `UI Structure` | SwiftUI views only: `body` and the child view properties it uses |
| 4 | `Public Methods` | `public` and `internal` methods |
| 5 | `Private Variables` | `private` / `fileprivate` properties. In views: view-state wrappers first (`@State`, `@Bindable`, `@Binding`, `@FocusState`), then dependencies (`@Injected`, `@Environment`, injected `let`s) |
| 6 | `Constants` | `private enum Constants` (see below) |

Leave out empty sections. `// MARK: - Name` with a dash, one blank line before and after. In a body that
has MARKs, no property sits above the first one **(checked)**.

## After the main body

1. One extension per protocol conformance, headed `// MARK: - ProtocolName`.
2. `// MARK: - Private Methods` + `private extension TypeName { … }` holding **every** private method,
   including view builders that take parameters. No `private func` in the main body **(checked)**.

## Deps protocols (ViewModels, use cases, factories, services)

- A type that uses **two or more** services gets a Deps protocol, declared in the same file directly
  above the type and named `<TypeName>Deps`. With one service, inject it directly.
- First line inside the type: `typealias Deps = <TypeName>Deps`, with the protocol's access level
  (`public typealias` when the protocol is public).
- `deps` is always the **first** init parameter: `init(deps: Deps, …)` **(checked)**, typed as `Deps`
  **(checked)**.
- `@Injected` only for Container keys defined in the same module; anything from another module comes
  through Deps, and Integration (`Container+<Feature>.swift`) supplies the concrete conformance.

## Constructors

An `init` with two or more parameters puts each parameter on its own line, aligned **(checked)**:

```swift
init(
    deps: Deps,
    accountId: String
)
```

Inits only store and bind values. Work that runs at launch goes behind `start()`, called in order from
`AppLaunchTasks.run()`.

## Constants and literals

- Magic numbers and strings go in a caseless `private enum Constants` at the end of the type body,
  one per type, always named exactly `Constants`.
- A closed set of string keys becomes a `String`, `CaseIterable` enum, not a `[String]` or literals.
- No user-facing strings or icon names in feature code: use `Strings.<Feature>.*` and
  `Icons.<Feature>.*`.

## State

ViewModels are `@MainActor @Observable final class`, with services through `init(deps:)` (ADR 0074; Tags is the
reference). Private state no view reads is `@ObservationIgnored`. The view
owns its ViewModel with `@State`.

A stream is a function returning `AsyncStream` (`tagUsageUpdates()`): the current value first, then each change. The
ViewModel reads it in an `async` method (`observe()`) that the view calls from `.task`. Several streams are several
`for await` loops, run side by side with `async let`. State another observable property decides is computed, not stored:
observation follows it into nested ViewModels, so nothing is forwarded.

What a view still has to show when it gets there (a tapped notification, a pending toast) is an observed property,
read with `.onChange(of:initial:)` and cleared once consumed. A one-time event goes through `EventBroadcast` and is
read in `.task`, only where the reader can't be covered or gone when it is sent.

No `Combine`, `CombineCompat` or `OpenCombine` import, `ObservableObject` or `@Published` in any package, tests
included, and no Combine API that needs no import (`onReceive`, `publisher(for:)`): read
`NotificationCenter.events(named:)` or `values(named:)` in `.task` **(checked)**.

## Comments and documentation

Comments say what the code cannot: the contract of a public declaration, and why an implementation
does something non-obvious. A comment that repeats the name or the next statement has negative value.
The model is the documentation of GRDB.swift and Factory: a short summary, details only where they
add, symbol links, and quiet implementation bodies.

### `///` documentation

**Where.**

- Required at the API boundary: every public type, protocol and function in the `*Api` packages, the
  Core packages (`CoreDomain`, `CoreUI`, `CoreUtilities`, `Analytics`, `Icons`, `Assets`) and
  `StorageApi`, and every public member whose meaning the name and type don't carry (units, invariants,
  nil meaning, ordering, side effects, what it throws). Feature-internal declarations get a doc only
  when the name doesn't carry the meaning either.
- The contract sits on the member it describes: a protocol requirement carries its own doc, the
  protocol's doc says what the protocol is. A doc on the type that explains one method is moved to
  that method.
- Exempt, covered by the documented type or group above them: enum cases with self-evident names;
  constants in a documented namespace whose name and value or type carry the meaning (`Icons.*`,
  `Strings.*`, `UITestIdentifiers.*`, design tokens); stored properties of a value type whose name and
  type carry the meaning; protocol conformance implementations and overrides (the doc sits on the
  protocol requirement); the `Deps` typealias.
- Left undocumented unless a caveat needs saying, in the `*Api` and Core packages too:
  - The properties of a `Deps` protocol: the protocol names its services.
  - Constructors. An `init` only stores and binds. The exception is a special one made for a specific
    consumer (a preview, a migration, one caller's variant), whose doc says who it is for.
  - Enum cases and properties whose names speak for themselves. A case or property gets a doc when
    it handles an edge case the name hides (a `nil` that means "deleted", an ordering, a unit).
  - Constants. Give them a name that says what they are (`titleSlideDistance`, not `travel`) instead of
    a comment. A constant gets a comment only for the reason behind its value, and a vague name is
    renamed, not explained.
  - Why a type is a protocol or what a test double is for (`// Protocol so tests can mock it`, `/// Mock
    implementation of …`): the structure is the project's convention, and the reader sees the mocks.

**Format.**

- The first line is the summary: one sentence fragment, capitalized, ending with a period, usually
  3–12 words, in the voice of the Swift API Design Guidelines. A function that does something
  `Returns…`, `Saves…`, `Deletes…`; a property or type says what it is: `A split transaction.`,
  `Whether the draft waits for interpretation.`. No "this method", "Protocol for", "Helpers that".
- Anything beyond the summary follows after an empty `///` line, in plain sentences of one idea each.
  Colons, semicolons and parenthetical asides chained into one sentence are split.
- Say it once, on the declaration it belongs to. Implementation details (SQL, storage layout, which
  class calls it) stay out of an `*Api` doc.
- `- Parameter x:`, `- Returns:` and `- Throws:` on a function when they say more than its signature:
  a unit, a `nil` meaning, the error type and when it is thrown. Skip them when the summary already says it.
- Symbols are linked with double backticks (``` ``Transaction`` ```, ``` ``transactionId(confirmingDraftId:)`` ```),
  so Quick Help and DocC follow them; a name that is not a symbol (a literal, a file) takes single backticks.
- A ```swift example only on an entry point whose use is not obvious from the signature.
- An ADR or `docs/contracts` file is linked by path where the decision explains the behavior.

**Template.**

```swift
/// Confirms a draft by saving it as a transaction.
///
/// The transaction is saved under the draft's id and the draft is deleted. Calling this again with
/// the same transaction updates it instead of creating a duplicate.
///
/// - Parameter transaction: The confirmed transaction. Its `id` is the draft's id, or the one
///   ``transactionId(confirmingDraftId:)`` returned.
/// - Throws: ``TransactionError`` when the transaction is invalid; a storage error otherwise.
func execute(transaction: Transaction) async throws
```

What the same doc looks like when it is not up to the bar:

```swift
/// Protocol for confirming a draft              // restates the declaration, no period
/// Turns a draft into a normal transaction: saves `transaction` (validated, synced) and deletes the
/// draft with the same id. Safe to repeat: ...   // no summary line, colons chained, no links, no Throws
```

**Checked** in non-test sources: a summary without a final period, a first sentence over 25 words,
details directly under the summary without an empty `///` line, and `/// ViewModel for …`,
`/// The ID of …`, `/// This class …`, `/// Protocol for …` and the like, which restate the declaration:
document the contract or leave the comment out.

### `//` comments

- Only for what code cannot say, one to three lines directly above what they explain: why a
  non-obvious decision was made, an invariant or trap, bug-fix context, a unit. Present tense, third
  person, plain sentences; the project writes, no agent reporting its steps.
- A body comment is for a caveat or non-obvious logic. If a reader who knows the types would reach the
  same understanding from the code, the comment is deleted.
- A `catch` is commented only for an edge case its log message doesn't say: why an error is ignored,
  why the user sees nothing, what state the failure leaves. A comment that repeats the log message
  ("Failed to load X: …") or says the error is logged is deleted.
- Never **(checked in non-test sources)**: step narration of the next statement (`// Create lookup
  dictionaries…`, `// Get category info`, `// Subsequent load: merge…`) — a narration line that hides a
  real why is rewritten as the why, not kept; conversational filler ("Note that", "we"); a comment
  narrating the task instead of the code.
- A group label inside a body (`// Amounts`) is either a `// MARK: - Name` or deleted **(checked)**; the
  `Localization/` files keep their plain group labels.
- Never commented-out code **(checked)**: a `//` line that is a dead `print(…)` or assignment.
  Delete it; git remembers.
- `// MARK: - Name` with a dash, always **(checked)**; no undashed variants.
- A branch the code treats as impossible is an `assertionFailure` or a `preconditionFailure`, not a
  comment saying "shouldn't happen" **(checked)**.

### Task ids and other references

- Code does not carry the history of how it was built. A `KEEP-<n>` in a `//` or `///` comment or a
  MARK is removed **(checked)**; the reason it explains is written in words, and git and the backlog keep the story.
- A **decision** is referenced by its ADR (`ADR 0067`, or the path `ios/doc/decisions/0067-….md` when
  the reader needs the file), a **format** by its `docs/contracts/` file. These stay: they are the
  lasting record, and each must resolve.
- The one place a task id stays is open work: `TODO(KEEP-<n>): what is missing`, naming a task that is
  not done. A TODO or FIXME without a task id is not allowed **(checked)**. The comment goes when the
  task is done.
- "Open question", "decided", "for now" next to a task id is a TODO in disguise: either it becomes
  `TODO(KEEP-<n>)`, or the decision is stated as fact in words.

## Example

```swift
@MainActor
protocol AccountDetailsViewModelDeps {
    var getAccountUseCase: GetAccountUseCase { get }
    var analytics: any AnalyticsService { get }
}

@MainActor
@Observable
final class AccountDetailsViewModel {
    typealias Deps = AccountDetailsViewModelDeps

    // MARK: - Public Variables

    private(set) var state: AccountDetailsViewState = .idle

    // MARK: - Constructors

    init(
        deps: Deps,
        accountId: String
    ) {
        self.deps = deps
        self.accountId = accountId
    }

    // MARK: - Public Methods

    func load() async { … }

    // MARK: - Private Variables

    private let deps: Deps
    private let accountId: String
}

// MARK: - Private Methods

private extension AccountDetailsViewModel {
    func handle(_ error: Error) { … }
}

struct AccountDetailsScreen: View {
    // MARK: - Constructors

    init(viewModel: AccountDetailsViewModel) {
        _viewModel = State(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        content.task { await viewModel.load() }
    }

    private var content: some View { … }

    // MARK: - Private Variables

    @State private var viewModel: AccountDetailsViewModel
    @State private var isEditing = false
    @Environment(\.analyticsService) private var analytics

    // MARK: - Constants

    private enum Constants {
        static let rowSpacing: CGFloat = 12
    }
}

// MARK: - Private Methods

private extension AccountDetailsScreen {
    func row(for item: AccountItem) -> some View { … }
}
```
