import DocsortCore
import Foundation
import Testing

@testable import Docsort

@MainActor
@Suite("HistoryModel")
struct HistoryModelTests {
  private let notenPath = "Musik Margit/Noten & Bücher"

  /// A Gregorian calendar in UTC, so days don't depend on the machine's time zone.
  private var utcCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }

  /// `day` October 2033 at `hour`:00 UTC.
  private func dateInOctober2033(_ day: Int, hour: Int) -> Date {
    utcCalendar.date(from: DateComponents(year: 2033, month: 10, day: day, hour: hour))!
  }

  /// An entry filed at `date` from Web-Downloads, named `originalName` before and `newName` after.
  private func entry(
    _ date: Date, _ originalName: String, _ newName: String, destination: String,
    place: HistoryEntryPlace = .current
  ) -> HistoryEntry {
    HistoryEntry(
      id: UUID(), documentID: UUID(), date: date, kind: .filed, originalName: originalName,
      inboxName: "Web-Downloads", newName: newName, destination: destination,
      url: URL(filePath: "/Archiv/\(destination)/\(newName)"), place: place)
  }

  // MARK: Grouping and search

  @Test("Entries are grouped by day, oldest day and oldest entry first")
  func groupsByDay() {
    let entries = [
      entry(
        dateInOctober2033(13, hour: 9), "Rechnung_NA-33-08812.pdf",
        "2033-10-13 Notenhaus Allegretto.pdf", destination: notenPath),
      entry(
        dateInOctober2033(13, hour: 17), "2033-10-11_Optik Klarblick.pdf",
        "2033-10-11 Optik Klarblick Rechnung.pdf",
        destination: "Gesundheit/Konrad/Augenarzt & Brillen"),
      entry(
        dateInOctober2033(20, hour: 8), "2033-10-20 Verlängerung Jahreskarte Konrad.pdf",
        "2033-10-20 Verlängerung Jahreskarte Konrad.pdf",
        destination: "Mobilität/Jahreskarte Regio Plus"),
    ]

    let days = HistoryModel.days(grouping: entries, in: utcCalendar)

    #expect(days.map(\.id) == [dateInOctober2033(13, hour: 0), dateInOctober2033(20, hour: 0)])
    #expect(
      days.map { $0.entries.map(\.id) } == [[entries[0].id, entries[1].id], [entries[2].id]])
  }

  @Test("Day titles name today and yesterday")
  func dayTitles() {
    let now = dateInOctober2033(20, hour: 12)
    let today = HistoryDay(id: dateInOctober2033(20, hour: 0), entries: [])
    let yesterday = HistoryDay(id: dateInOctober2033(19, hour: 0), entries: [])
    let earlier = HistoryDay(id: dateInOctober2033(13, hour: 0), entries: [])

    #expect(today.title(now: now, calendar: utcCalendar).hasPrefix("Today · "))
    #expect(yesterday.title(now: now, calendar: utcCalendar).hasPrefix("Yesterday · "))
    let earlierTitle = earlier.title(now: now, calendar: utcCalendar)
    #expect(!earlierTitle.hasPrefix("Today") && !earlierTitle.hasPrefix("Yesterday"))
    #expect(earlierTitle.contains("2033"))
  }

  @Test("The search matches every word in any column, ignoring case and diacritics")
  func searchMatchesAllWords() {
    let allegretto = entry(
      dateInOctober2033(13, hour: 9), "Rechnung_NA-33-08812.pdf",
      "2033-10-13 Notenhaus Allegretto.pdf",
      destination: notenPath)
    let jahreskarte = entry(
      dateInOctober2033(20, hour: 8), "2033-10-20 Verlängerung Jahreskarte Konrad.pdf",
      "2033-10-20 Verlängerung Jahreskarte Konrad.pdf",
      destination: "Mobilität/Jahreskarte Regio Plus",
      place: .undone(dateInOctober2033(20, hour: 9)))
    let entries = [allegretto, jahreskarte]

    #expect(HistoryModel.entries(entries, matching: "") == entries)
    #expect(HistoryModel.entries(entries, matching: "verlangerung MOBILITAT") == [jahreskarte])
    #expect(HistoryModel.entries(entries, matching: "noten web-downloads") == [allegretto])
    #expect(HistoryModel.entries(entries, matching: "undone") == [jahreskarte])
    #expect(HistoryModel.entries(entries, matching: "noten konrad").isEmpty)
  }

  // MARK: Entries from the history

  @Test("Events become entries with their kind, inbox, destination and place")
  func entriesFromEvents() throws {
    let archive = URL(filePath: "/Volumes/Daten/Archiv", directoryHint: .isDirectory)
    let inbox = archive.appending(path: "_Neu/Web-Downloads", directoryHint: .isDirectory)
    let noten = archive.appending(path: notenPath, directoryHint: .isDirectory)
    let invoice = inbox.appending(path: "Rechnung_NA-33-08812.pdf")
    let filedInvoice = noten.appending(path: "Rechnung_NA-33-08812.pdf")
    let renamedInvoice = noten.appending(path: "2033-10-13 Notenhaus Allegretto.pdf")
    let pass = inbox.appending(path: "2033-10-20 Verlängerung Jahreskarte Konrad.pdf")
    let trashedPass = URL(filePath: "/Volumes/Daten/.Trashes/501/\(pass.lastPathComponent)")
    let identity = FileIdentity(volumeUUID: nil, fileID: 1)
    var history = FilingHistory()
    let filed = history.recordMove(
      MoveRecord(
        originalURL: invoice, destinationURL: filedInvoice, createdFolders: [], replaced: nil,
        movedItem: identity), at: dateInOctober2033(13, hour: 9))
    let renamed = history.recordMove(
      MoveRecord(
        originalURL: filedInvoice, destinationURL: renamedInvoice, createdFolders: [],
        replaced: nil, movedItem: identity), at: dateInOctober2033(13, hour: 10))
    let movedBack = history.recordMove(
      MoveRecord(
        originalURL: renamedInvoice, destinationURL: invoice, createdFolders: [], replaced: nil,
        movedItem: identity), at: dateInOctober2033(13, hour: 11))
    let trashed = history.recordTrash(
      TrashRecord(originalURL: pass, trashedURL: trashedPass, trashedItem: identity),
      at: dateInOctober2033(20, hour: 8))
    try history.recordUndo(
      of: trashed.id, restoredTo: RestoredItem(url: pass, identity: identity),
      at: dateInOctober2033(20, hour: 9))
    let folders = HistoryFolders(
      archiveRoot: archive, inboxes: [HistoryFolders.Inbox(label: "Web-Downloads", url: inbox)])

    let entries = HistoryListing.entries(from: history.events, folders: folders) { _ in true }

    #expect(entries.map(\.id) == [filed.id, renamed.id, movedBack.id, trashed.id])
    #expect(entries.map(\.documentID) == [filed, renamed, movedBack, trashed].map(\.documentID))
    #expect(entries.map(\.kind) == [.filed, .renamed, .movedBack, .trashed])
    #expect(entries.map(\.inboxName) == Array(repeating: "Web-Downloads", count: 4))
    #expect(
      entries.map(\.destination) == [
        notenPath, notenPath, "Web-Downloads (moved back from \(notenPath))", "Trash",
      ])
    #expect(
      entries.map(\.newName) == [
        "Rechnung_NA-33-08812.pdf", "2033-10-13 Notenhaus Allegretto.pdf",
        "Rechnung_NA-33-08812.pdf", nil,
      ])
    #expect(
      entries.map(\.place) == [
        .movedOrDeleted, .movedOrDeleted, .current, .undone(dateInOctober2033(20, hour: 9)),
      ])

    let missing = HistoryListing.entries(from: [movedBack], folders: folders) { _ in false }
    #expect(missing.map(\.place) == [.movedOrDeleted])
  }

  // MARK: Actions

  /// A History over a `TestWindow` on `environment`.
  private func historyModel(on environment: TestFolderEnvironment) async throws -> HistoryModel {
    HistoryModel(
      mainWindow: try await TestWindow.open(on: environment).model, calendar: utcCalendar)
  }

  private func exists(_ url: URL) -> Bool {
    FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
  }

  @Test("Move Back and Put Back are offered where allowed and unmark the main window's rows")
  func moveBackAndPutBack() async throws {
    let environment = try TestFolderEnvironment()
    defer { environment.remove() }
    let invoice = try writeInboxFile(
      named: "Rechnung_NA-33-08812.pdf", in: environment.webDownloads, date: october2033(13))
    let scan = try writeInboxFile(
      named: "2033-10-11_Optik Klarblick.pdf", in: environment.scanner, date: october2033(11))
    let history = try await historyModel(on: environment)
    let inboxes = history.mainWindow.inboxes
    let invoiceRow = try #require(
      inboxes.orderedRows.first { $0.item.name == invoice.lastPathComponent })
    let scanRow = try #require(inboxes.orderedRows.first { $0.item.name == scan.lastPathComponent })
    let filing = history.mainWindow.filing
    let filed = try await filing.file(
      invoice, into: environment.archive.appending(path: notenPath), archivePath: notenPath,
      named: "2033-10-13 Notenhaus Allegretto.pdf", resolution: .refuse)
    inboxes.setMark(
      invoiceRow.id,
      .filed(
        newURL: filed.movedURL, destinationPath: notenPath, date: filed.event.date,
        documentID: filed.event.documentID))
    let trashed = try await filing.trash(scan)
    inboxes.setMark(
      scanRow.id, .trashed(trashedURL: trashed.record.trashedURL, date: trashed.event.date))

    await history.refresh()

    let filedEntry = try #require(history.entries.first)
    let trashedEntry = try #require(history.entries.last)
    #expect(history.entries.map(\.kind) == [.filed, .trashed])
    #expect(history.selection == trashedEntry.id)
    #expect(history.countText == "2 entries")
    #expect(filedEntry.inboxName == "Web-Downloads")
    #expect(filedEntry.destination == notenPath)
    #expect(history.canOpen(filedEntry))
    #expect(history.returnAction(for: filedEntry) == .moveBack)
    #expect(history.canReturnToInbox(filedEntry))
    #expect(history.inboxRowID(for: filedEntry) == invoiceRow.id)
    #expect(history.returnAction(for: trashedEntry) == .putBack)
    #expect(history.inboxRowID(for: trashedEntry) == scanRow.id)

    await history.returnToInbox(filedEntry)

    #expect(inboxes.row(for: invoiceRow.id)?.mark == nil)
    #expect(history.entries.map(\.kind) == [.filed, .trashed, .movedBack])
    let movedBackEntry = try #require(history.entries.last)
    #expect(history.selection == movedBackEntry.id)
    #expect(movedBackEntry.isCurrent)
    #expect(history.returnAction(for: movedBackEntry) == nil)
    let supersededEntry = try #require(history.entries.first)
    #expect(supersededEntry.place == .movedOrDeleted)
    #expect(!history.canOpen(supersededEntry))
    #expect(history.returnAction(for: supersededEntry) == nil)

    let currentTrashedEntry = try #require(history.entries.first { $0.id == trashedEntry.id })
    await history.returnToInbox(currentTrashedEntry)

    #expect(inboxes.row(for: scanRow.id)?.mark == nil)
    let undoneEntry = try #require(history.entries.first { $0.id == trashedEntry.id })
    guard case .undone = undoneEntry.place else {
      Issue.record("The trashed entry should be undone, is \(undoneEntry.place)")
      return
    }
    #expect(history.returnAction(for: undoneEntry) == nil)
    #expect(history.alert == nil)
  }

  @Test("Move Back from a stale entry refuses when a Replace took the filed file's place")
  func moveBackRefusesReplacedFile() async throws {
    let environment = try TestFolderEnvironment()
    defer { environment.remove() }
    let filedName = "2033-10-13 Notenhaus Allegretto.pdf"
    let invoice = try writeInboxFile(
      named: "Rechnung_NA-33-08812.pdf", in: environment.webDownloads, date: october2033(13))
    let scan = try writeInboxFile(
      named: "2033-10-13_Notenhaus.pdf", in: environment.scanner, date: october2033(13))
    let history = try await historyModel(on: environment)
    let inboxes = history.mainWindow.inboxes
    let invoiceRow = try #require(
      inboxes.orderedRows.first { $0.item.name == invoice.lastPathComponent })
    let scanRow = try #require(inboxes.orderedRows.first { $0.item.name == scan.lastPathComponent })
    let filing = history.mainWindow.filing
    let noten = environment.archive.appending(path: notenPath)
    let filed = try await filing.file(
      invoice, into: noten, archivePath: notenPath, named: filedName, resolution: .refuse)
    inboxes.setMark(
      invoiceRow.id,
      .filed(
        newURL: filed.movedURL, destinationPath: notenPath, date: filed.event.date,
        documentID: filed.event.documentID))
    await history.refresh()
    let staleEntry = try #require(history.entries.first)
    #expect(history.inboxRowID(for: staleEntry) == invoiceRow.id)

    // The main window files the scan under the same name with Replace; the History is not read again.
    let replacing = try await filing.file(
      scan, into: noten, archivePath: notenPath, named: filedName, resolution: .replace)
    let replacedEvent = try #require(replacing.replacedEvent)
    guard case .trashed(let replacedRecord) = replacedEvent.action else {
      Issue.record("The Replace should trash the filed file, did \(replacedEvent.action)")
      return
    }
    inboxes.setMark(
      invoiceRow.id, .trashed(trashedURL: replacedRecord.trashedURL, date: replacedEvent.date))
    inboxes.setMark(
      scanRow.id,
      .filed(
        newURL: replacing.movedURL, destinationPath: notenPath, date: replacing.event.date,
        documentID: replacing.event.documentID))

    #expect(staleEntry.url == replacing.movedURL)
    #expect(history.inboxRowID(for: staleEntry) == nil)

    await history.returnToInbox(staleEntry)

    #expect(
      history.alert?.message
        == FilingMessages.text(for: .fileChangedSinceFiling(replacing.movedURL)))
    #expect(inboxes.row(for: scanRow.id)?.mark?.filedDocumentID == replacing.event.documentID)
    #expect(history.returnAction(for: try #require(history.entries.first)) == nil)
  }

  @Test("The inbox row of a trashed or moved-back entry is found by any spelling of its location")
  func inboxRowFoundBySpellingOfLocation() async throws {
    let environment = try TestFolderEnvironment()
    defer { environment.remove() }
    let package = environment.webDownloads.appending(
      path: "Scan.bundle", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
    let sheet = try writeInboxFile(
      named: "2033-10-11_Optik Klarblick.pdf", in: environment.webDownloads, date: october2033(11))
    let history = try await historyModel(on: environment)
    let rows = history.mainWindow.inboxes.orderedRows
    let packageRow = try #require(rows.first { $0.item.name == "Scan.bundle" })
    let sheetRow = try #require(rows.first { $0.item.name == sheet.lastPathComponent })
    #expect(packageRow.item.url.hasDirectoryPath)
    #expect(!sheetRow.item.url.hasDirectoryPath)

    func entry(_ kind: HistoryEntryKind, at url: URL) -> HistoryEntry {
      HistoryEntry(
        id: UUID(), documentID: UUID(), date: october2033(13), kind: kind,
        originalName: url.lastPathComponent, inboxName: "Web-Downloads", newName: nil,
        destination: "", url: url, place: .current)
    }
    let packagePath = package.path(percentEncoded: false)
    let withoutSlash = URL(filePath: packagePath, directoryHint: .notDirectory)
    let withDotComponents = URL(
      filePath: environment.webDownloads.path(percentEncoded: false)
        + "/../Web-Downloads/./Scan.bundle",
      directoryHint: .notDirectory)
    let sheetWithSlash = URL(
      filePath: sheet.path(percentEncoded: false), directoryHint: .isDirectory)

    // An unmarked row (a file back in its inbox) is matched by its item's location.
    #expect(history.inboxRowID(for: entry(.movedBack, at: withoutSlash)) == packageRow.id)
    #expect(history.inboxRowID(for: entry(.movedBack, at: withDotComponents)) == packageRow.id)
    #expect(history.inboxRowID(for: entry(.movedBack, at: sheetWithSlash)) == sheetRow.id)

    // A trashed row is matched by its place in the Trash.
    let trashedPackage = URL(
      filePath: "/Volumes/Daten/.Trashes/501/Scan.bundle", directoryHint: .isDirectory)
    history.mainWindow.inboxes.setMark(
      packageRow.id, .trashed(trashedURL: trashedPackage, date: october2033(13)))
    let trashedWithoutSlash = URL(
      filePath: "/Volumes/Daten/.Trashes/501/../501/Scan.bundle", directoryHint: .notDirectory)
    #expect(history.inboxRowID(for: entry(.trashed, at: trashedWithoutSlash)) == packageRow.id)
    #expect(history.inboxRowID(for: entry(.replaced, at: trashedWithoutSlash)) == packageRow.id)
  }

  // MARK: Archive files

  @Test(
    "An archive file's rename offers Revert Name and its trash Put Back to its folder, never an inbox"
  )
  func archiveFileEntries() async throws {
    let environment = try TestFolderEnvironment()
    defer { environment.remove() }
    let folder = environment.archive.appending(path: notenPath)
    let sheet = try writeInboxFile(
      named: "2033-10-13 Notenhaus.pdf", in: folder, date: october2033(13))
    let other = try writeInboxFile(
      named: "2033-10-13 Notenhaus Allegretto alt.pdf", in: folder, date: october2033(13))
    let history = try await historyModel(on: environment)
    let filing = history.mainWindow.filing
    let renamed = try await filing.rename(sheet, to: "2033-10-13 Notenhaus Allegretto.pdf")
    _ = try await filing.trash(other)
    await history.refresh()

    let renameEntry = try #require(history.entries.first)
    let trashEntry = try #require(history.entries.last)
    #expect(history.entries.map(\.kind) == [.renamed, .trashed])
    #expect(renameEntry.inboxName == nil)
    #expect(history.returnTitle(for: renameEntry) == "Revert Name")
    #expect(history.returnTitle(for: trashEntry) == "Put Back")

    await history.returnToInbox(renameEntry)
    #expect(exists(sheet))
    #expect(!exists(renamed.movedURL))
    #expect(history.statusMessage?.contains("inbox") == false)
    #expect(history.statusMessage?.contains("2033-10-13 Notenhaus.pdf") == true)

    let currentTrashEntry = try #require(history.entries.first { $0.id == trashEntry.id })
    await history.returnToInbox(currentTrashEntry)
    #expect(exists(other))
    #expect(history.statusMessage?.contains("Noten & Bücher") == true)
    #expect(history.statusMessage?.contains("inbox") == false)
    #expect(history.alert == nil)
  }

  @Test("Put Back from History of a filed file trashed in Folder contents files its row again")
  func putBackArchiveTrashedFiledFile() async throws {
    let environment = try TestFolderEnvironment()
    defer { environment.remove() }
    let invoice = try writeInboxFile(
      named: "Rechnung_NA-33-08812.pdf", in: environment.webDownloads, date: october2033(13))
    let history = try await historyModel(on: environment)
    let inboxes = history.mainWindow.inboxes
    let row = try #require(inboxes.orderedRows.first)
    let filing = history.mainWindow.filing
    let filed = try await filing.file(
      invoice, into: environment.archive.appending(path: notenPath), archivePath: notenPath,
      named: "2033-10-13 Notenhaus Allegretto.pdf", resolution: .refuse)
    let trashed = try await filing.trash(filed.movedURL)
    inboxes.setMark(
      row.id, .trashed(trashedURL: trashed.record.trashedURL, date: trashed.event.date))
    await history.refresh()

    let trashEntry = try #require(history.entries.last)
    #expect(history.returnTitle(for: trashEntry) == "Put Back")
    await history.returnToInbox(trashEntry)

    #expect(exists(filed.movedURL))
    guard case .filed(let url, let path, _, let documentID)? = inboxes.row(for: row.id)?.mark else {
      Issue.record("The row is not filed: \(String(describing: inboxes.row(for: row.id)?.mark))")
      return
    }
    #expect(url.path(percentEncoded: false) == filed.movedURL.path(percentEncoded: false))
    #expect(path == notenPath)
    #expect(documentID == filed.event.documentID)
    #expect(history.statusMessage?.contains("Noten & Bücher") == true)
  }

  @Test("Revert Name into a taken name asks about Keep Both without mentioning an inbox")
  func revertNameConflict() async throws {
    let environment = try TestFolderEnvironment()
    defer { environment.remove() }
    let folder = environment.archive.appending(path: notenPath)
    let sheet = try writeInboxFile(
      named: "2033-10-13 Notenhaus.pdf", in: folder, date: october2033(13))
    let history = try await historyModel(on: environment)
    let renamed = try await history.mainWindow.filing.rename(
      sheet, to: "2033-10-13 Notenhaus Allegretto.pdf")
    // Another file takes the earlier name.
    _ = try writeInboxFile(named: "2033-10-13 Notenhaus.pdf", in: folder, date: october2033(14))
    await history.refresh()
    let entry = try #require(history.entries.first)

    await history.returnToInbox(entry)
    let conflict = try #require(history.moveBackConflict)
    let title = history.moveBackFailureTitle(for: conflict.entry)
    let message = history.conflictMessage(for: conflict)
    #expect(title.contains("renamed back"))
    #expect(!title.contains("inbox"))
    #expect(!message.contains("moves the file back"))
    #expect(message.contains("Keep Both"))

    await history.resolve(conflict)
    #expect(exists(folder.appending(path: "2033-10-13 Notenhaus 2.pdf")))
    #expect(!exists(renamed.movedURL))
    #expect(history.statusMessage?.contains("inbox") == false)
  }

  @Test(
    "A trashed inbox folder is one entry; Put Back from History restores it and unmarks its rows")
  func putBackTrashedFolder() async throws {
    let environment = try TestFolderEnvironment()
    defer { environment.remove() }
    let folder = environment.webDownloads.appending(
      path: "Uni Westerholm", directoryHint: .isDirectory)
    let fee = try writeInboxFile(
      named: "Rechnung_Collegegeld_1e-termijn.pdf", in: folder, date: october2033(7))
    let history = try await historyModel(on: environment)
    let mainWindow = history.mainWindow
    let feeRow = try #require(mainWindow.inboxes.orderedRows.first)
    let group = try #require(mainWindow.inboxes.group(at: folder))
    mainWindow.trash(group)
    try await waitUntil { mainWindow.inboxes.group(at: folder)?.trashedFolder != nil }

    await history.refresh()

    let entry = try #require(history.entries.last)
    #expect(history.entries.count == 1)
    #expect(entry.kind == .trashed)
    #expect(entry.originalName == "Uni Westerholm")
    #expect(entry.inboxName == "Web-Downloads")
    #expect(history.returnAction(for: entry) == .putBack)

    await history.returnToInbox(entry)

    #expect(history.alert == nil)
    #expect(exists(fee))
    #expect(mainWindow.inboxes.group(at: folder)?.trashedFolder == nil)
    #expect(mainWindow.inboxes.row(for: feeRow.id)?.mark == nil)
  }
}
