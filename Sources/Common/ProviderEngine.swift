import Foundation
import Darwin

final class TerminalSession {
    private let directory:URL,resources:URL
    private var key="",lastAttempt=Date.distantPast
    init(resources:URL,directory:URL) {self.resources=resources;self.directory=directory}
    private func tmux(_ args:[String])->String? {
        guard let bin=findExecutable("tmux") else{return nil}
        let socket=terminalSocket(for:directory)
        guard (try? privateDirectory(socket.deletingLastPathComponent(),create:true)) != nil else{return nil}
        let result=CommandRunner.run(bin,["-S",socket.path,"-f",resources.appendingPathComponent("tmux.conf").path]+args,timeout:2,limit:512000,cleanupDescendants:false)
        return result.succeeded ? result.text:nil
    }
    func keepAlive() {
        let lease=directory.appendingPathComponent("lease")
        if FileManager.default.fileExists(atPath:lease.path) {renewRequest(lease)}
    }
    func sample(executable:String,arguments:[String],columns:Int,rows:Int,workingDirectory:String?=nil)->CommandResult {
        let newKey="\(workingDirectory ?? "")|\(executable)|\(arguments)|\(columns)|\(rows)"
        if key != newKey {stop();key=newKey}
        guard FileManager.default.isExecutableFile(atPath:executable),findExecutable("tmux") != nil else {return CommandResult(text:"",state:"Install tmux and select an executable",succeeded:false)}
        do {try privateDirectory(directory,create:true)} catch {return CommandResult(text:"",state:"Unsafe terminal directory",succeeded:false)}
        let lease=directory.appendingPathComponent("lease");renewRequest(lease)
        let capture=["capture-pane","-e","-p","-N","-t","widget:0.0"]
        var raw=tmux(capture)
        if raw == nil && Date().timeIntervalSince(lastAttempt)>2 {
            lastAttempt=Date()
            let argv=["/bin/sh",resources.appendingPathComponent("watchdog.sh").path,lease.path,resources.appendingPathComponent("btop-config").path,executable]+arguments
            // tmux accepts a shell command string. Quote every argument; never pass raw joined argv.
            let cwd=workingDirectory.map{["-c",$0]} ?? []
            _=tmux(["new-session","-d","-s","widget","-x","\(columns)","-y","\(rows)"]+cwd+[argv.map(shellQuote).joined(separator:" ")])
            raw=tmux(capture)
        }
        guard let raw=raw,raw.utf8.count<=512000,!raw.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return CommandResult(text:"",state:"Terminal starting or exited",succeeded:false)}
        return CommandResult(text:raw,state:"Live",succeeded:true)
    }
    func stop() {if FileManager.default.fileExists(atPath:directory.path) {_=tmux(["kill-server"]);try? FileManager.default.removeItem(at:directory);try? FileManager.default.removeItem(at:terminalSocket(for:directory).deletingLastPathComponent())};lastAttempt = .distantPast}
    deinit {stop()}
}
