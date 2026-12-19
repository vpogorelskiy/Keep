import Analytics
import Automerge
import Combine
import CoreUtilities
import Foundation
import os
import StorageApi
import AutomergeStoreApi

/// The store of the shared Automerge document: entities, tombstones, sharing and rebuilds.
///
/// Opens the document from the local file or a shared file in the user's cloud drive, writes entities
/// into it, merges the changes other devices made, and publishes what changed. A failed open never
/// writes to the file being opened (ADR 0033).
public final class AutomergeStoreImpl {

    // MARK: - Constructors

    public init(analytics: any AnalyticsService) {
        self.analytics = analytics
        fileURLOverride = nil
        bookmarkStore = BookmarkStore()
        documentFileManager = DocumentFileManager()
        documentFileAccessor = DocumentFileAccessor()
        cloudSharingCoordinator = CloudSharingCoordinator()
        localMigrationService = LocalMigrationService()
        conflictResolver = DocumentConflictResolver()
        reflectedHeadsStore = ReflectedHeadsStore()
        snapshotStore = DocumentSnapshotStore()
        automaticOpenTimeLimit = Constants.automaticOpenTimeLimit
    }

    init(
        analytics: any AnalyticsService = NoOpAnalyticsService(),
        fileURLOverride: URL? = nil,
        bookmarkStore: BookmarkStoring = BookmarkStore(),
        documentFileManager: DocumentFileManaging = DocumentFileManager(),
        documentFileAccessor: DocumentFileAccessing = DocumentFileAccessor(),
        cloudSharingCoordinator: CloudSharingCoordinating = CloudSharingCoordinator(),
        localMigrationService: LocalMigrating = LocalMigrationService(),
        conflictResolver: DocumentConflictResolving = DocumentConflictResolver(),
        reflectedHeadsStore: ReflectedHeadsStoring = ReflectedHeadsStore(),
        snapshotStore: DocumentSnapshotStoring = DocumentSnapshotStore(),
        automaticOpenTimeLimit: Duration = Constants.automaticOpenTimeLimit
    ) {
        self.analytics = analytics
        self.fileURLOverride = fileURLOverride
        self.bookmarkStore = bookmarkStore
        self.documentFileManager = documentFileManager
        self.documentFileAccessor = documentFileAccessor
        self.cloudSharingCoordinator = cloudSharingCoordinator
        self.localMigrationService = localMigrationService
        self.conflictResolver = conflictResolver
        self.reflectedHeadsStore = reflectedHeadsStore
        self.snapshotStore = snapshotStore
        self.automaticOpenTimeLimit = automaticOpenTimeLimit
    }

    // MARK: - Public Variables

    public var syncStatusPublisher: AnyPublisher<SyncStatus, Never> {
        syncStatusSubject.eraseToAnyPublisher()
    }

    public var externalChangesPublisher: AnyPublisher<DocumentChanges, Never> {
        externalChangesSubject.eraseToAnyPublisher()
    }

    public var sharingFileURL: URL? {
        bookmarkStore.resolveSharedFileURL()
    }

    public var hasSharedFileLink: Bool {
        bookmarkStore.hasBookmark
    }

    public var documentAvailability: DocumentAvailability {
        availabilitySubject.value
    }

    public var documentAvailabilityPublisher: AnyPublisher<DocumentAvailability, Never> {
        availabilitySubject.removeDuplicates().eraseToAnyPublisher()
    }

    public var documentVersion: Data? {
        context?.automergeDoc.heads().raw()
    }

    public var spaceFileInspector: SpaceFileInspecting {
        SpaceFileInspector(bookmarks: bookmarkStore, fileAccessor: documentFileAccessor)
    }

    // MARK: - Private Variables

