# Decisions

The user's decisions: what they said or approved, one `## <slug>` each, as the rule and a short reason, dated, in
their words where possible. Every session follows them. Only the user's decisions go here; agents' findings go in
`docs/lessons.md`, code comments or commit bodies. How a choice was reached (benchmarks, rejected alternatives,
incidents) is in `docs/decision-log.md` under the same slug.

## agent-process

How agents work in this project (2026-12-19, replacing the coordinator workflow of November). In the user's words:
"one managing session (the hub) that i can keep talking to, that surfaces everything that i need to know, that decides
by itself when to split work up and how to coordinate, and that makes sure that everything is checked and reviewed
(most important items by me). everything else is ceremony that we probably don't need, unless it helps ensure quality
/ safety." And: "it's important that what I say sticks vs what the agents hallucinate is transient." Agents' choices
and realizations go into code comments or brief commit bodies; only vital ones get a place of their own
(`docs/lessons.md`). Landing a checked branch should take about 30 seconds, not minutes. Rules that must always hold
(one test run at a time, formatting, no screen capture) are enforced by scripts and hooks rather than instructions.
`landings.md` was dropped; merge commits carry what landed. The long-running conversation only coordinates:
"because it will loose context over time, i don't want it to do the research itself, or even work out details, but
just coordinate." Its instructions live in the output style `.claude/output-styles/coordinator.md`, which only that
conversation loads; everything else (sessions it starts, subagents) does the work by CLAUDE.md, "How we work". Named
roles in CLAUDE.md were dropped as not recommended practice. Who does what (2026-12-19): "coordinator always hands
off. the worker should decide whether it needs further subagents or does work by itself. small stuff, it should do
itself. coordinator never does anything except kick off stuff."

## worker-branches

A worker's branch can stay local; it need not go to GitHub. If it was pushed, it is deleted on origin once the work
is landed, as when GitHub merges a pull request. In the user's words (2026-12-19): "i guess a branch from a worker
doesn't even need to go to github, but yeah when we're done, the remote branch should be deleted. just like when we
merge on github."

## recording-decisions

A decision the user makes in a worker's session is recorded by that worker on its branch and lands with the work. One
made in the coordinator conversation goes to the worker it belongs to, which records it. If no worker fits, the
coordinator may, as an exception to `agent-process`, commit it to master itself or have a subagent do it. In the user's
words (2026-12-20): "i guess edge case we can commit to master from coordinator too, as exception. or spawn a subagent
for that little bit. more important that my decision makes it in"

## main-checkout-after-landing

After landing, the coordinator brings the main checkout up to date with the landed `master` (a fast-forward), as an
exception to `agent-process`. In the user's words (2026-12-20): "coordinator should be allowed to update main checkout
after landing".

## review-findings

Non-blocking review findings a worker reports reach the user; the coordinator passes them on. Workers need not list
every finding, and unreported ones are dropped. A finding goes into `docs/backlog.md` only when the user calls it out;
the rest is dropped with the session, and none goes into `docs/decisions.md`. In the user's words (2026-12-20): "i'd say
all non-blocking findings should be surfaced to me. only when i call something out it should go into the backlog, rest
should be discarded with the session". And: "i don't think we need to tell them. either they have findings they wanna
communicate, then they'll do. if not, they will not surface, so we'll ignore them, fine with me too. as long as they
aren't writing them to decisions"

## backlog

`docs/backlog.md` stays: it is where the user stashes ideas that still need hashing out, for later. Items that are
no longer relevant are removed. In the user's words (2026-12-19): "i'd say we can clear out most of the backlog but
keeping a backlog is not a bad idea. i often have ideas that need more iteration to hash out and then i stash them for
later. having a backlog is good. but there's plenty of stuff in there that might no longer be relevant, so those
things i'd get rid of."

## native-swift-app

docsort-ui is a native macOS app in Swift/SwiftUI (AppKit where SwiftUI falls short), macOS-only. Reason: only a
native app can embed Quick Look (any file type) and PDFKit in the window, and reach PDF text, Vision OCR and
Spotlight metadata for later suggestions. Successor to `~/Coding/docsort-cli` (Rust TUI): its feature set is the
baseline, its exact keyboard shortcuts are not. Rejected alternative: in the log.

## config-in-settings

Inbox folders and the archive root are configured only in the app's Settings and stored in app preferences. No
`.docsort.toml` is read, not even as a first-launch import. Reason: user's choice; the app and the CLI do not
need to share configuration.

