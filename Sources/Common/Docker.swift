import Foundation
func dockerExecutable()->String? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let paths = ["/opt/homebrew/bin/docker", "/usr/local/bin/docker", home.appendingPathComponent(".docker/bin/docker").path]
        return paths.first(where: { FileManager.default.isExecutableFile(atPath: $0) })
}
func docker(_ config: Settings.Docker) -> ([Box], String) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        guard let exe = dockerExecutable() else { return ([],"Docker CLI not found") }
        var endpoints: [(String,String)] = []
        let colima = home.appendingPathComponent(".colima")
        if config.autoDiscover, let dirs = try? FileManager.default.contentsOfDirectory(at: colima, includingPropertiesForKeys: nil) {
            for dir in dirs.sorted(by: { $0.path < $1.path }) {
                let sock = dir.appendingPathComponent("docker.sock").path
                if FileManager.default.fileExists(atPath: sock) { endpoints.append((dir.lastPathComponent,sock)) }
            }
        }
        // Prefer local Colima sockets; never query a remote Docker context.
        if config.autoDiscover && endpoints.isEmpty {
            let candidates = [home.appendingPathComponent(".docker/run/docker.sock").path,"/var/run/docker.sock"]
            if let sock = candidates.first(where: { FileManager.default.fileExists(atPath: $0) }) { endpoints.append(("local",sock)) }
        }
        for item in config.sockets {
            let path = NSString(string:item.path).expandingTildeInPath
            endpoints.append((item.name,path))
        }
        var seen=Set<String>()
        endpoints=endpoints.filter { (name,path) in
            (config.includeContexts.isEmpty || config.includeContexts.contains(name)) && seen.insert(path).inserted
        }
        endpoints=Array(endpoints.prefix(32))
        guard !endpoints.isEmpty else { return ([],"No local Docker socket") }
        var rows: [Box] = []; var ok = 0
        for (context,sock) in endpoints {
            guard let out = command(exe,["--host","unix://\(sock)","ps","--format","{{.Names}}\t{{.Status}}"], timeout: 2) else { continue }
            ok += 1
            for line in out.split(separator: "\n") {
                let f = line.split(separator: "\t", maxSplits: 1); if rows.count<1024 && f.count == 2 && !config.excludeContainers.contains(String(f[0])) { rows.append(Box(name:config.hideContainerNames ? "container-\(rows.count+1)" : String(f[0].prefix(512)),status:String(f[1].prefix(256)),context:String(context.prefix(80)))) }
            }
        }
        let state = ok == 0 ? "Docker unavailable · 0/\(endpoints.count) reachable" : ok == endpoints.count ? "\(rows.count) active · \(ok) engine(s)" : "\(rows.count) active · \(ok)/\(endpoints.count) engines reachable"
        return (rows,state)
    }