    private let analytics: any AnalyticsService
    private let fileURLOverride: URL?
    private let bookmarkStore: BookmarkStoring
    private let documentFileManager: DocumentFileManaging
    private let documentFileAccessor: DocumentFileAccessing
    private let cloudSharingCoordinator: CloudSharingCoordinating
    private let localMigrationService: LocalMigrating
    private let conflictResolver: DocumentConflictResolving
    private let reflectedHeadsStore: ReflectedHeadsStoring
    private let snapshotStore: DocumentSnapshotStoring
    private let automaticOpenTimeLimit: Duration
    private let diffWriter = AutomergeDiffWriter()
    private let entityReader = AutomergeEntityReader()

    private lazy var lifecycle: KeepDocumentLifecycleManaging = KeepDocumentLifecycleManager(
        conflictResolver: conflictResolver,
        onExternalChange: { [weak self] changes in
            self?.externalChangesSubject.send(changes)
        }
    )

    private var context: DocumentContext?
    private var isConfigured = false
    /// The open shared file's modification date when it was last found readable.
    private var verifiedModificationDate: Date?
    #if ALLOW_IAP_BYPASS
    private var keepsFailingOpensValue = false
    #endif

    private let syncStatusSubject = CurrentValueSubject<SyncStatus, Never>(.idle)
    private let externalChangesSubject = PassthroughSubject<DocumentChanges, Never>()
    private let availabilitySubject = CurrentValueSubject<DocumentAvailability, Never>(.closed)

    private var cancelCurrentOpen: (() -> Void)?

    fileprivate enum Constants {
        /// The time limit of an open the user didn't start, including the wait for iCloud.
        static let automaticOpenTimeLimit: Duration = .seconds(15)
    }
}

// MARK: - AutomergeStore

extension AutomergeStoreImpl: AutomergeStore {
    /// Leaves the store unconfigured and sets `documentAvailability` to `.unavailable(reason)` when the open fails.
    public func configure() async throws {
        Logger.shared.info("[AutomergeStore] configure called — already configured: \(isConfigured)")
        guard !isConfigured else { return }

        availabilitySubject.send(.opening(isDownloading: false))
        do {
            try await runCancellableOpen(timeLimit: automaticOpenTimeLimit) { try await self.openDocument() }
        } catch {
            let reason = DocumentFileAccessor.openError(from: error)
            availabilitySubject.send(.unavailable(reason))
            if reason == .cancelled {
                Logger.shared.info("[AutomergeStore] open cancelled")
            } else {
                Logger.shared.error("[AutomergeStore] open failed: \(reason)")
                analytics.trackError(layer: .automerge, error: reason, operation: .open)
            }
            throw reason
        }

        isConfigured = true
        await prepareOpenedDocument()
        availabilitySubject.send(.available)
        Logger.shared.info("[AutomergeStore] configuration complete — file: \(context?.fileURL.lastPathComponent ?? "unknown")")
    }
}

// MARK: - SyncableStorageProtocol

extension AutomergeStoreImpl: SyncableStorageProtocol {
    public func save<T: Codable>(_ entity: T, id: String) async throws {
        try await ensureConfigured()
        guard let document = context?.automergeDoc else {
            throw AutomergeStoreError.notConfigured
        }
        let collectionName = String(describing: T.self)
        if try Tombstones.isDeleted(collection: collectionName, id: id, in: document) {
            rejectWritesToDeletedEntities(collection: collectionName, ids: [id])
            return
        }
        guard try diffWriter.write(entity, collection: collectionName, id: id, into: document) else { return }
        try await saveDocument()
        Logger.shared.debug("Saved entity: \(collectionName)/\(id)")
    }

