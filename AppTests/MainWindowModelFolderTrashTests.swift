import DocsortCore
import Foundation
import Testing

@testable import Docsort

/// Move Folder to Trash and Put Back on a subfolder's group row (decision `inbox-folder-menu`).
@MainActor
@Suite("MainWindowModel: subfolder trash and Put Back")
struct MainWindowModelFolderTrashTests {
  private let notenPath = "Musik Margit/Noten & Bücher"

  /// Web-Downloads holding the folder `Uni Westerholm` (two files and a hidden leftover) and, after it, one file of
  /// its own; Scanner holding one file.
  private struct Inbox {
    let environment: TestFolderEnvironment
    let folder: URL
    let fee: URL
    let registration: URL
    let invoice: URL
    let scan: URL

    init() throws {
      environment = try TestFolderEnvironment()
      folder = environment.webDownloads.appending(
        path: "Uni Westerholm", directoryHint: .isDirectory)
      fee = try writeInboxFile(
        named: "Rechnung_Collegegeld_1e-termijn.pdf", in: folder, date: october2033(7))
      registration = try writeInboxFile(
        named: "Anmeldung Kurs.pdf", in: folder, date: october2033(8))
      try Data().write(to: folder.appending(path: ".DS_Store"))
      invoice = try writeInboxFile(
        named: "Rechnung_NA-33-08812.pdf", in: environment.webDownloads, date: october2033(13))
      scan = try writeInboxFile(
        named: "2033-10-11_Optik Klarblick.pdf", in: environment.scanner, date: october2033(11))
    }
  }

  /// Files the registration into the archive and marks its row, as the filing panel does.
  private func fileRegistration(of inbox: Inbox, in model: MainWindowModel) async throws {
    let row = try #require(model.inboxes.row(listing: inbox.registration))
    let filed = try await model.filing.file(
      inbox.registration, into: inbox.environment.archive.appending(path: notenPath),
      archivePath: notenPath, named: inbox.registration.lastPathComponent, resolution: .refuse)
    model.inboxes.setMark(
      row.id,
      .filed(
        newURL: filed.movedURL, destinationPath: notenPath, date: filed.event.date,
        documentID: filed.event.documentID))
  }

  @Test(
    "Trashing a folder trashes it whole as one History entry; the group stays, marked, with its unhandled files struck through and filed ones checked off"
  )
  func trashFolder() async throws {
    let inbox = try Inbox()
    defer { inbox.environment.remove() }
    let (model, undoManager) = try await TestWindow.open(on: inbox.environment)
    try await fileRegistration(of: inbox, in: model)
    let feeRow = try #require(model.inboxes.row(listing: inbox.fee))
    let registrationRow = try #require(model.inboxes.row(listing: inbox.registration))
    let filedMark = registrationRow.mark
    let group = try #require(model.inboxes.group(at: inbox.folder))
    model.collapsedGroups.insert(group.url)
    #expect(model.canTrash(group))

    model.trash(group)
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder != nil }

    #expect(!FileManager.default.fileExists(atPath: inbox.folder.path(percentEncoded: false)))
    let trashedFolder = try #require(model.inboxes.group(at: inbox.folder)?.trashedFolder)
    let trashedFee = trashedFolder.trashedURL.appending(path: inbox.fee.lastPathComponent)
    #expect(FileManager.default.fileExists(atPath: trashedFee.path(percentEncoded: false)))
    let leftover = trashedFolder.trashedURL.appending(path: ".DS_Store")
    #expect(FileManager.default.fileExists(atPath: leftover.path(percentEncoded: false)))
    let events = await model.filing.events()
    #expect(events.count { if case .trashed = $0.action { true } else { false } } == 1)
    #expect(undoManager.canUndo)
    #expect(model.statusMessage != nil)

