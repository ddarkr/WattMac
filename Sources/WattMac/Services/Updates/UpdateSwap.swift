import Foundation

struct UpdateSwap {
    enum Failure: Error {
        case invalidLocation, changed, busy, exchange, handoff
    }

    struct Identity: Codable, Equatable {
        let device: dev_t
        let inode: ino_t

        init(_ directory: URL, privateOnly: Bool = false) throws {
            let descriptor = open(directory.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW_ANY)
            guard descriptor >= 0 else { throw Failure.invalidLocation }
            defer { close(descriptor) }
            try self.init(descriptor, privateOnly: privateOnly)
        }

        init(_ descriptor: Int32, privateOnly: Bool) throws {
            var info = stat()
            guard fstat(descriptor, &info) == 0,
                  !privateOnly || (info.st_uid == geteuid() && info.st_mode & 0o777 == 0o700)
            else { throw Failure.invalidLocation }
            device = info.st_dev
            inode = info.st_ino
        }
    }

    struct Ticket: Codable, Equatable {
        let id: UUID
        let staging: Identity
        let old: Identity
        let new: Identity
    }

    let installed: URL
    let staged: URL
    let ticket: Ticket
    private var staging: URL { staged.deletingLastPathComponent() }

    static func directory(for id: UUID, beside app: URL) -> URL {
        app.deletingLastPathComponent().appendingPathComponent(".WattMac-update-\(id.uuidString)", isDirectory: true)
    }

    init(installed: URL, staged: URL) throws {
        let directory = staged.deletingLastPathComponent()
        guard installed.isFileURL, installed.pathExtension == "app", staged.isFileURL,
              staged.lastPathComponent == "WattMac.app",
              let id = UUID(uuidString: String(directory.lastPathComponent.suffix(36))),
              directory.path == Self.directory(for: id, beside: installed).path else { throw Failure.invalidLocation }
        self.installed = installed
        self.staged = staged
        ticket = try Ticket(id: id, staging: Identity(directory, privateOnly: true),
                            old: Identity(installed), new: Identity(staged))
    }

    func exchange(restoring: Bool = false) throws {
        let parent = open(installed.deletingLastPathComponent().path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY)
        guard parent >= 0 else { throw Failure.invalidLocation }
        defer { close(parent) }
        let stage = open(staging.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY)
        guard stage >= 0 else { throw Failure.invalidLocation }
        defer { close(stage) }
        guard try Identity(stage, privateOnly: true) == ticket.staging else { throw Failure.changed }
        try validate(swapped: restoring)
        guard renameatx_np(parent, installed.lastPathComponent, stage, "WattMac.app", UInt32(RENAME_SWAP)) == 0
        else { throw Failure.exchange }
    }

    func removeMarker(pid: pid_t) {
        let stage = open(staging.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY)
        guard stage >= 0 else { return }
        defer { close(stage) }
        guard (try? Identity(stage, privateOnly: true)) == ticket.staging else { return }
        unlinkat(stage, "ready-\(pid)", 0)
    }

    private func validate(swapped: Bool) throws {
        guard try Identity(staging, privateOnly: true) == ticket.staging,
              try Identity(installed) == (swapped ? ticket.new : ticket.old),
              try Identity(staged) == (swapped ? ticket.old : ticket.new) else { throw Failure.changed }
    }

    // Only the original pair can be discarded, and only after launch or a completed restore.
    func discardStaged(swapped: Bool) throws {
        try validate(swapped: swapped)
        try FileManager.default.removeItem(at: staged)
        rmdir(staging.path)
    }
}
