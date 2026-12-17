import AppKit
import Darwin

/// Keeps exactly one Vitals process alive. The lock is held for the lifetime
/// of the process; a second launch asks the running instance to show itself
/// and then exits.
enum SingleInstance {
    static let activateNotification = Notification.Name("com.vitals.menubar.activate")

    private static var lockDescriptor: Int32 = -1

    static func acquire() -> Bool {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Application Support")

        let directory = support.appendingPathComponent("Vitals", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        let path = directory.appendingPathComponent("instance.lock").path
        let descriptor = open(path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else {
            /* If the lock file cannot be created, fail open rather than
               preventing the app from launching at all. */
            return true
        }

        if flock(descriptor, LOCK_EX | LOCK_NB) == 0 {
            lockDescriptor = descriptor
            return true
        }

        close(descriptor)
        return false
    }

    static func notifyExisting() {
        DistributedNotificationCenter.default().postNotificationName(
            activateNotification,
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )
    }
}