    // Rescans no longer list the folder; the group stays in place, collapsed as it was.
    model.inboxes.refresh()
    await model.inboxes.waitForScan()
    let keptGroup = try #require(model.inboxes.group(at: inbox.folder))
    #expect(keptGroup.trashedFolder == trashedFolder)
    #expect(Set(keptGroup.rows.map(\.id)) == [feeRow.id, registrationRow.id])
    #expect(model.inboxes.row(for: feeRow.id)?.mark?.isTrashed == true)
    #expect(model.inboxes.row(for: registrationRow.id)?.mark == filedMark)
    #expect(model.collapsedGroups.contains(group.url))
    #expect(!model.canTrash(keptGroup))
  }

  @Test("Trashing a folder holding the selection selects the first unhandled file after it")
  func trashFolderAdvancesSelection() async throws {
    let inbox = try Inbox()
    defer { inbox.environment.remove() }
    let (model, undoManager) = try await TestWindow.open(on: inbox.environment)
    let feeRow = try #require(model.inboxes.row(listing: inbox.fee))
    let invoiceRow = try #require(model.inboxes.row(listing: inbox.invoice))
    let group = try #require(model.inboxes.group(at: inbox.folder))
    model.select(feeRow.id)

    model.trash(group)
    try await waitUntil { model.sidebarSelection == .item(invoiceRow.id) }
    #expect(model.focusRequest?.target == .sidebar)

    // From the group's own row, too.
    let scanRow = try #require(model.inboxes.row(listing: inbox.scan))
    model.select(scanRow.id)
    undoManager.undo()
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder == nil }
    let restoredGroup = try #require(model.inboxes.group(at: inbox.folder))
    model.sidebarSelection = .group(restoredGroup.url)
    model.trash(restoredGroup)
    try await waitUntil { model.sidebarSelection == .item(invoiceRow.id) }
  }

  @Test("Trashing a folder while another file is selected keeps the selection")
  func trashFolderKeepsOutsideSelection() async throws {
    let inbox = try Inbox()
    defer { inbox.environment.remove() }
    let (model, _) = try await TestWindow.open(on: inbox.environment)
    let scanRow = try #require(model.inboxes.row(listing: inbox.scan))
    let group = try #require(model.inboxes.group(at: inbox.folder))
    model.select(scanRow.id)
    let focusBefore = model.focusRequest

    model.trash(group)
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder != nil }

    #expect(model.sidebarSelection == .item(scanRow.id))
    #expect(model.focusRequest == focusBefore)
  }

  @Test(
    "Undo puts the folder back with its files unmarked and selects the first of them; redo trashes it again"
  )
  func undoAndRedoFolderTrash() async throws {
    let inbox = try Inbox()
    defer { inbox.environment.remove() }
    let (model, undoManager) = try await TestWindow.open(on: inbox.environment)
    try await fileRegistration(of: inbox, in: model)
    let feeRow = try #require(model.inboxes.row(listing: inbox.fee))
    let registrationRow = try #require(model.inboxes.row(listing: inbox.registration))
    let filedMark = registrationRow.mark
    let group = try #require(model.inboxes.group(at: inbox.folder))

    model.trash(group)
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder != nil }
    undoManager.undo()
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder == nil }

    let leftover = inbox.folder.appending(path: ".DS_Store")
    #expect(FileManager.default.fileExists(atPath: leftover.path(percentEncoded: false)))
    #expect(model.inboxes.row(for: feeRow.id)?.mark == nil)
    #expect(model.inboxes.row(for: registrationRow.id)?.mark == filedMark)
    #expect(model.sidebarSelection == .item(feeRow.id))

    undoManager.redo()
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder != nil }
    #expect(model.inboxes.row(for: feeRow.id)?.mark?.isTrashed == true)
    #expect(!FileManager.default.fileExists(atPath: inbox.folder.path(percentEncoded: false)))
  }

  @Test(
    "Put Back, from the group or from a file trashed with it, restores the folder; undo trashes it again"
  )
  func putBackFolder() async throws {
    let inbox = try Inbox()
    defer { inbox.environment.remove() }
    let (model, undoManager) = try await TestWindow.open(on: inbox.environment)
    let feeRow = try #require(model.inboxes.row(listing: inbox.fee))
    let group = try #require(model.inboxes.group(at: inbox.folder))
    // Trashed through the service, as other tests mark rows, so that Put Back is the only action on the undo stack:
    // hosted tests run no events, so the undo manager would group two actions as one.
    let trashed = try await model.filing.trash(group.url)
    model.inboxes.markFolderTrashed(
      group.url, eventID: trashed.event.id, trashedURL: trashed.record.trashedURL,
      date: trashed.event.date)
    let trashedGroup = try #require(model.inboxes.group(at: inbox.folder))
    #expect(model.canPutBack(trashedGroup))

    model.putBack(trashedGroup)
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder == nil }
    #expect(FileManager.default.fileExists(atPath: inbox.fee.path(percentEncoded: false)))
    #expect(model.inboxes.row(for: feeRow.id)?.mark == nil)

    undoManager.undo()
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder != nil }
    let trashedFee = try #require(model.file(feeRow.id))
    #expect(trashedFee.returnToInboxAction == .putBack)
    #expect(model.canReturnToInbox(trashedFee))

    model.returnToInbox(trashedFee)
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder == nil }
    #expect(FileManager.default.fileExists(atPath: inbox.fee.path(percentEncoded: false)))
    #expect(model.inboxes.row(for: feeRow.id)?.mark == nil)
    #expect(model.alert == nil)
  }

  @Test(
    "A trashed folder back in its inbox from outside docsort is no longer marked trashed and can be trashed again"
  )
  func folderPutBackOutsideDocsort() async throws {
    let inbox = try Inbox()
    defer { inbox.environment.remove() }
    let (model, _) = try await TestWindow.open(on: inbox.environment)
    let feeRow = try #require(model.inboxes.row(listing: inbox.fee))
    let group = try #require(model.inboxes.group(at: inbox.folder))
    model.trash(group)
    try await waitUntil { model.inboxes.group(at: inbox.folder)?.trashedFolder != nil }
    let trashedFolder = try #require(model.inboxes.group(at: inbox.folder)?.trashedFolder)

    // A listing without the folder first: the watcher sends nothing when the inbox looks as before, as it would if the
    // folder came back within one quiet interval.
    model.inboxes.refresh()
    await model.inboxes.waitForScan()

    // As Put Back in Finder does.
    try FileManager.default.moveItem(at: trashedFolder.trashedURL, to: inbox.folder)

    try await waitUntil(timeout: .seconds(10)) {
      model.inboxes.group(at: inbox.folder)?.trashedFolder == nil
        && model.inboxes.row(for: feeRow.id)?.mark == nil
    }
    let returnedGroup = try #require(model.inboxes.group(at: inbox.folder))
    #expect(model.canTrash(returnedGroup))
  }
}

extension InboxLibrary {
  /// The row listing the inbox file at `url`, or `nil` when no section lists one there.
  fileprivate func row(listing url: URL) -> InboxRow? {
    let path = FileLocation.path(of: url)
    return orderedRows.first { FileLocation.path(of: $0.item.url) == path }
  }
}