    public func saveBatch<T: Codable>(_ items: [(entity: T, id: String)]) -> AsyncThrowingStream<Int, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    guard !items.isEmpty else {
                        continuation.finish()
                        return
                    }
                    try await ensureConfigured()
                    guard let document = context?.automergeDoc else {
                        throw AutomergeStoreError.notConfigured
                    }
                    let collectionName = String(describing: T.self)
                    let deletedIds = try Tombstones.deletedIds(collection: collectionName, in: document)
                    var changed = false
                    var rejectedIds = Set<String>()
                    for (index, (entity, id)) in items.enumerated() {
                        if deletedIds.contains(id) {
                            rejectedIds.insert(id)
                        } else {
                            changed = try diffWriter.write(entity, collection: collectionName, id: id, into: document) || changed
                        }
                        continuation.yield(index)
                    }
                    if changed {
                        try await saveDocument()
                    }
                    if !rejectedIds.isEmpty {
                        rejectWritesToDeletedEntities(collection: collectionName, ids: rejectedIds)
                    }
                    Logger.shared.debug("Batch saved \(items.count) entities of type \(collectionName)")
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    public func fetch<T: Codable>(id: String) async throws -> T? {
        try await ensureConfigured()
        guard let ctx = context else {
            throw AutomergeStoreError.notConfigured
        }
        let collectionName = String(describing: T.self)
        let results = try entityReader.read(T.self, collection: collectionName, ids: [id], from: ctx.automergeDoc)
        switch results.first?.result {
        case .success(let entity):
            return entity
        case .failure(let error):
            Logger.shared.error("Skipping unreadable entity \(collectionName)/\(id): \(error)")
            return nil
        case nil:
            return nil
        }
    }

    public func fetchAll<T: Codable>(type: T.Type) async throws -> [T] {
        try await ensureConfigured()
        guard let ctx = context else {
            throw AutomergeStoreError.notConfigured
        }
        let collectionName = String(describing: T.self)
        let results = try entityReader.read(T.self, collection: collectionName, from: ctx.automergeDoc)
        let entities = results.compactMap { id, result -> T? in
            switch result {
            case .success(let entity):
                return entity
            case .failure(let error):
                Logger.shared.error("Skipping unreadable entity \(collectionName)/\(id): \(error)")
                return nil
            }
        }
        if entities.count < results.count {
            Logger.shared.error("Skipped \(results.count - entities.count) of \(results.count) unreadable entities of type \(collectionName)")
        }
        Logger.shared.debug("Returning \(entities.count) entities of type \(collectionName)")
        return entities
    }

    public func delete<T: Codable>(id: String, type: T.Type) async throws {
        try await deleteBatch(ids: [id], type: type)
    }

    public func deleteBatch<T: Codable>(ids: [String], type: T.Type) async throws {
        guard !ids.isEmpty else { return }
        try await ensureConfigured()
        guard let ctx = context else {
            throw AutomergeStoreError.notConfigured
        }
        let collectionName = String(describing: T.self)
        let collectionIds = try DocumentSchema.collectionMaps(collectionName, in: ctx.automergeDoc)
        for id in ids {
            try Tombstones.markDeleted(collection: collectionName, id: id, in: ctx.automergeDoc)
            for collectionId in collectionIds {
                guard try ctx.automergeDoc.get(obj: collectionId, key: id) != nil else { continue }
                try ctx.automergeDoc.delete(obj: collectionId, key: id)
            }
        }
        try await saveDocument()
        Logger.shared.info("Deleted \(ids.count) entities from collection \(collectionName)")
    }

    public func restoreDeleted<T: Codable>(ids: [String], type: T.Type) async throws {
        guard !ids.isEmpty else { return }
        try await ensureConfigured()
        guard let ctx = context else {
            throw AutomergeStoreError.notConfigured
        }
        let collectionName = String(describing: T.self)
        guard try Tombstones.unmarkDeleted(collection: collectionName, ids: ids, in: ctx.automergeDoc) else { return }
        try await saveDocument()
        Logger.shared.info("Restored \(ids.count) deleted ids in collection \(collectionName)")
    }

    public func isDeleted(collection: DocumentCollection, id: String) async throws -> Bool {
        guard let document = context?.automergeDoc else {
            Logger.shared.info("[AutomergeStore] isDeleted(\(collection.rawValue)/\(id)) without an open document: false")
            return false
        }
        return try Tombstones.isDeleted(collection: collection.rawValue, id: id, in: document)
    }

    public func syncNow() async throws {
        try await saveDocument()
        syncStatusSubject.send(.synced)
    }
}

// MARK: - CloudSharingConfigurable

