---
paths:
  - "UITests/**"
  - "App/Fixture/**"
---

- Run one focused UI test, once, at the end: `scripts/xctest.sh -only-testing:DocsortUITests/<Class>/<test>`.
- Send keystrokes to a window element (`mainWindow.typeKey(…)`), never to the `XCUIApplication`: on macOS 27 that
  aborts the test runner.
- Keep `Docsort.xctestplan` free of screenshots and attachments.
- More of what XCUITest sees of this app, and what to do when a run hangs: `docs/testing.md`.