## fuzzy-matching-library

Destination search uses ordo-one/FuzzyMatch 1.4.0 (Smith-Waterman mode) behind our wrapper: query trimming, bonuses
for whole and last path segments, a recent-destinations boost and an ue/ae/oe/ss → ü/ä/ö/ß fallback. Revisit with
nucleo through a Rust static library if ranking falls short in daily use. Reason: matching quality is the CLI's
best-liked feature, and a mature library does it better than our own matcher would; the benchmark is in the log.

## search-performance

Destination search must stay fast on large archives (how to measure: `docs/lessons.md`). Search stays synchronous on
the main actor; async search was declined for now (user's choice, 2026-11-10).

## inbox-and-history-behaviour

- Inbox files are listed oldest first, unlike the CLI.
- Filed files stay where they are in the list, checked off, so the list never shuffles. There is no "Filed" section.
- A filing history persists across restarts: every move records original path and name, destination, new name and
  time. A History view lists all filed files in chronological order.
- A filed file can still be renamed, and "revert name" restores the name it had before filing.
Reason: user's choice in the first mockup review; files moving around in the sidebar is disorienting, and the
history makes filing auditable.

## date-shortcuts-deferred

No shortcuts that insert a date into the name field for now. Today's date is rarely the document's date; revisit
together with inferring the document date from its content. Reason: user's feedback in design round 2.

## archive-refresh

The archive index is rebuilt when the app becomes active, on ⌘R and with the picker's ↻ button. The archive is not
watched; the inboxes are. Reason: user's choice (2026-11-10); watching the archive is more complex than it's worth.

## layering

The core exposes small, clean service interfaces, each owning one concern (filing with its perform/record/save
orchestration, inbox listing with live updates, destination lookup and search, previews and caching). The UI only
calls those services; views and view models hold no file-system, history or orchestration logic. New code keeps
UI-free services in their own files so they can move into the core. Reason: the user found orchestration landing in
the UI layer and asked for clean separation, but wanted a usable app first. Its status and steps:
`docs/architecture.md`, "The cleanup, in order".

## test-intent

Tests assert intentional behaviour and edge cases whose breakage would be a real bug, never implementation details
(internal ordering, log text, exact UI wording, call counts on fakes where only the outcome matters, layout numbers).
Each behaviour is tested once, at the lowest level that can see it: core logic in the package, model reactions in
`DocsortTests`, and only what needs the real UI (key routing, focus, menu wiring) in `DocsortUITests`. Status and
alert texts are free text: tests assert the facts (destination, name, Undo offered), not the sentence. When it's
unclear whether a behaviour is intentional, ask the user. Reason: the user wants tests that guard behaviour without
test-code bloat (2026-11-10).

## targeted-ui-tests

UI tests run only as a single focused test that validates a fix a unit test has already confirmed (command: `docs/testing.md`),
once, as the last step after the other checks pass, not while iterating. Reason: the user found UI-test runs wasteful
and slow (2026-11-08, 2026-11-10).

## filing-panel-redesign

The filing panel, as the user chose it on 2026-11-08 (the studies and the rejected concepts are in the log):
- Destination search, soft scope: every search covers the whole archive; matches under the current folder come
  first ("In <folder>"), then "Elsewhere". When nothing in the folder matches, the first Elsewhere match is
  highlighted and "New Folder" is offered. No scope pill or chip in the field.
- Look: system text styles, consistent spacing, one row style, areas separated by contrast.
- Structure: an edge-to-edge folder list, a resizable folder-contents area, the full destination path shown once
  (the destination line), the New Folder button with the folder list, not at the bottom.
- The panel is a main-content pane, not an `.inspector`.

## commit-signing

Sessions commit unsigned on their own branches (`git -c commit.gpgsign=false commit`). The coordinator's merge
commits and records on master are signed when 1Password allows; if it refuses, the coordinator may merge unsigned
rather than block. Reason: 1Password re-locks often and blocked sessions repeatedly (user's choice, 2026-11-08;
"the hub" reworded to the coordinator with the user's approval, 2026-12-19).

## screenshots-stay-private

No session copies names, paths or text from the user's own screenshots into briefs, messages or docs; it describes
what a screenshot shows in generic terms. Reason: a real folder name relayed from a screenshot once leaked into code,
tests and a commit message. (Widened from "the hub" to every session with the user's approval,
2026-12-19.)

## history-save-failure

One `FilingService` actor owns perform → record → save for every move and trash. If saving the filing history fails
after an operation, the change stays and a persistent warning offers Try Again; saves are retried before later
operations and at quit (with "Quit Anyway / Cancel" if it still fails). An unreadable history at launch is never
overwritten: moving and trashing are disabled until the user starts a new history (the old file is renamed aside).
Reason: the user considers this an edge case and chose the simple option.

## inbox-folder-menu

A subfolder's group row in the inbox sidebar has a context menu: Open in Finder, Reveal in Finder, Copy Path and
Move Folder to Trash (Put Back once trashed). Trashing a folder behaves like trashing a file: no confirmation, even
with unfiled files inside, because it is undoable (⌘Z, History, Put Back); the whole folder goes as it is on disk;
the group row stays in place, marked trashed, its unfiled files struck through, its filed rows still checked off;
History records one entry for the folder; the selection moves to the first unhandled file after the folder when it
was inside the folder or on its row, and stays put otherwise. Folders are trashed only on request, never because
they became empty. Inbox section headers get no menu. Reason: user's choice (2026-12-19), mirroring single files.

## app-sandbox

The app keeps the App Sandbox on. It has read-write access to user-selected files and stores a security-scoped
bookmark for each folder picked in Settings (archive root, each inbox), resolved once at launch. Reason: the app
can only touch folders the user granted, which guards an app that moves and trashes documents. This depends on one
condition the user set, verified in the sandboxed app on 2026-11-07: a bookmark to a folder gives read-write access
to its whole subtree. If it ever turns out false, turn the sandbox off. Apps built by `xcodebuild test` get extra
test-only read access to `/`, so sandbox read checks must use an app from a plain build. Folders reached through
symlinks outside a granted tree (for example an inbox `_Neu/Gemeinsam` that links to a shared folder elsewhere) are
not covered and need their own grant.

## agent-tooling

Nothing may capture the screen or audio: no computer use, no `screencapture`, no ScreenCaptureKit, no screenshots in
UI tests. Each makes macOS ask the user for Screen & System Audio Recording, which the user does not want to grant.
Visual checks use Xcode's `RenderPreview`; when only a look at the running app will do, ask the user. No third-party
automation tools (Peekaboo, MobileBuildMCP); built-in tools (`xcodebuild`, `swift test`, XCUITest, `log`) do the
work. Reason: user's choice after a tooling survey in the first session. How the Xcode MCP server is used: `docs/testing.md`.

## no-real-data-in-repo

Test fixtures, mockups and examples never contain names, dates or details from the user's real archive. Write them
from scratch in the archive's style; never derive them from real names by swapping parts out. The real tree may serve
as a private, uncommitted benchmark. Anything that may contain sample data gets an independent privacy review before
it is published as an artifact or landed; the author's own check is not enough. Briefs must not invite drawing
sample names from the real archive. How to write sample data so it stays clean:
- A fresh subagent writes it from an abstract spec: the shapes and situations needed, no concrete names, dates or
  examples. It never reads the real archive, the old sample data, or notes from sessions that have seen the archive.
  A session whose context holds real data drifts back to it even when it means to invent.
- The fictional household has a different life situation from the user's.
- Its dates sit in clearly different years (2031–2039). The real archive has files on most days of recent
  years, so invented recent dates collide with real documents of the same kind.
Reason: the user asked for made-up names, and reviews caught leaks repeatedly (see the log).

## search-scoped-ranking

The destination search ranks closer folders first by default: at comparable match quality, a folder fewer levels
below the current scope wins, even over a deeper folder whose name matches exactly (the user types a common prefix,
not scattered letters). The archive root is a scope like any other. It is a setting, so the user can switch to
"exact name first" later. Reason: user's choice in the core review.

## no-glass-in-panel-content

The filing panel's controls (search field, name field, lists) stay standard, without Liquid Glass. Liquid Glass belongs
to the navigation layer (toolbar, sidebars, inspectors) floating over content; the panel is content on an opaque
background, so glass there adds nothing and reads as an imitation. Reason: the user's choice after trying a glass
search field on screen (2026-11-09; see the log).

## trashed-file-preview

Selecting a file docsort moved to the Trash previews it where it now lies in the Trash, as a filed file previews from
its new folder; Open and Reveal in Finder act on it there too. So do Quick Look (Space) and the row's context menu
(Open, Reveal in Finder, Copy Path): "Yes, include them". Reason: the user's choice (2026-12-20) after the preview
said such a file "was moved or deleted outside docsort", which was not the case.