extension AutomergeStoreImpl: CloudSharingConfigurable {
    public func configureSharedFile(folderURL: URL, fileName: String) async throws {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        context = try await cloudSharingCoordinator.configureSharedFile(
            folderURL: folderURL,
            fileName: fileName,
            context: ctx,
            deps: sharingDeps
        )
        analytics.track(.documentCreated(storage: .shared))
        syncStatusSubject.send(.synced)
    }

    public func configureSharedFile(destinationURL: URL) async throws {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        context = try await cloudSharingCoordinator.configureSharedFile(
            destinationURL: destinationURL,
            context: ctx,
            deps: sharingDeps
        )
        analytics.track(.documentOpened(storage: .shared))
        syncStatusSubject.send(.synced)
    }

    public func openExistingSharedFile(url: URL) async throws {
        let previousAvailability = availabilitySubject.value
        availabilitySubject.send(.opening(isDownloading: false, origin: .userChosen))
        let newContext: DocumentContext
        do {
            newContext = try await runCancellableOpen {
                try await self.cloudSharingCoordinator.openExistingSharedFile(
                    url: url,
                    deps: self.sharingDeps
                ) { [availabilitySubject = self.availabilitySubject] in
                    availabilitySubject.send(.opening(isDownloading: true, origin: .userChosen))
                }
            }
        } catch {
            availabilitySubject.send(previousAvailability)
            Logger.shared.error("[AutomergeStore] opening shared file \(url.lastPathComponent) failed: \(error)")
            throw DocumentFileAccessor.openError(from: error)
        }
        // The old document closes only after the new one is open. The completion captures it, which
        // keeps it alive until the close has finished.
        let oldContext = context
        context = newContext
        oldContext?.keepDocument.close { _ in _ = oldContext }
        isConfigured = true
        // Opening a file replaces the data on this device. The reflected heads don't cover this
        // device's writes since the last refresh, so a difference from them could keep rows the
        // opened file doesn't have: forgetting them makes the local store rebuild from the file.
        reflectedHeadsStore.reflectedHeads = nil
        verifiedModificationDate = nil
        await prepareOpenedDocument()
        availabilitySubject.send(.available)
        analytics.track(.documentOpened(storage: .shared))
        syncStatusSubject.send(.synced)
    }

    /// Opens a copy of the file at `url` as the local file.
    ///
    /// The local file is replaced and opened, and only then is the link to a shared file removed.
    /// The copy isn't linked, so it doesn't sync.
    ///
    /// On failure or cancellation the current document and the link stay as they were and the error
    /// is thrown (`DocumentOpenError`). The local file may already have been replaced, with a backup kept.
    public func openCopyLocally(from url: URL) async throws {
        let previousAvailability = availabilitySubject.value
        availabilitySubject.send(.opening(isDownloading: false, origin: .userChosen))
        let localURL = fileURLOverride ?? documentFileManager.defaultLocalFileURL()
        let newContext: DocumentContext
        do {
            newContext = try await runCancellableOpen {
                try await self.localMigrationService.migrateToLocal(
                    from: url,
                    localURL: localURL,
                    currentContext: self.context,
                    deps: self.sharingDeps
                ) { [availabilitySubject = self.availabilitySubject] in
                    availabilitySubject.send(.opening(isDownloading: true, origin: .userChosen))
                }
            }
        } catch {
            availabilitySubject.send(previousAvailability)
            Logger.shared.error("[AutomergeStore] opening a copy of \(url.lastPathComponent) failed: \(error)")
            throw DocumentFileAccessor.openError(from: error)
        }
        context = newContext
        isConfigured = true
        reflectedHeadsStore.reflectedHeads = nil
        verifiedModificationDate = nil
        await prepareOpenedDocument()
        availabilitySubject.send(.available)
        analytics.track(.documentOpened(storage: .local))
        syncStatusSubject.send(.synced)
    }

