import Foundation

struct Settings: Codable {
    struct Theme: Codable {
        var background = "#141414", accent = "#74C29D", muted = "#848A86", foreground = "#D5D5D5"
        var font = "Menlo-Regular", boldFont = "Menlo-Bold"
        var ansiPalette: [String]? = nil
    }
    struct Terminal: Codable, Equatable {
        var columns = 84, rows = 28, refreshSeconds = 1.0
        // Optional fields keep beta.1 JSON readable. Custom commands run only as the current user.
        var provider: String? = "btop"
        var executable: String? = ""
        var arguments: [String]? = []
        var label: String? = "Terminal"
        var isCustom: Bool { provider == "command" }
        var displayName: String { isCustom ? (label ?? "Terminal") : "btop" }
        func argv(btop: String?) -> [String]? {
            if !isCustom { return btop.map { [$0] } }
            guard let executable = executable, !executable.isEmpty else { return nil }
            return [NSString(string:executable).expandingTildeInPath] + (arguments ?? [])
        }
    }
    struct Desktop: Codable {
        var showBtop = true, showDocker = true, showClock = true, showHost = true
        // A replacement for the Docker panel; never copied to the lock screen.
        var panelProvider: String? = "docker"
        var panelExecutable: String? = ""
        var panelArguments: [String]? = []
        var panelTitle: String? = "Custom panel"
        var x = 0.025, width = 0.38, top = 0.065, bottom = 0.075, maxFont = 16.0
        var clockCenter = 0.5, clockWidth = 0.17, clockTop = 0.065, clockSize = 46.0
        var dockerRows = 8, dockerSeconds = 20.0, pageSeconds = 20.0
        var title = "terminalwall / system monitor", locale = "en_GB", timeFormat = "HH:mm", dayFormat = "EEEE", dateFormat = "dd MMMM yyyy"
    }
    struct Lock: Codable {
        var showBtop = false, showDocker = false, showTitle = true
        var allowCustomTerminal: Bool? = false
        var title = "terminalwall / system monitor"
        var top = 0.28, bottom = 0.19, width = 0.92, stretch = 1.18, maxFont = 28.0
        var dockerRows = 6, dockerSeconds = 10.0, pageSeconds = 12.0
    }
    struct Socket: Codable { var name: String; var path: String }
    struct Docker: Codable {
        var autoDiscover = true
        var sockets: [Socket] = []
        var includeContexts: [String] = [], excludeContainers: [String] = []
        var hideContainerNames = false
    }
    var schemaVersion: Int? = 3
    var widgets: [Widget]? = nil
    var commandsApproved: Bool? = true
    var theme = Theme(), terminal = Terminal(), desktop = Desktop(), lock = Lock(), docker = Docker()
    var lockTerminalVisible: Bool { lock.showBtop && (!terminal.isCustom || lock.allowCustomTerminal == true) }
    var desktopCustomPanel: Bool { desktop.panelProvider == "command" }
    static func defaultURL(uid: UInt32) -> URL { RuntimePaths.current.config }
    static func load(_ url: URL) -> Settings {
        do { return try read(url) } catch { NSLog("TerminalWall config: %@; using defaults", String(describing:error)); return Settings() }
    }
    static func read(_ url: URL) throws -> Settings {
        let data = try Data(contentsOf:url)
        guard data.count <= 512_000 else { throw ConfigError("Config exceeds 512 KB") }
        let value = try JSONDecoder().decode(Settings.self,from:data)
        try value.validate(); return value
    }
    func validate() throws {
        guard schemaVersion == nil || (1...3).contains(schemaVersion!) else { throw ConfigError("Unsupported schema version") }
        if let widgets=widgets {
            guard widgets.count <= 64, Set(widgets.map(\.id)).count == widgets.count else {throw ConfigError("Widget IDs must be unique; maximum 64 widgets")}
            try widgets.forEach { try $0.validate() }
        }
        if let colors=theme.ansiPalette { guard colors.count == 16, colors.allSatisfy({RGB.hex($0) != nil}) else {throw ConfigError("ANSI palette requires 16 #RRGGBB colors")} }
        func check(_ ok: Bool, _ message: String) throws { if !ok { throw ConfigError(message) } }
        func range(_ n: Double, _ low: Double, _ high: Double) -> Bool { n.isFinite && n >= low && n <= high }
        for color in [theme.background,theme.accent,theme.muted,theme.foreground] { try check(RGB.hex(color) != nil,"Theme colors must be #RRGGBB") }
        try check(!theme.font.isEmpty && !theme.boldFont.isEmpty,"Font names cannot be empty")
        try check((72...200).contains(terminal.columns) && (24...80).contains(terminal.rows),"Terminal size: 72–200 columns, 24–80 rows")
        try check(range(terminal.refreshSeconds,0.5,5),"Refresh: 0.5–5 seconds")
        func checkCommand(_ path: String?, _ args: [String]?, _ title: String?) throws {
            let p = path ?? "", a = args ?? [], t = title ?? "Terminal"
            try check((p.hasPrefix("/") || p.hasPrefix("~/")) && p.count <= 1024 && !p.unicodeScalars.contains { $0.value < 32 }, "Command executable must be an absolute or ~/ path")
            try check(a.count <= 32 && a.allSatisfy { $0.utf8.count <= 2048 && !$0.unicodeScalars.contains { $0.value == 0 || $0.value == 10 || $0.value == 13 } }, "Invalid command arguments")
            try check(t.count <= 80 && !t.unicodeScalars.contains { $0.value < 32 }, "Invalid command label")
        }
        try check(["btop","command"].contains(terminal.provider ?? "btop"), "Unknown terminal provider")
        try check(["docker","command"].contains(desktop.panelProvider ?? "docker"), "Unknown panel provider")
        if terminal.isCustom { try checkCommand(terminal.executable,terminal.arguments,terminal.label) }
        if desktopCustomPanel { try checkCommand(desktop.panelExecutable,desktop.panelArguments,desktop.panelTitle) }
        try check(range(desktop.x,0,0.9) && range(desktop.width,0.1,1) && desktop.x+desktop.width <= 1.000001,"Desktop monitor must fit screen")
        try check(range(desktop.top,0,0.7) && range(desktop.bottom,0,0.7) && desktop.top+desktop.bottom < 0.85,"Desktop vertical margins too large")
        try check(range(desktop.clockCenter,0,1) && range(desktop.clockWidth,0.05,1) && desktop.clockCenter-desktop.clockWidth/2 >= -0.000001 && desktop.clockCenter+desktop.clockWidth/2 <= 1.000001 && range(desktop.clockTop,0,0.75),"Clock zone must fit screen")
        try check(range(desktop.maxFont,4,72) && range(lock.maxFont,4,72) && range(desktop.clockSize,8,120),"Invalid font size")
        try check(range(lock.top,0.2,0.65) && range(lock.bottom,0.12,0.55) && lock.top+lock.bottom <= 0.8 && range(lock.width,0.2,0.98) && range(lock.stretch,0.7,1.5),"Lock geometry outside reserved safe bounds")
        try check((1...20).contains(desktop.dockerRows) && (1...20).contains(lock.dockerRows),"Docker rows: 1–20")
        for seconds in [desktop.dockerSeconds,lock.dockerSeconds,desktop.pageSeconds,lock.pageSeconds] { try check(range(seconds,2,300),"Docker/page interval: 2–300 seconds") }
        try check(docker.sockets.count <= 16 && docker.sockets.allSatisfy { !$0.name.isEmpty && $0.name.count<=80 && $0.path.count<=1024 && ($0.path.hasPrefix("/") || $0.path.hasPrefix("~/")) && !$0.path.contains("\n") },"Use named absolute or ~/ local socket paths (max 16)")
        for s in [desktop.title,lock.title,desktop.locale,desktop.timeFormat,desktop.dayFormat,desktop.dateFormat] { try check(s.count <= 120 && !s.contains("\n"),"Title/date format too long or multiline") }
    }
}
struct ConfigError: Error, CustomStringConvertible { let description: String; init(_ s:String){description=s} }
extension RGB {
    static func hex(_ s:String) -> RGB? {
        guard s.count == 7, s.first == "#", s.dropFirst().utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }), let n=Int(s.dropFirst(),radix:16), n>=0 && n<=0xffffff else{return nil}
        return RGB(n>>16,(n>>8)&255,n&255)
    }
}
