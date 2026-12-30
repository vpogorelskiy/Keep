import Analytics
import Automerge
import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

/// The store of the shared Automerge document: entities, tombstones, sharing and rebuilds.
///
/// It reads and writes entities in the document, merges the changes other devices made, and publishes
/// what changed. Space files are opened, switched and shared through a `SpaceFileProvider` (iCloud
/// Drive today, ADR 0073). The store never touches a file directly. A failed open never writes to the
/// file being opened (ADR 0033).
public final class AutomergeStoreImpl {

    // MARK: - Constructors

    public init(
        analytics: any AnalyticsService,
        fileProvider: SpaceFileProvider
    ) {
        self.analytics = analytics
        self.fileProvider = fileProvider
        let userDefaultsStorage = UserDefaultsStorage()
        self.userDefaultsStorage = userDefaultsStorage
        reflectedHeadsStore = ReflectedHeadsStore(userDefaultsStorage: userDefaultsStorage)
        snapshotStore = DocumentSnapshotStore()
        automaticOpenTimeLimit = Constants.automaticOpenTimeLimit
    }

    init(
        analytics: any AnalyticsService = NoOpAnalyticsService(),
        fileProvider: SpaceFileProvider,
        userDefaultsStorage: UserDefaultsStorageProtocol = UserDefaultsStorage(),
        reflectedHeadsStore: ReflectedHeadsStoring = ReflectedHeadsStore(),
        snapshotStore: DocumentSnapshotStoring = DocumentSnapshotStore(),
        automaticOpenTimeLimit: Duration = Constants.automaticOpenTimeLimit
    ) {
        self.analytics = analytics
        self.fileProvider = fileProvider
        self.userDefaultsStorage = userDefaultsStorage
        self.reflectedHeadsStore = reflectedHeadsStore
        self.snapshotStore = snapshotStore
        self.automaticOpenTimeLimit = automaticOpenTimeLimit
    }

    // MARK: - Public Variables

    public var sharingFileURL: URL? {
        fileProvider.linkedFileURL
    }

    public var hasSharedFileLink: Bool {
        fileProvider.hasLink
    }

    public var documentAvailability: DocumentAvailability {
        availability.value
    }

    public var documentVersion: Data? {
        context?.automergeDoc.heads().raw()
    }

    // MARK: - Public Methods

    public func syncStatusUpdates() -> AsyncStream<SyncStatus> {
        syncStatus.updates()
    }

    public func externalChanges() -> AsyncStream<DocumentChanges> {
        externalChangesBroadcast.events()
    }

    public func documentAvailabilityUpdates() -> AsyncStream<DocumentAvailability> {
        availability.updates()
    }

    /// Returns whether `data` is a space document this app version can read.
    ///
    /// The storage provider's file inspector calls it, because it doesn't read the format itself.
    public static func spaceFileContent(of data: Data) -> SpaceFileContent {
        let document: Document
        do {
            document = try SpaceDocument.parse(data)
        } catch {
            Logger.shared.warning("[AutomergeStore] the file isn't a space document: \(error)")
            return .unreadable
        }
        let version = DocumentSchema.formatVersion(of: document)
        guard version <= DocumentSchema.currentFormatVersion else {
            Logger.shared.warning("[AutomergeStore] the file has format version \(version), newer than \(DocumentSchema.currentFormatVersion)")
            return .newerFormat
        }
        return .readable
    }

    // MARK: - Private Variables

    private let analytics: any AnalyticsService
    private let fileProvider: SpaceFileProvider
    private let userDefaultsStorage: UserDefaultsStorageProtocol
    private let reflectedHeadsStore: ReflectedHeadsStoring
    private let snapshotStore: DocumentSnapshotStoring
    private let automaticOpenTimeLimit: Duration
    private let diffWriter = AutomergeDiffWriter()
    private let entityReader = AutomergeEntityReader()