    public func moveSharedDocumentToLocal() async throws {
        guard let sharedURL = bookmarkStore.resolveSharedFileURL() else {
            throw DocumentOpenError.sharedFileUnreachable
        }
        let localURL = fileURLOverride ?? documentFileManager.defaultLocalFileURL()
        do {
            context = try await localMigrationService.migrateToLocal(
                from: sharedURL,
                localURL: localURL,
                currentContext: context,
                deps: sharingDeps
            ) {}
        } catch {
            Logger.shared.error("[AutomergeStore] moving the shared document to local storage failed: \(error)")
            throw DocumentFileAccessor.openError(from: error)
        }
        isConfigured = true
        availabilitySubject.send(.available)
        analytics.track(.documentOpened(storage: .local))
        syncStatusSubject.send(.synced)
    }

    public func disableSharing() async throws {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        let localURL = fileURLOverride ?? documentFileManager.defaultLocalFileURL()
        context = try await cloudSharingCoordinator.disableSharing(
            localURL: localURL,
            context: ctx,
            deps: sharingDeps
        )
        syncStatusSubject.send(.synced)
        Logger.shared.info("Disabled iCloud sharing; reverted to local sandbox: \(localURL.path)")
    }

    public func resetToNewDocument() async throws {
        if let ctx = context {
            await lifecycle.close(ctx)
        }
        context = nil
        let localURL = fileURLOverride ?? documentFileManager.defaultLocalFileURL()
        context = try await cloudSharingCoordinator.resetToNewDocument(localURL: localURL, deps: sharingDeps)
        isConfigured = true
        availabilitySubject.send(.available)
        analytics.track(.documentCreated(storage: .local))
        syncStatusSubject.send(.synced)
        externalChangesSubject.send(.all)
    }

    public func changesSinceLastReflected() -> DocumentChanges {
        guard let document = context?.automergeDoc,
              let heads = reflectedHeadsStore.reflectedHeads?.heads(),
              !heads.isEmpty,
              heads.allSatisfy({ document.change(hash: $0) != nil }) else {
            return .all
        }
        return DocumentChangeExtractor.changes(from: document.difference(since: heads), in: document)
    }

    public func markReflected(_ version: Data) {
        reflectedHeadsStore.reflectedHeads = version
    }

    public func recheckOpenSharedFile() async {
        guard availabilitySubject.value == .available, bookmarkStore.hasBookmark, let ctx = context else { return }
        let check = await documentFileAccessor.checkOpenFile(
            at: ctx.fileURL,
            knownModificationDate: verifiedModificationDate
        )
        switch check {
        case .fine(let modificationDate):
            verifiedModificationDate = modificationDate
        case .lost(let reason):
            Logger.shared.error("[AutomergeStore] the open shared file can no longer be used: \(reason)")
            analytics.trackError(layer: .automerge, error: reason, operation: .open)
            context = nil
            isConfigured = false
            verifiedModificationDate = nil
            availabilitySubject.send(.unavailable(reason))
            await lifecycle.closeDiscardingChanges(ctx)
        }
    }

    public func cancelOpening() {
        Logger.shared.info("[AutomergeStore] cancelling the open in progress: \(cancelCurrentOpen != nil)")
        cancelCurrentOpen?()
    }

    public func writeTemporaryDocumentCopy() throws -> URL {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        let data = try ctx.automergeDoc.save()
        return try documentFileManager.writeTemporaryDocumentCopy(data: data)
    }

    public func writeNewDocument(name: String) throws -> URL {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        let data = try ctx.automergeDoc.save()
        return try documentFileManager.writeNewDocument(name: name, data: data)
    }
}

// MARK: - DocumentRebuilding

extension AutomergeStoreImpl: DocumentRebuilding {
    public func makeRebuiltDocument(_ populate: @escaping (RebuildDocumentWriting) throws -> Void) async throws -> Data {
        try await Task.detached(priority: .userInitiated) {
            let document = DocumentSchema.makeEmptyDocument()
            try populate(RebuildDocumentWriter(document: document))
            return try document.save()
        }.value
    }

