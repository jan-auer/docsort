# Testing and looking at the app

Read this before running the app or reading its logs, before writing or running UI tests, when a hosted test run
hangs, or before rendering a SwiftUI preview. The everyday check commands are in CLAUDE.md.

## Reading the app's logs

Use `/usr/bin/log` (in zsh, `log` is a builtin). `.info` messages need `--level info` with `log stream` and `--info`
with `log show`: `/usr/bin/log stream --level info --predicate 'subsystem == "org.jauer.Docsort"'`.

## Unit tests

- Each behaviour is tested once, at the lowest level that can see it; tests assert outcomes, not wording or internals
  (decision `test-intent`).
- Hosted tests can't check SwiftUI focus or key handling: the test host app is never active. Those need one targeted
  UI test.

## UI tests

When to run them is decision `targeted-ui-tests`. The command, for one test:

```
scripts/xctest.sh -only-testing:DocsortUITests/<Class>/<test>
```

- They need a logged-in, unlocked GUI session and take over keyboard and screen. If a run asks for a password to
  allow UI automation, the user can run `sudo automationmodetool enable-automationmode-without-authentication` once.
- Every UI test launches the app with `-docsort-ui-test-fixture` (or `-docsort-picker-test-host` for the picker
  alone), so it never touches the user's data (`App/Fixture/UITestFixture.swift`).
- `Docsort.xctestplan` keeps no screenshots or attachments (`uiTestingScreenshotsLifetime: keepNever`). Keep it so
  (decision `agent-tooling`).

What the app looks like to XCUITest on macOS 27:
- Send keystrokes to a window element (`mainWindow.typeKey(…)`), never to the `XCUIApplication`: a key event on the
  application element aborts the test runner.
- A static text carries its text as its `value`; its `label` is empty. Buttons carry theirs as `label`.
- The main window's title includes its subtitle (the inbox) after the file name.
- A plain element with `.accessibilityElement(children: .ignore)` loses its `.accessibilityValue`; give it a trait
  (the sidebar row uses `.isStaticText`) to keep it.
- Files Foundation creates get decomposed names ("ä" arrives as "a" + U+0308): match names in both normalization forms.
- XCUITest polls about once a second: check a short-lived element (the two-second filing hint) with one query on
  identifier and text together.
- When a test fails on focus, log `window.firstResponder` changes (KVO, with the call stack) and the focus values with
  `Logger`, and read them with `log show`. Writing a SwiftUI `@FocusState` value for a view that isn't focusable right
  now resigns whatever is first responder.

## When a hosted test run hangs

`scripts/xctest.sh` runs one hosted test run per Mac at a time. A run that hangs before any test starts has one of two
causes, and neither fixes itself, so don't retry in a loop:
- Another `Docsort.app` is running (`ps -axo pid,command | grep Docsort.app/Contents/MacOS`). A preview host started
  by Xcode is quit by closing its workspace (`XcodeCloseWorkspace`).
- The screen is locked (`ioreg -n Root -d1 -a | grep -A1 CGSSessionScreenIsLocked`).

While hosted tests can't run, a launch check still works: run
`timeout 20 .build/xcode/Build/Products/Debug/Docsort.app/Contents/MacOS/Docsort -docsort-ui-test-fixture` and read
`/usr/bin/log show --start "<time>" --info --predicate 'subsystem == "org.jauer.Docsort"'` (folders resolved, inboxes
scanned, archive indexed). Say which tests ran and which are written but unrun.

## Looking at a view: SwiftUI previews

Xcode's MCP server (`xcrun mcpbridge`, registered in `.mcp.json`) is used only for `RenderPreview`, to see a
`#Preview` as a PNG without launching the app, and for `DocumentationSearch`, plus the workspace tools below and
read-only ones such as `XcodeRefreshCodeIssuesInFile`. Its build, run and test tools are switched off in
`.claude/settings.json` (a build started seconds after a file change can miss it and still report success), and so
are its device, debugger and project-editing tools.

1. `XcodeOpenWorkspace` with the absolute path of this worktree's `Docsort.xcodeproj`; it returns a
   `workspaceIdentifier`. Never open another worktree's project.
2. Pass that identifier to every tool (the advertised `tabIdentifier` is rejected).
3. Give `RenderPreview` navigator-relative paths (`App/MainWindowView.swift`).
4. When done, `XcodeCloseWorkspace`: rendering a preview launches the real `Docsort.app` from Xcode's DerivedData and
   leaves it running, which makes hosted test runs hang.
5. Snapshots are static: asynchronously loaded content (PDF pages, Quick Look) doesn't appear.

Xcode asks the user to allow each agent and folder the first time, for 24 hours. The user can grant the whole
repository with `sudo xcrun mcp-server allow-folder <repository> --always`.
