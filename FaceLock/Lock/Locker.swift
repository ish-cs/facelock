import Foundation
import os

/// Locks the screen. Primary path is the private login.framework symbol that
/// real lock utilities use; falls back to pmset if it is ever unavailable.
enum Locker {
    private static let logger = Logger(subsystem: "com.ishaanpandey.facelock", category: "locker")
    private typealias LockFn = @convention(c) () -> Int32

    @discardableResult
    static func lock() -> Bool {
        if lockViaLoginFramework() {
            logger.info("screen locked via SACLockScreenImmediate")
            return true
        }
        logger.error("private lock symbol unavailable; falling back to pmset")
        return lockViaPmset()
    }

    private static func lockViaLoginFramework() -> Bool {
        let paths = [
            "/System/Library/PrivateFrameworks/login.framework/login",
            "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login",
        ]
        for path in paths {
            // Intentionally not dlclose-ing: the call returns before the lock
            // animation completes and the process is long-lived anyway.
            guard let handle = dlopen(path, RTLD_NOW),
                  let sym = dlsym(handle, "SACLockScreenImmediate") else { continue }
            let fn = unsafeBitCast(sym, to: LockFn.self)
            _ = fn()
            return true
        }
        return false
    }

    private static func lockViaPmset() -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        task.arguments = ["displaysleepnow"]
        do {
            try task.run()
            task.waitUntilExit()
            return task.terminationStatus == 0
        } catch {
            logger.error("pmset fallback failed: \(error.localizedDescription)")
            return false
        }
    }
}