    public func adoptRebuiltDocumentLocally(_ data: Data) async throws {
        let localURL = fileURLOverride ?? documentFileManager.defaultLocalFileURL()
        let previousData = try? Data(contentsOf: localURL)
        let document = try Document(data)
        do {
            try documentFileManager.replaceKeepingBackup(at: localURL, with: data)
            context = try await lifecycle.switch(to: localURL, injecting: document, existing: context)
        } catch {
            if let previousData {
                try? previousData.write(to: localURL, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: localURL)
            }
            Logger.shared.error("[AutomergeStore] adopting the rebuilt local document failed: \(error)")
            throw error
        }
        bookmarkStore.clearBookmark()
        await finishAdoptingRebuiltDocument()
        analytics.track(.documentCreated(storage: .local))
    }

    public func writeRebuiltDocumentToTemporaryFile(_ data: Data) throws -> URL {
        try documentFileManager.writeTemporaryDocumentCopy(data: data)
    }

    public func adoptRebuiltSharedFile(at url: URL) async throws {
        do {
            context = try await cloudSharingCoordinator.openExistingSharedFile(
                url: url,
                deps: sharingDeps
            ) {}
        } catch {
            Logger.shared.error("[AutomergeStore] adopting the rebuilt shared file failed: \(error)")
            throw DocumentFileAccessor.openError(from: error)
        }
        await finishAdoptingRebuiltDocument()
        analytics.track(.documentCreated(storage: .shared))
    }

    public func saveSnapshotOfOpenDocument() throws -> Bool {
        guard let context else { return false }
        try snapshotStore.save(try context.automergeDoc.save())
        return true
    }

    public func saveSnapshot(_ data: Data) throws {
        try snapshotStore.save(data)
    }

    public func deleteExpiredSnapshots() {
        snapshotStore.deleteExpired()
    }

    public func deleteAllSnapshots() {
        snapshotStore.deleteAll()
    }
}

// MARK: - Private Methods

private extension AutomergeStoreImpl {
    /// Opens a rebuilt document for observers and records the local store as up to date.
    ///
    /// The local store is what the document was built from, so nothing needs to be re-read when the
    /// document becomes available.
    func finishAdoptingRebuiltDocument() async {
        isConfigured = true
        await prepareOpenedDocument()
        if let heads = context?.automergeDoc.heads() {
            reflectedHeadsStore.reflectedHeads = heads.raw()
        }
        availabilitySubject.send(.available)
        syncStatusSubject.send(.synced)
    }

    var sharingDeps: CloudSharingDependencies {
        CloudSharingDependencies(
            lifecycle: lifecycle,
            fileManager: documentFileManager,
            fileAccessor: documentFileAccessor,
            bookmarks: bookmarkStore
        )
    }

    /// Configures the store when no open was ever attempted.
    ///
    /// While an open is in progress, or after it failed or was cancelled, this throws
    /// `DocumentUnavailableError` instead. Retrying is up to the document open coordinator, so storage
    /// calls don't each start another open and another wait for iCloud.
    func ensureConfigured() async throws {
        guard !isConfigured else { return }
        guard availabilitySubject.value == .closed else {
            throw DocumentUnavailableError(availability: availabilitySubject.value)
        }
        Logger.shared.warning("[AutomergeStore] ensureConfigured: store not yet configured — triggering lazy configure")
        do {
            try await configure()
        } catch {
            throw DocumentUnavailableError(availability: availabilitySubject.value)
        }
    }

