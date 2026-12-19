import DocsortCore
import Foundation
import OSLog

/// Move Folder to Trash and Put Back on an inbox subfolder's group row (decision `inbox-folder-menu`).
///
/// A subfolder goes to the Trash as it is on disk, with everything in it, as one filing-history event, at once and
/// without confirmation: it is undoable (⌘Z, Put Back, History). Its group row stays where it is, marked trashed; its
/// unhandled files are marked trashed with it and its filed files keep their marks.
extension MainWindowModel {
  // MARK: Moving a folder to the Trash

  /// Whether `group`'s subfolder is in its inbox on disk: not trashed, and not gone (a group kept only for its filed
  /// rows after the folder was removed outside docsort).
  func isFolderInInbox(_ group: InboxGroup) -> Bool {
    group.trashedFolder == nil && InboxLibrary.folderExists(at: group.url)
  }

  /// Whether `group`'s subfolder can be moved to the Trash: it is in its inbox, and the history is writable.
  func canTrash(_ group: InboxGroup) -> Bool {
    isFolderInInbox(group) && filing.isHistoryWritable && !isFilingInProgress
  }

  /// Moves `group`'s subfolder to the Trash with everything in it, without confirmation (it can be undone).
  func trash(_ group: InboxGroup) {
    guard canTrash(group) else { return }
    let request = FolderTrashRequest(groupURL: group.url, name: group.name)
    startFilingOperation { await self.perform(request) }
  }

  private func perform(_ request: FolderTrashRequest) async {
    do {
      let outcome = try await trashFolder(of: request)
      registerUndo(of: .folderTrash(request), ticket: FilingEventTicket(eventID: outcome.event.id))
      statusMessage = .undoable("Moved “\(request.name)” to the Trash")
    } catch {
      Logger.filing.error(
        "Trashing the folder \(request.name, privacy: .private) failed: \(String(describing: error), privacy: .private)"
      )
      alert = FilingAlert(
        title: "“\(request.name)” could not be moved to the Trash",
        message: FilingMessages.text(for: error))
    }
  }

  /// Moves the subfolder of `request` to the Trash and marks its group and its unhandled files trashed. When the
  /// selection was on the group's row or one of its files, selects the first unhandled file after the folder and
  /// returns focus to the sidebar; otherwise the selection stays.
  ///
  /// A step helper like `trashKeepingRow`: it skips the `isFilingInProgress` guard, for undo and redo.
  func trashFolder(of request: FolderTrashRequest) async throws(FilingError) -> TrashOutcome {
    let rowIDs = inboxes.group(at: request.groupURL)?.rows.map(\.id) ?? []
    // The caller marks the rows with the outcome; until then they stay, whatever the watcher delivers.
    let outcome = try await inboxes.keepingRows(rowIDs) { () async throws(FilingError) in
      try await filing.trash(request.groupURL)
    }
    let heldSelection = isSelection(inGroupAt: request.groupURL, holding: rowIDs)
    inboxes.markFolderTrashed(
      request.groupURL, eventID: outcome.event.id, trashedURL: outcome.record.trashedURL,
      date: outcome.event.date)
    if heldSelection {
      if let last = rowIDs.last, let next = inboxes.nextUnhandledRow(after: last) {
        select(next.id)
      }
      resetPanel()
      requestFocus(.sidebar)
    }
    return outcome
  }

  /// Whether the selection is the group row at `groupURL` or one of its files `rowIDs`.
  private func isSelection(inGroupAt groupURL: URL, holding rowIDs: [InboxItemID]) -> Bool {
    switch sidebarSelection {
    case .group(let url): FileLocation.path(of: url) == FileLocation.path(of: groupURL)
    case .item(let id): rowIDs.contains(id)
    case nil: false
    }
  }

  // MARK: Putting a folder back

  /// Whether `group`'s subfolder can be put back: it was moved to the Trash in this session, and the history is
  /// writable.
  func canPutBack(_ group: InboxGroup) -> Bool {
    group.trashedFolder != nil && filing.isHistoryWritable && !isFilingInProgress
  }

  /// Puts `group`'s subfolder back from the Trash with what was trashed.
  func putBack(_ group: InboxGroup) {
    guard canPutBack(group) else { return }
    let request = FolderTrashRequest(groupURL: group.url, name: group.name)
    startFilingOperation { await self.perform(putBack: request) }
  }

  /// Puts back the trashed subfolder of the group at `groupURL`: Put Back on a file trashed with it.
  func putBackFolder(ofGroupAt groupURL: URL) {
    guard let group = inboxes.group(at: groupURL) else { return }
    putBack(group)
  }

  private func perform(putBack request: FolderTrashRequest) async {
    guard let trashedFolder = inboxes.group(at: request.groupURL)?.trashedFolder else { return }
    do {
      let outcome = try await filing.putBack(trashedFolder.trashedURL)
      showFolderReturned(request.groupURL)
      registerUndo(of: .folderPutBack(request), ticket: FilingEventTicket())
      statusMessage = .undoable(
        "Put “\(request.name)” back in \(placeName(ofFolderHolding: outcome.restored.url))")
    } catch {
      Logger.filing.error(
        "Putting the folder \(request.name, privacy: .private) back failed: \(String(describing: error), privacy: .private)"
      )
      alert = FilingAlert(
        title: "“\(request.name)” can’t be put back", message: FilingMessages.text(for: error))
    }
  }

  /// After the subfolder of the group at `groupURL` came back from the Trash: unmarks the group and the files trashed
  /// with it, selects the first of them (the group's row when there were none) and returns focus to the sidebar.
  func showFolderReturned(_ groupURL: URL) {
    let groupRow = SidebarRowID.group(inboxes.group(at: groupURL)?.url ?? groupURL)
    let returnedIDs = inboxes.unmarkTrashedFolder(groupURL)
    if let first = returnedIDs.first {
      select(first)
    } else {
      sidebarSelection = groupRow
    }
    resetPanel()
    requestFocus(.sidebar)
  }
}
