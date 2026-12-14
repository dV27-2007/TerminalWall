import Foundation
import CoreGraphics
import Darwin
func lockState() -> Bool? {
    guard let s = CGSessionCopyCurrentDictionary() as? [String: Any] else { return nil }
    if let owner = s["kCGSSessionUserIDKey"] as? NSNumber, owner.uint32Value != getuid() { return nil }
    if (s["kCGSSessionOnConsoleKey"] as? Bool) == false { return nil }
    if let value = s["CGSSessionScreenIsLocked"] as? Bool { return value }
    // The lock key may be absent when unlocked. Require the console user and completed login.
    if (s["kCGSSessionOnConsoleKey"] as? Bool) == true,
       (s["kCGSessionLoginDoneKey"] as? Bool) == true,
       (s["kCGSSessionUserIDKey"] as? NSNumber)?.uint32Value == getuid(),
       s["CGSSessionScreenIsLocked"] == nil { return false }
    return nil
}
func report(_ s:String) { print(s); fflush(stdout) }
func waitForUnlock(deadline: Double) -> Bool {
    var since:Double? = nil
    while ProcessInfo.processInfo.systemUptime < deadline {
        let now = ProcessInfo.processInfo.systemUptime
        if lockState() == false && CGDisplayIsAsleep(CGMainDisplayID()) == 0 {
            if since == nil { since=now }
            if let first=since, now-first >= 2 { return true }
        } else { since=nil }
        usleep(100_000)
    }
    return false
}
@main struct Main {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard args.isEmpty || args == ["--apply"] else { exit(2) }
        let apply = args == ["--apply"]
        // Avoid multiple independent calls from duplicate application instances.
        let dir = "/Users/Shared/TerminalWall-v1-\(getuid())"
        var info=stat()
        guard lstat(dir,&info)==0,(info.st_mode & S_IFMT)==S_IFDIR,info.st_uid==getuid(),(info.st_mode & 0o077)==0 else { report("Unsafe bridge; no action"); exit(2) }
        let fd = open(dir+"/lock-app.lease", O_CREAT | O_RDWR | O_NOFOLLOW, 0o600)
        guard fd>=0 else { report("Cannot open instance lease; no action"); exit(2) }
        guard flock(fd, LOCK_EX | LOCK_NB)==0 else { close(fd); report("Already running; no action"); exit(2) }
        defer { close(fd) }
        // At login, wait for the first stable, unlocked console session before arming.
        typealias Start = @convention(c) () -> Int32
        var start:Start? = nil
        if apply {
            guard let lib=dlopen("/System/Library/PrivateFrameworks/login.framework/login",RTLD_NOW|RTLD_LOCAL),
                  let sym=dlsym(lib,"SACScreenSaverStartNow") else { report("API unavailable. No action."); exit(2) }
            start=unsafeBitCast(sym,to:Start.self)
        }
        let deadline=Double.infinity
        report(apply ? "AGENT: one call per confirmed lock; no retries." : "DRY RUN: no system calls.")
        var cycle = 0
        while true {
            cycle += 1
            guard waitForUnlock(deadline:deadline) else { report("STOP: no confirmed unlock."); return }
            report("READY \(cycle): lock with Control + Command + Q")
            var gate=LockGate(); var fired=false
            while ProcessInfo.processInfo.systemUptime < deadline {
                if gate.observe(locked: lockState(),now:ProcessInfo.processInfo.systemUptime) == .fire {
                    guard lockState()==true, CGDisplayIsAsleep(CGMainDisplayID())==0 else {report("ABORT: lock changed or display asleep."); return}
                    report("CONFIRMED LOCK \(cycle)")
                    if let start=start {
                        let result=start()
                        report("RESULT: \(result) — no retry")
                        guard result==0 else {report("STOP: system call failed"); return}
                    } else { report("DRY RUN: would call once") }
                    fired=true; break
                }
                usleep(10_000)
            }
            guard fired else {report("STOP: timeout"); return}
        }
    }
}