    /// Runs an open that both `cancelOpening()` and cancelling the calling task can cancel.
    ///
    /// An open still running after `timeLimit` is cancelled and fails with `DocumentOpenError.timedOut`.
    func runCancellableOpen<T>(
        timeLimit: Duration? = nil,
        _ open: @escaping () async throws -> T
    ) async throws -> T {
        let task = Task { try await open() }
        cancelCurrentOpen = { task.cancel() }
        defer { cancelCurrentOpen = nil }

        let reachedLimit = OSAllocatedUnfairLock(initialState: false)
        let timer = timeLimit.map { limit in
            Task {
                try await Task.sleep(for: limit)
                reachedLimit.withLock { $0 = true }
                task.cancel()
            }
        }
        defer { timer?.cancel() }

        do {
            return try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                task.cancel()
            }
        } catch {
            if reachedLimit.withLock({ $0 }) {
                throw DocumentOpenError.timedOut
            }
            throw error
        }
    }

    /// Opens the document `configure` should use. Never writes to a shared file.
    func openDocument() async throws {
        #if ALLOW_IAP_BYPASS
        try await applySimulatedFailure()
        #endif
        let resolvedSharedURL = bookmarkStore.resolveSharedFileURL()
        Logger.shared.info("[AutomergeStore] resolved shared URL: \(resolvedSharedURL?.lastPathComponent ?? "none")")
        let onDownloading = { [availabilitySubject] in availabilitySubject.send(.opening(isDownloading: true)) }

        if resolvedSharedURL == nil, bookmarkStore.hasBookmark {
            // Opening the sandbox file instead would show stale data and stop syncing silently.
            Logger.shared.error("[AutomergeStore] sharing bookmark doesn't resolve — not falling back to the local file")
            throw DocumentOpenError.sharedFileUnreachable
        }

        let url = fileURLOverride ?? resolvedSharedURL ?? documentFileManager.defaultLocalFileURL()
        let isShared = fileURLOverride == nil && resolvedSharedURL != nil
        Logger.shared.info("[AutomergeStore] opening document at: \(url.path)")
        if !isShared {
            let emptyDocData = (try? DocumentSchema.makeEmptyDocument().save()) ?? Data()
            documentFileManager.ensureFileExists(at: url, initialData: emptyDocData)
        }
        let access = try await documentFileAccessor.prepare(url: url, isShared: isShared, onDownloading: onDownloading)
        try Task.checkCancellation()
        var openedContext = try await lifecycle.open(at: url)
        openedContext.scopedAccess = access
        context = openedContext
        Logger.shared.info("[AutomergeStore] document opened successfully")
        analytics.track(.documentOpened(storage: isShared ? .shared : .local))
    }

    /// Saves the open document to its file.
    ///
    /// Runs on the main actor because `UIDocument.save` is a UIKit call that stalls off the main thread.
    /// Background callers hop here through the actor system.
    @MainActor
    func saveDocument() async throws {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        let success = await withCheckedContinuation { cont in
            ctx.keepDocument.save(to: ctx.keepDocument.fileURL, for: .forOverwriting) {
                cont.resume(returning: $0)
            }
        }
        guard success else {
            analytics.trackError(layer: .automerge, error: AutomergeStoreError.saveFailed, operation: .save)
            throw AutomergeStoreError.saveFailed
        }
        Logger.shared.debug("Saved Automerge document to disk")
    }

    /// Brings a freshly opened document up to date before observers read it.
    ///
    /// Creates missing collection maps and merges the iCloud conflict versions that offline edits on
    /// other devices left. Observers see what the merge brought in through `changesSinceLastReflected()`.
    func prepareOpenedDocument() async {
        guard let context else { return }
        let collectionsCreated = (try? DocumentSchema.ensureCollections(in: context.automergeDoc)) ?? false
        let conflictsMerged = await lifecycle.resolveConflicts(in: context)
        guard collectionsCreated || conflictsMerged else { return }
        do {
            try await saveDocument()
        } catch {
            Logger.shared.error("[AutomergeStore] failed to save prepared document: \(error)")
        }
    }

    /// Drops writes to entities another device deleted, because a delete wins.
    ///
    /// The caller's local projection still has them. Publishing one external change makes it reload
    /// them from the document.
    func rejectWritesToDeletedEntities(collection: String, ids: Set<String>) {
        Logger.shared.info("[AutomergeStore] ignoring writes to deleted entities \(collection)/\(ids.sorted())")
        externalChangesSubject.send(DocumentCollection(rawValue: collection).map { .entities([$0: ids]) } ?? .all)
    }
}

#if ALLOW_IAP_BYPASS
// MARK: - DocumentFailureSimulating