    // Lazy so the closures can capture `self` weakly after initialization.
    private lazy var lifecycle = DocumentLifecycle(
        onExternalChange: { [weak self] in self?.externalChangesBroadcast.send($0) },
        onNeedsWrite: { [weak self] in self?.writeSoon($0) },
        onCopiesUnreadable: { [weak self] in self?.analytics.trackError(layer: .automerge, error: $0, operation: .read) }
    )

    private var context: DocumentContext?
    private var isConfigured = false
    /// The open shared file's version when it was last found readable.
    private var verifiedVersion: SpaceFileVersion?
    #if ALLOW_IAP_BYPASS
    private var keepsFailingOpensValue = false
    #endif

    private let syncStatus = ValueBroadcast<SyncStatus>(.idle)
    private let externalChangesBroadcast = EventBroadcast<DocumentChanges>()
    // Unbounded: hydration reacts to every transition, so a busy reader must not skip one.
    private let availability = ValueBroadcast<DocumentAvailability>(.closed, bufferingPolicy: .unbounded)

    private var cancelCurrentOpen: (() -> Void)?

    fileprivate enum Constants {
        /// The time limit of an open the user didn't start, including the wait for iCloud.
        static let automaticOpenTimeLimit: Duration = .seconds(15)
        /// How often a write that found a newer remote file (a conditional-write provider) merges it
        /// and tries again before failing.
        static let maxWriteRetries = 3
    }
}

// MARK: - AutomergeStore

extension AutomergeStoreImpl: AutomergeStore {
    /// Leaves the store unconfigured and sets `documentAvailability` to `.unavailable(reason)` when the open fails.
    public func configure() async throws {
        Logger.shared.info("[AutomergeStore] configure called — already configured: \(isConfigured)")
        guard !isConfigured else { return }

        availability.sendIfChanged(.opening(isDownloading: false))
        do {
            try await runCancellableOpen(timeLimit: automaticOpenTimeLimit) { try await self.openDocument() }
        } catch {
            let reason = fileProvider.openError(from: error)
            availability.sendIfChanged(.unavailable(reason))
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
        availability.sendIfChanged(.available)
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
        await context?.session.backgroundWrites.finish()
        sendSyncedIfWritten()
    }
}

// MARK: - CloudSharingConfigurable

extension AutomergeStoreImpl: CloudSharingConfigurable {
    public func configureSharedFile(folderURL: URL, fileName: String) async throws {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        let previousLink = fileProvider.linkedFileURL
        let file = try fileProvider.createLinkedFile(
            in: folderURL,
            fileName: fileName,
            contents: ctx.automergeDoc.save()
        )
        context = try await switchToLinkedFile(file, from: ctx, previousLink: previousLink)
        Logger.shared.info("Configured shared file: \(file.url.path)")
        analytics.track(.documentCreated(storage: .shared))
        syncStatus.send(.synced)
    }

    public func configureSharedFile(destinationURL: URL) async throws {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        let previousLink = fileProvider.linkedFileURL
        let file = try fileProvider.linkFile(at: destinationURL)
        context = try await switchToLinkedFile(file, from: ctx, previousLink: previousLink)
        Logger.shared.info("Configured shared file: \(destinationURL.path)")
        analytics.track(.documentOpened(storage: .shared))
        syncStatus.send(.synced)
    }

