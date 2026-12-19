---
paths:
  - "UITests/**"
  - "App/Fixture/**"
---

- When to run UI tests: decision `targeted-ui-tests`. The command: `docs/testing.md`, "UI tests".
- Send keystrokes to a window element (`mainWindow.typeKey(…)`), never to the `XCUIApplication`: on macOS 27 that
  aborts the test runner.
- Keep `Docsort.xctestplan` free of screenshots and attachments.
- More of what XCUITest sees of this app, and what to do when a run hangs: `docs/testing.md`.