extension AutomergeStoreImpl: DocumentFailureSimulating {
    public var keepsFailingOpens: Bool {
        get { keepsFailingOpensValue }
        set { keepsFailingOpensValue = newValue }
    }

    public var slowsNextOpen: Bool {
        get { UserDefaults.standard.bool(forKey: Self.slowNextOpenKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.slowNextOpenKey) }
    }

    public func simulateFileProblemNow() async {
        guard let ctx = context else { return }
        context = nil
        isConfigured = false
        verifiedModificationDate = nil
        await lifecycle.closeDiscardingChanges(ctx)
        availabilitySubject.send(.unavailable(.readFailed(description: "Simulated")))
    }

    private static var slowNextOpenKey: String { "dev.recovery.slowNextOpen" }

    private func applySimulatedFailure() async throws {
        if slowsNextOpen, bookmarkStore.hasBookmark {
            slowsNextOpen = false
            // Ends when the open's time limit cancels it.
            try await Task.sleep(for: .seconds(3600))
        }
        if keepsFailingOpens {
            throw DocumentOpenError.readFailed(description: "Simulated")
        }
    }
}
#endif

#if ALLOW_IAP_BYPASS
// MARK: - DocumentDiagnosticsProviding

extension AutomergeStoreImpl: DocumentDiagnosticsProviding {
    public func documentDiagnostics() throws -> DocumentDiagnostics? {
        guard let context else { return nil }
        // A nil size (the file unreadable or gone while the document is open in memory) is itself the
        // diagnostic the inspector shows; there is nothing to fall back to.
        let fileSizeBytes = (try? FileManager.default.attributesOfItem(atPath: context.fileURL.path))?[.size] as? Int
        return DocumentDiagnostics(
            fileURL: context.fileURL,
            fileSizeBytes: fileSizeBytes,
            formatVersion: DocumentSchema.formatVersion(of: context.automergeDoc)
        )
    }

    public func liveEntityIds(collection: DocumentCollection) throws -> Set<String> {
        guard let document = context?.automergeDoc else { throw AutomergeStoreError.notConfigured }
        var ids = Set<String>()
        for map in try DocumentSchema.collectionMaps(collection.rawValue, in: document) {
            ids.formUnion(document.keys(obj: map))
        }
        return ids
    }

    public func tombstoneIds(collection: DocumentCollection) throws -> Set<String> {
        guard let document = context?.automergeDoc else { throw AutomergeStoreError.notConfigured }
        return try Tombstones.deletedIds(collection: collection.rawValue, in: document)
    }
}
#endif

// MARK: - RebuildDocumentWriter

private final class RebuildDocumentWriter: RebuildDocumentWriting {
    // MARK: - Constructors

    init(document: Document) {
        self.document = document
    }

    // MARK: - Public Methods

    func add<T: Codable>(_ items: [(entity: T, id: String)]) throws {
        let collection = String(describing: T.self)
        for item in items {
            try writer.write(item.entity, collection: collection, id: item.id, into: document)
        }
    }

    // MARK: - Private Variables

    private let document: Document
    private let writer = AutomergeDiffWriter()
}

// MARK: - Error

/// Why a call on the open Automerge document failed.
public enum AutomergeStoreError: Error {
    case notConfigured
    case openFailed
    case saveFailed
}

// MARK: - Test Hooks

// `TEST_HOOKS`: set by `fastlane test_package configuration:Release` so the tests still compile in
// an optimized build (benchmarks).
#if DEBUG || TEST_HOOKS
extension AutomergeStoreImpl {
    func _test_simulateExternalChange(from url: URL) async throws {
        guard let ctx = context else { return }
        guard let data = try? Data(contentsOf: url) else { return }
        let incoming = try Document(data)
        guard let changes = try DocumentChangeExtractor.merge(incoming, into: ctx.automergeDoc) else { return }
        try await saveDocument()
        externalChangesSubject.send(changes)
        Logger.shared.info("_test: simulated external change")
    }
}
#endif