    public func openExistingSharedFile(url: URL) async throws {
        let previousAvailability = availability.value
        availability.sendIfChanged(.opening(isDownloading: false, origin: .userChosen))
        let newContext: DocumentContext
        do {
            newContext = try await runCancellableOpen {
                try await self.openAndLinkSharedFile(at: url) { [availability = self.availability] in
                    availability.sendIfChanged(.opening(isDownloading: true, origin: .userChosen))
                }
            }
        } catch {
            availability.sendIfChanged(previousAvailability)
            Logger.shared.error("[AutomergeStore] opening shared file \(url.lastPathComponent) failed: \(error)")
            throw fileProvider.openError(from: error)
        }
        // The old document closes only after the new one is open. The task captures it, which keeps
        // it alive until the close has finished.
        let oldContext = context
        context = newContext
        if let oldContext {
            Task { [lifecycle] in await lifecycle.close(oldContext) }
        }
        isConfigured = true
        // Opening a file replaces the data on this device. The reflected heads don't cover this
        // device's writes since the last refresh, so a difference from them could keep rows the
        // opened file doesn't have: forgetting them makes the local store rebuild from the file.
        reflectedHeadsStore.reflectedHeads = nil
        verifiedVersion = nil
        await prepareOpenedDocument()
        availability.sendIfChanged(.available)
        analytics.track(.documentOpened(storage: .shared))
        sendSyncedIfWritten()
    }

    /// Opens a copy of the file at `url` as the local file.
    ///
    /// The copy replaces the local file and nothing is merged into it. Only once it is open is the link to a
    /// shared file removed. The copy isn't linked, so it doesn't sync.
    ///
    /// On failure or cancellation the current document, the local file and the link stay as they were and
    /// the error is thrown (`DocumentOpenError`).
    public func openCopyLocally(from url: URL) async throws {
        let previousAvailability = availability.value
        availability.sendIfChanged(.opening(isDownloading: false, origin: .userChosen))
        let newContext: DocumentContext
        do {
            newContext = try await runCancellableOpen {
                try await self.replaceLocalDocument(withCopyOf: url) { [availability = self.availability] in
                    availability.sendIfChanged(.opening(isDownloading: true, origin: .userChosen))
                }
            }
        } catch {
            availability.sendIfChanged(previousAvailability)
            Logger.shared.error("[AutomergeStore] opening a copy of \(url.lastPathComponent) failed: \(error)")
            throw fileProvider.openError(from: error)
        }
        context = newContext
        isConfigured = true
        reflectedHeadsStore.reflectedHeads = nil
        verifiedVersion = nil
        await prepareOpenedDocument()
        availability.sendIfChanged(.available)
        analytics.track(.documentOpened(storage: .local))
        syncStatus.send(.synced)
    }

    public func moveSharedDocumentToLocal() async throws {
        guard let sharedURL = fileProvider.linkedFileURL else {
            throw DocumentOpenError.sharedFileUnreachable
        }
        do {
            context = try await migrateToLocal(from: sharedURL) {}
        } catch {
            Logger.shared.error("[AutomergeStore] moving the shared document to local storage failed: \(error)")
            throw fileProvider.openError(from: error)
        }
        isConfigured = true
        availability.sendIfChanged(.available)
        analytics.track(.documentOpened(storage: .local))
        syncStatus.send(.synced)
    }

    public func disableSharing() async throws {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        fileProvider.unlink()
        await lifecycle.close(ctx)
        // Always write the current state to the local file so the next open reads fresh data.
        let localFile = try fileProvider.replaceLocalFile(with: ctx.automergeDoc.save(), keepingBackup: false)
        context = try await lifecycle.switch(to: localFile, injecting: ctx.automergeDoc, existing: nil)
        syncStatus.send(.synced)
        Logger.shared.info("Disabled sharing; reverted to the local file: \(localFile.url.path)")
    }

