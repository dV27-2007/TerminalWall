import Foundation

struct LayoutRect: Codable, Equatable {
    var x=0.05, y=0.1, width=0.4, height=0.3
    func clamped() -> LayoutRect {
        let w=min(1,max(0.03,width)), h=min(1,max(0.03,height))
        return LayoutRect(x:min(1-w,max(0,x)),y:min(1-h,max(0,y)),width:w,height:h)
    }
    var valid: Bool { [x,y,width,height].allSatisfy(\.isFinite) && x>=0 && y>=0 && width>=0.03 && height>=0.03 && x+width<=1.000001 && y+height<=1.000001 }
}
enum WidgetKind: String, Codable, CaseIterable {
    case terminal, command, text, clock, date, metrics, docker
    var title:String {switch self {case .terminal:return "Terminal / TUI";case .command:return "Command output";case .text:return "Static text";case .clock:return "Clock";case .date:return "Date";case .metrics:return "System metrics";case .docker:return "Docker"}}
    var symbol:String {switch self {case .terminal:return "terminal";case .command:return "text.alignleft";case .text:return "textformat";case .clock:return "clock";case .date:return "calendar";case .metrics:return "gauge.with.dots.needle.33percent";case .docker:return "shippingbox"}}
    var summary:String {switch self {case .terminal:return "A live PTY for btop, htop and your own terminal apps. Requires tmux.";case .command:return "Run an approved executable with literal arguments at an interval.";case .text:return "Your notes, headings or reminders. No external dependency.";case .clock:return "A live clock with your own time format.";case .date:return "A date formatted for your locale.";case .metrics:return "Local load averages, memory capacity, CPU count and uptime.";case .docker:return "Monitor local Docker engines and Colima profiles."}}
}
enum ProductInfo {static let version="1.0.0-rc.1"}

