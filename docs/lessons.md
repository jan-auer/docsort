# Lessons

Realizations by agents that later work depends on, a few lines each. These are not the user's decisions
(`docs/decisions.md`): correct or delete an entry when it turns out wrong. Most findings belong in a code comment or a
commit body instead; add one here only when it spans files or would be costly to rediscover.

## core-apple-frameworks

The core package may import non-UI Apple frameworks (CoreServices for FSEvents now; PDFKit, Vision and Spotlight
metadata for suggestions later), never SwiftUI or AppKit. Settled by agents when the folder watcher needed
CoreServices, following `native-swift-app`.

## swiftui-focus-binding

Put `.focused(_:equals:)` on the view that is `.focusable()` itself, never on a container around it: SwiftUI then
focuses the container's first focusable descendant, and with keyboard navigation on, plain buttons are focusable. Found
in a click-to-focus bug in Folder contents (2026-11-09).

## one-hosted-test-run

Parallel `xcodebuild test` runs, and runs beside another running `Docsort.app`, share one `testmanagerd` and bundle ID
and hang before any test starts. `scripts/xctest.sh` and a hook enforce one run at a time.

## search-benchmark

Judge search speed only in Release with the opt-in benchmark over the generated ~25,000-folder archive
(`LargeArchiveCorpus.swift`):
`DOCSORT_SEARCH_BENCHMARK=1 swift test -c release -Xswiftc -enable-testing --filter DestinationSearchBenchmark`.
Debug runs FuzzyMatch unoptimised, 40–80× slower. Ranking changes must keep `DestinationRankingTests` passing. Numbers:
`docs/decision-log.md`, `search-performance`.