    public func resetToNewDocument() async throws {
        if let ctx = context {
            await lifecycle.close(ctx)
        }
        context = nil
        fileProvider.unlink()
        fileProvider.removeKeptChanges()
        let newDocument = DocumentSchema.makeEmptyDocument()
        // An erase discards the local file's data, so no backup is kept.
        let localFile = try fileProvider.replaceLocalFile(with: newDocument.save(), keepingBackup: false)
        context = try await lifecycle.switch(to: localFile, injecting: newDocument, existing: nil)
        Logger.shared.info("Reset to new empty Automerge document at: \(localFile.url.path)")
        // Erasing data also recovers from a document that couldn't be opened.
        isConfigured = true
        availability.sendIfChanged(.available)
        analytics.track(.documentCreated(storage: .local))
        syncStatus.send(.synced)
        externalChangesBroadcast.send(.all)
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
        guard availability.value == .available, fileProvider.hasLink, let ctx = context else { return }
        switch await ctx.file.recheck(knownVersion: verifiedVersion) {
        case .unchanged:
            break
        case let .changed(contents, version):
            do {
                try await Task.detached(priority: .utility) { try SpaceDocument.validate(contents) }.value
                verifiedVersion = version
            } catch {
                await loseOpenSharedFile(ctx, reason: fileProvider.openError(from: error))
            }
        case .lost(let reason):
            await loseOpenSharedFile(ctx, reason: reason)
        }
    }

    public func cancelOpening() {
        Logger.shared.info("[AutomergeStore] cancelling the open in progress: \(cancelCurrentOpen != nil)")
        cancelCurrentOpen?()
    }

    public func writeTemporaryDocumentCopy() throws -> URL {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        return try fileProvider.writeTemporaryCopy(ctx.automergeDoc.save())
    }

    public func writeNewDocument(name: String) throws -> URL {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        return try fileProvider.writeNewDocument(name: name, contents: ctx.automergeDoc.save())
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
        let previousData = fileProvider.localFileContents()
        let document = try Document(data)
        do {
            let localFile = try fileProvider.replaceLocalFile(with: data, keepingBackup: true)
            context = try await lifecycle.switch(to: localFile, injecting: document, existing: context)
        } catch {
            fileProvider.restoreLocalFile(previousData)
            Logger.shared.error("[AutomergeStore] adopting the rebuilt local document failed: \(error)")
            throw error
        }
        fileProvider.unlink()
        await finishAdoptingRebuiltDocument()
        analytics.track(.documentCreated(storage: .local))
    }

    public func writeRebuiltDocumentToTemporaryFile(_ data: Data) throws -> URL {
        try fileProvider.writeTemporaryCopy(data)
    }