struct Widget: Codable, Equatable, Identifiable {
    var id=UUID().uuidString, name="Text", kind=WidgetKind.text, enabled=true
    var desktop=true, lock=false
    var frame=LayoutRect(), lockFrame=LayoutRect(x:0.1,y:0.3,width:0.8,height:0.35)
    var font="Menlo-Regular", fontSize=16.0, foreground="#D5D5D5", background="#141414"
    var opacity=1.0, padding=8.0, alignment="left", refreshSeconds=5.0
    var borderColor="#74C29D", borderWidth=0.0, cornerRadius=0.0
    var text="Hello, desktop", format="HH:mm:ss", executable="", arguments:[String]=[]
    var approved=false, timeoutSeconds=3.0, outputLimit=65536, columns=84, rows=28
    var needsCommand:Bool {kind == .terminal || kind == .command}
    var providerKey:String { "\(kind.rawValue)|\(executable)|\(arguments)|\(columns)|\(rows)|\(timeoutSeconds)|\(outputLimit)|\(approved)" }
    func validate() throws {
        func check(_ ok:Bool,_ message:String) throws { if !ok {throw ConfigError("\(name): \(message)")} }
        try check(!id.isEmpty && id.count<=80 && id.allSatisfy {$0.isLetter || $0.isNumber || $0 == "-"},"invalid ID")
        try check(!name.isEmpty && name.count<=80,"name must contain 1–80 characters")
        try check(frame.valid && lockFrame.valid,"layout must fit within the screen")
        try check(!font.isEmpty && font.count<=100,"invalid font")
        for color in [foreground,background,borderColor] {try check(RGB.hex(color) != nil,"colors must be #RRGGBB")}
        for (n,a,b) in [(fontSize,4.0,120.0),(opacity,0,1),(padding,0,80),(refreshSeconds,0.5,3600),(borderWidth,0,10),(cornerRadius,0,80),(timeoutSeconds,0.1,30)] { try check(n.isFinite && n>=a && n<=b,"numeric property out of range") }
        try check(["left","center","right"].contains(alignment),"invalid alignment")
        try check((1024...262144).contains(outputLimit) && (20...240).contains(columns) && (5...100).contains(rows),"invalid output or terminal size")
        try check(text.utf8.count<=32768 && format.count<=120 && arguments.count<=64,"text, format or argument limit exceeded")
        if needsCommand {
            try check(executable.hasPrefix("/") || executable.hasPrefix("~/"),"choose an absolute executable path")
            try check(executable.utf8.count<=1024 && !executable.unicodeScalars.contains {$0.value<32},"invalid executable")
            try check(arguments.allSatisfy {$0.utf8.count<=2048 && !$0.unicodeScalars.contains {$0.value==0}},"invalid arguments")
        }
    }
    static func make(_ kind:WidgetKind) -> Widget {
        var w=Widget();w.kind=kind;w.name=kind.title
        if kind == .terminal {w.executable=findExecutable("btop") ?? "/opt/homebrew/bin/btop";w.refreshSeconds=1}
        if kind == .command {w.executable="/usr/bin/uptime"}
        if kind == .clock {w.fontSize=46;w.frame=LayoutRect(x:0.42,y:0.08,width:0.22,height:0.15);w.refreshSeconds=1}
        if kind == .date {w.format="EEEE, dd MMMM yyyy"}
        return w
    }
}
struct WidgetSample: Codable, Equatable { var date:Date; var text:String; var state:String; var providerKey:String;var error:Bool?=nil }
struct WidgetSnapshot: Codable { var date:Date; var samples:[String:WidgetSample]; var configuration:String }
struct SnapshotFreshness {
    static func isFresh(_ date:Date, interval:Double, now:Date=Date()) -> Bool {
        let age=now.timeIntervalSince(date);return age >= -2 && age <= max(5,interval*3)
    }
}
extension Settings {
    // Classic remains the original renderer until the user explicitly enters widget layout mode.
    func editableWidgets() -> [Widget] {
        if let widgets=widgets {return widgets}
        var terminal=Widget.make(.terminal);terminal.name=self.terminal.displayName;terminal.frame=LayoutRect(x:desktop.x,y:desktop.top,width:desktop.width,height:0.58)
        terminal.enabled=desktop.showBtop || lockTerminalVisible;terminal.desktop=desktop.showBtop;terminal.lock=lockTerminalVisible
        terminal.executable=self.terminal.isCustom ? self.terminal.executable ?? "" : findExecutable("btop") ?? "/opt/homebrew/bin/btop"
        terminal.arguments=self.terminal.arguments ?? [];terminal.approved = !self.terminal.isCustom || commandsApproved != false
        terminal.refreshSeconds=self.terminal.refreshSeconds;terminal.columns=self.terminal.columns;terminal.rows=self.terminal.rows
        var panel=Widget.make(desktopCustomPanel ? .command : .docker);panel.frame=LayoutRect(x:desktop.x,y:0.68,width:desktop.width,height:0.24)
        panel.desktop=desktop.showDocker;panel.lock=lock.showDocker && !desktopCustomPanel;panel.refreshSeconds=desktop.dockerSeconds
        if desktopCustomPanel {panel.executable=desktop.panelExecutable ?? "";panel.arguments=desktop.panelArguments ?? [];panel.approved=commandsApproved != false}
        var clock=Widget.make(.clock);clock.desktop=desktop.showClock;clock.frame=LayoutRect(x:desktop.clockCenter-desktop.clockWidth/2,y:desktop.clockTop,width:desktop.clockWidth,height:0.2);clock.format=desktop.timeFormat
        terminal.lockFrame=LayoutRect(x:0.08,y:0.29,width:0.84,height:0.35);panel.lockFrame=LayoutRect(x:0.08,y:0.65,width:0.84,height:0.15)
        return [terminal,panel,clock]
    }
    func sanitizedImport() -> Settings {
        var copy=self;copy.commandsApproved=false;copy.lock.allowCustomTerminal=false
        if copy.terminal.isCustom {copy.desktop.showBtop=false;copy.lock.showBtop=false}
        if copy.desktopCustomPanel {copy.desktop.showDocker=false}
        copy.widgets=widgets?.map {var w=$0;w.approved=false;if w.needsCommand {w.enabled=false;w.lock=false};return w}
        return copy
    }
}
func findExecutable(_ name:String)->String? { ["/opt/homebrew/bin/","/usr/local/bin/","/usr/bin/","/bin/"].map{$0+name}.first{FileManager.default.isExecutableFile(atPath:$0)} }

extension Settings {
    static func starter() -> Settings {
        var s=Settings();s.desktop.showBtop=false;s.desktop.showDocker=false;s.desktop.showHost=false
        var heading=Widget.make(.text);heading.id="starter-heading";heading.name="Welcome";heading.text="YOUR DESKTOP. YOUR TOOLS.\n\nBuild a workspace that stays in view.\nAdd a widget to make it yours.";heading.fontSize=22;heading.frame=LayoutRect(x:0.06,y:0.13,width:0.49,height:0.26);heading.padding=16;heading.borderWidth=1;heading.cornerRadius=12
        var clock=Widget.make(.clock);clock.id="starter-clock";clock.name="Local time";clock.frame=LayoutRect(x:0.65,y:0.13,width:0.29,height:0.15);clock.alignment="center"
        var date=Widget.make(.date);date.id="starter-date";date.frame=LayoutRect(x:0.65,y:0.30,width:0.29,height:0.10);date.fontSize=16;date.alignment="center"
        var metrics=Widget.make(.metrics);metrics.id="starter-metrics";metrics.frame=LayoutRect(x:0.06,y:0.48,width:0.49,height:0.23);metrics.refreshSeconds=5;metrics.padding=16;metrics.borderWidth=1;metrics.cornerRadius=12
        s.widgets=[heading,clock,date,metrics];return s
    }
}