    public func adoptRebuiltSharedFile(at url: URL) async throws {
        do {
            context = try await openAndLinkSharedFile(at: url) {}
        } catch {
            Logger.shared.error("[AutomergeStore] adopting the rebuilt shared file failed: \(error)")
            throw fileProvider.openError(from: error)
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
    /// Switches from `current` to `file`, which was just linked.
    ///
    /// When `file` can't be opened, the link goes back to what it was: the app keeps using `current`, and the next
    /// launch must not open the broken file.
    func switchToLinkedFile(
        _ file: SpaceFile,
        from current: DocumentContext,
        previousLink: URL?
    ) async throws -> DocumentContext {
        do {
            return try await lifecycle.switch(to: file, injecting: current.automergeDoc, existing: current)
        } catch {
            if let previousLink {
                do {
                    try fileProvider.link(previousLink)
                } catch {
                    Logger.shared.error("[AutomergeStore] linking the previous shared file again failed: \(error)")
                }
            } else {
                fileProvider.unlink()
            }
            throw error
        }
    }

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
        availability.sendIfChanged(.available)
        syncStatus.send(.synced)
    }

    /// Configures the store when no open was ever attempted.
    ///
    /// While an open is in progress, or after it failed or was cancelled, this throws
    /// `DocumentUnavailableError` instead. Retrying is up to the document open coordinator, so storage
    /// calls don't each start another open and another wait for iCloud.
    func ensureConfigured() async throws {
        guard !isConfigured else { return }
        guard availability.value == .closed else {
            throw DocumentUnavailableError(availability: availability.value)
        }
        Logger.shared.warning("[AutomergeStore] ensureConfigured: store not yet configured — triggering lazy configure")
        do {
            try await configure()
        } catch {
            throw DocumentUnavailableError(availability: availability.value)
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

        let reachedLimit = LockedFlag()
        let timer = timeLimit.map { limit in
            Task {
                try await Task.sleep(for: limit)
                reachedLimit.set()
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
            if reachedLimit.isSet {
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
        let onDownloading = { [availability] in availability.sendIfChanged(.opening(isDownloading: true)) }
        let (file, isShared) = try await fileProvider.currentFile(
            initialContents: DocumentSchema.makeEmptyDocument().save(),
            onDownloading: onDownloading
        )
        try Task.checkCancellation()
        Logger.shared.info("[AutomergeStore] opening document at: \(file.url.path)")
        context = try await lifecycle.open(file)
        Logger.shared.info("[AutomergeStore] document opened successfully")
        analytics.track(.documentOpened(storage: isShared ? .shared : .local))
    }

    /// Saves the open document.
    ///
    /// A file that keeps the changes on this device is written in the background: its provider can take many
    /// seconds, and the form the user saved waits for this call (ADR 0086). Any other file is written first.
    /// - Throws: `AutomergeStoreError.saveFailed` when the changes are neither kept nor written.
    func saveDocument() async throws {
        guard let ctx = context else { throw AutomergeStoreError.notConfigured }
        let isKept: Bool
        do {
            isKept = try ctx.file.keepChanges()
        } catch {
            Logger.shared.error("[AutomergeStore] keeping the changes to '\(ctx.fileURL.lastPathComponent)' failed: \(error)")
            analytics.trackError(layer: .automerge, error: AutomergeStoreError.saveFailed, operation: .save)
            throw AutomergeStoreError.saveFailed
        }
        guard isKept else {
            do {
                return try await writeDocument(of: ctx)
            } catch {
                analytics.trackError(layer: .automerge, error: error, operation: .save)
                throw error
            }
        }
        // A file that is behind stays reported as that until a write succeeds.
        if !isReportedBehind {
            syncStatus.send(.syncing)
        }
        writeSoon(ctx.session)
    }

    /// Writes the document to its file.
    ///
    /// When a conditional-write provider finds a newer remote file, the store merges it, publishes what
    /// it brought in, and writes again, up to `Constants.maxWriteRetries` times (ADR 0073). iCloud never
    /// reports a newer file.
    /// - Throws: `AutomergeStoreError.saveFailed` when it couldn't. The reason is logged; tracking is the caller's.
    func writeDocument(of ctx: DocumentContext) async throws {
        var retries = 0
        while true {
            let result: SpaceFileWriteResult
            do {
                result = try await ctx.file.write(expecting: ctx.session.version)
            } catch {
                Logger.shared.error("[AutomergeStore] writing '\(ctx.fileURL.lastPathComponent)' failed: \(error)")
                throw AutomergeStoreError.saveFailed
            }
            switch result {
            case .written(let version):
                ctx.session.version = version
                // Changes made during the write are written next.
                if isOpen(ctx), isReportedBehind || syncStatus.value == .syncing, !ctx.file.hasUnwrittenChanges {
                    syncStatus.send(.synced)
                }
                Logger.shared.debug("Saved Automerge document to disk")
                return
            case let .versionMismatch(contents, version):
                retries += 1
                guard retries <= Constants.maxWriteRetries else {
                    Logger.shared.error("[AutomergeStore] '\(ctx.fileURL.lastPathComponent)' kept changing remotely; giving up after \(Constants.maxWriteRetries) merges")
                    throw AutomergeStoreError.saveFailed
                }
                do {
                    if let changes = try ctx.document.applyRemoteContents(contents).changes {
                        publish(changes, mergedInto: ctx)
                    }
                } catch {
                    Logger.shared.error("[AutomergeStore] the newer remote '\(ctx.fileURL.lastPathComponent)' can't be merged: \(error)")
                    throw AutomergeStoreError.saveFailed
                }
                ctx.session.version = version
                Logger.shared.info("[AutomergeStore] merged a newer remote '\(ctx.fileURL.lastPathComponent)'; writing again")
            }
        }
    }

    /// Publishes what a write merged, unless the user has switched to another document since.
    func publish(
        _ changes: DocumentChanges,
        mergedInto ctx: DocumentContext
    ) {
        guard let context, context.automergeDoc === ctx.automergeDoc else { return }
        if !isOpen(ctx) {
            // The document has moved to another file, which has to get the changes too.
            context.file.setNeedsWrite()
        }
        externalChangesBroadcast.send(changes)
    }

    /// Reports that a background write failed (ADR 0086).
    ///
    /// Not a failed save for the caller: saving again would duplicate the entity. `syncStatus` says the file is
    /// behind instead. It is tracked once, not on every retry. A file the user has left has no status to change.
    func reportBehind(_ ctx: DocumentContext) {
        Logger.shared.warning("[AutomergeStore] '\(ctx.fileURL.lastPathComponent)' is behind; it is written later")
        if isOpen(ctx), isReportedBehind { return }
        analytics.trackError(layer: .automerge, error: AutomergeStoreError.saveFailed, operation: .save)
        if isOpen(ctx) {
            syncStatus.send(.error("The shared file isn't up to date"))
        }
    }

    /// Whether the store still uses the file of `ctx`. It is written once more after a switch to another one.
    func isOpen(_ ctx: DocumentContext) -> Bool {
        context?.session === ctx.session
    }

    var isReportedBehind: Bool {
        if case .error = syncStatus.value { true } else { false }
    }

    func sendSyncedIfWritten() {
        guard context?.file.hasUnwrittenChanges != true else { return }
        syncStatus.send(.synced)
    }

    /// Writes the document of `session` in the background, also when the user switches to another one meanwhile.
    func writeSoon(_ session: DocumentSession) {
        session.backgroundWrites.request { [weak self, weak session] in
            guard let self, let session, let document = session.document else { return }
            let ctx = DocumentContext(session: session, document: document)
            do {
                try await writeDocument(of: ctx)
            } catch {
                // `writeDocument` logged why; the file asks again.
                reportBehind(ctx)
            }
        }
    }

    /// Opens the existing file at `url` and links it once it opened. On failure nothing changes.
    func openAndLinkSharedFile(
        at url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> DocumentContext {
        let file = try await fileProvider.existingFile(at: url, onDownloading: onDownloading)
        let newContext = try await lifecycle.open(file)
        do {
            try fileProvider.link(url)
        } catch {
            await lifecycle.close(newContext)
            throw error
        }
        Logger.shared.info("Opened existing shared file: \(url.path)")
        return newContext
    }

    /// Moves the document at `url` into the local file when the user chooses local storage.
    ///
    /// Reads the file (waiting for the provider to download it if needed), writes its content to the
    /// local file and opens it there; only then closes the current document and removes the link.
    /// Nothing is written when the file can't be read: the error is thrown and the link is kept, so
    /// the move runs again on the next attempt. An existing local file is kept as a backup.
    func migrateToLocal(
        from url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> DocumentContext {
        let movedDocument: Document
        if let context, context.fileURL.standardizedFileURL == url.standardizedFileURL {
            movedDocument = context.automergeDoc
        } else {
            let file = try await fileProvider.existingFile(at: url, onDownloading: onDownloading)
            let opened = try await lifecycle.open(file)
            opened.session.mergeKeptCopies()
            await lifecycle.close(opened)
            Logger.shared.info("Loaded the shared document for migration from \(url.lastPathComponent)")
            movedDocument = opened.automergeDoc
        }
        let localFile = try fileProvider.replaceLocalFile(with: movedDocument.save(), keepingBackup: true)
        let newContext = try await lifecycle.switch(to: localFile, injecting: movedDocument, existing: context)
        fileProvider.unlink()
        Logger.shared.info("Migrated to local sandbox at \(localFile.url.path)")
        return newContext
    }

    /// Replaces the local file with a copy of the document at `url` and opens it there.
    ///
    /// Nothing of the previous space goes into the copy, and no backup of the local file stays. When the copy
    /// can't be opened the local file is put back.
    func replaceLocalDocument(
        withCopyOf url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> DocumentContext {
        let copiedDocument: Document
        if let context, context.fileURL.standardizedFileURL == url.standardizedFileURL {
            copiedDocument = context.automergeDoc
        } else {
            let file = try await fileProvider.existingFile(at: url, onDownloading: onDownloading)
            let opened = try await lifecycle.open(file)
            await lifecycle.close(opened)
            copiedDocument = opened.automergeDoc
        }
        let previousData = fileProvider.localFileContents()
        let newContext: DocumentContext
        do {
            let localFile = try fileProvider.replaceLocalFile(with: copiedDocument.save(), keepingBackup: false)
            newContext = try await lifecycle.switch(to: localFile, injecting: copiedDocument, existing: nil)
        } catch {
            fileProvider.restoreLocalFile(previousData)
            throw error
        }
        if let context {
            if context.fileURL.standardizedFileURL == newContext.fileURL.standardizedFileURL {
                // The same path as the copy: a late write of the previous document would bring its data back.
                await lifecycle.closeDiscardingChanges(context)
            } else {
                // The task keeps the shared file's access alive until pending changes are written.
                Task { [lifecycle] in await lifecycle.close(context) }
            }
        }
        fileProvider.unlink()
        Logger.shared.info("Replaced the local file with a copy of \(url.lastPathComponent)")
        return newContext
    }

    /// The open shared file can no longer be used: closes it without writing.
    func loseOpenSharedFile(_ ctx: DocumentContext, reason: DocumentOpenError) async {
        Logger.shared.error("[AutomergeStore] the open shared file can no longer be used: \(reason)")
        analytics.trackError(layer: .automerge, error: reason, operation: .open)
        context = nil
        isConfigured = false
        verifiedVersion = nil
        availability.sendIfChanged(.unavailable(reason))
        await lifecycle.closeDiscardingChanges(ctx)
    }

    /// Brings a freshly opened document up to date before observers read it.
    ///
    /// Creates missing collection maps and merges the conflict copies that offline edits on other
    /// devices left. Observers see what the merge brought in through `changesSinceLastReflected()`.
    func prepareOpenedDocument() async {
        guard let context else { return }
        let collectionsCreated = (try? DocumentSchema.ensureCollections(in: context.automergeDoc)) ?? false
        let conflictsMerged = lifecycle.resolveConflicts(in: context)
        guard collectionsCreated || conflictsMerged || context.file.hasUnwrittenChanges else { return }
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
        externalChangesBroadcast.send(DocumentCollection(rawValue: collection).map { .entities([$0: ids]) } ?? .all)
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
        get { userDefaultsStorage.value(forKey: Self.slowNextOpenKey) ?? false }
        set { userDefaultsStorage.set(newValue, forKey: Self.slowNextOpenKey) }
    }

    public func simulateFileProblemNow() async {
        guard let ctx = context else { return }
        context = nil
        isConfigured = false
        verifiedVersion = nil
        await lifecycle.closeDiscardingChanges(ctx)
        availability.sendIfChanged(.unavailable(.readFailed(description: "Simulated")))
    }

    private static var slowNextOpenKey: String { "dev.recovery.slowNextOpen" }

    private func applySimulatedFailure() async throws {
        if slowsNextOpen, fileProvider.hasLink {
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

// MARK: - LockedFlag

/// A flag set from one task and read from another.
private final class LockedFlag: @unchecked Sendable {
    // MARK: - Public Variables

    var isSet: Bool {
        lock.withLock { value }
    }

    // MARK: - Public Methods

    func set() {
        lock.withLock { value = true }
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var value = false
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
        externalChangesBroadcast.send(changes)
        Logger.shared.info("_test: simulated external change")
    }
}
#endif
