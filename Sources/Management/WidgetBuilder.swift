import AppKit
import SwiftUI

enum CommandLineParser {
    // A lexer, never a shell. Quotes group arguments and backslash quotes one character.
    static func tokens(_ line:String)throws->[String] {
        var words=[String](),current="",quote:Character?,escape=false,began=false
        for c in line {
            if escape {current.append(c);escape=false;began=true;continue}
            if c=="\\" && quote != "'" {escape=true;continue}
            if let q=quote {
                if c==q {quote=nil} else {current.append(c)}
                continue
            }
            if c=="\"" || c=="'" {quote=c;began=true;continue}
            if c.isWhitespace {
                if began {words.append(current);current="";began=false}
                continue
            }
            if "|;&<>$".contains(c) || c.asciiValue==96 {throw ConfigError("Shell operators require explicit Shell mode. Quote literal characters.")}
            began=true;current.append(c)
        }
        guard quote==nil && !escape else{throw ConfigError("Close the quote or finish the escape.")}
        if began {words.append(current)}
        guard let command=words.first,!command.isEmpty else{throw ConfigError("Enter an executable and its arguments.")}
        return words
    }
    static func join(_ parts:[String])->String {
        parts.map{part in
            !part.isEmpty && part.allSatisfy{$0.isLetter || $0.isNumber || "/._-~:+=".contains($0)} ? part:shellQuote(part)
        }.joined(separator:" ")
    }
    static func resolve(_ line:String)throws->(String,[String]) {
        let words=try tokens(line),name=words[0]
        let path:String
        if name.hasPrefix("/") || name.hasPrefix("~/") {path=name}
        else if !name.contains("/"),let found=(name=="docker" ? dockerExecutable():findExecutable(name)) {path=found}
        else {throw ConfigError("Cannot find \(name). Install it or choose an absolute path in Advanced.")}
        if ["bash","sh","zsh","fish","dash","ksh"].contains(URL(fileURLWithPath:path).lastPathComponent),
           words.dropFirst().contains(where:{$0.hasPrefix("-") && $0.contains("c")}) {
            throw ConfigError("Use Shell mode for a shell expression,.")
        }
        return (path,Array(words.dropFirst()))
    }
}
struct CommandTemplate:Identifiable {
    var id:String {title}
    let title:String,line:String,help:String
    var terminal=false
    static let all:[Self]=[
        .init(title:"System Monitor",line:"btop",help:"Interactive CPU and memory monitor · btop + tmux",terminal:true),
        .init(title:"Lightweight Monitor",line:"htop",help:"Interactive process list · htop + tmux",terminal:true),
        .init(title:"System Information",line:"fastfetch",help:"System overview · fastfetch"),
        .init(title:"Running Containers",line:"docker ps",help:"Running containers · Docker CLI and local engine"),
        .init(title:"Disk Usage",line:"df -h",help:"Mounted volumes · macOS df"),
        .init(title:"Git Repository Status",line:"git status --short",help:"Changed files · Git and a repository working directory"),
        .init(title:"Kubernetes Pods",line:"kubectl get pods",help:"Pods in the current context · kubectl and a configured cluster"),
        .init(title:"Custom Python Script",line:"python3",help:"Choose a Python file · Python 3"),
        .init(title:"Custom Shell Script",line:"/bin/bash",help:"Choose a trusted script · macOS Bash")
    ]
}

final class TrialToken {
    private let lock=NSLock()
    private var stopped=false
    func cancel(){lock.lock();stopped=true;lock.unlock()}
    var cancelled:Bool {lock.lock();defer{lock.unlock()};return stopped}
}

enum CommandTrial {
    static func run(_ w:Widget,resources:URL,token:TrialToken)->CommandResult {
        func fail(_ msg:String)->CommandResult {CommandResult(text:"",state:msg,succeeded:false)}
        guard w.approved,w.needsCommand,(try? w.validate()) != nil else{return fail("Review the command first.")}
        let path=NSString(string:w.executable).expandingTildeInPath
        if token.cancelled {return fail("Cancelled")}
        if w.kind == .command {
            return CommandRunner.run(path,w.arguments,timeout:w.timeoutSeconds,limit:w.outputLimit,directory:w.expandedDirectory,cancelled:{token.cancelled})
        }
        guard findExecutable("tmux") != nil else{return fail("Install tmux to test a terminal.")}
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("tw-trial-"+UUID().uuidString)
        do {try privateDirectory(root,create:true)} catch {return fail(String(describing:error))}
        let terminal=TerminalSession(resources:resources,directory:root)
        defer{terminal.stop()}
        let deadline=ProcessInfo.processInfo.systemUptime+w.timeoutSeconds
        while !token.cancelled && ProcessInfo.processInfo.systemUptime<deadline {
            let result=terminal.sample(executable:path,arguments:w.arguments,columns:w.columns,rows:w.rows,workingDirectory:w.expandedDirectory)
            if result.succeeded {
                if result.text.utf8.count>w.outputLimit {return fail("Output limit exceeded")}
                return CommandResult(text:result.text,state:"PTY frame captured · test session closed",succeeded:true)
            }
            if !result.state.contains("starting") {return result}
            Thread.sleep(forTimeInterval:0.08)
        }
        return fail(token.cancelled ? "Cancelled":"No PTY frame before timeout. Check the tool and working directory.")
    }
}

final class WidgetBuilder:ObservableObject,Identifiable {
    enum Mode:String,CaseIterable {case simple="Simple",advanced="Advanced",shell="Shell"}
    let id=UUID()
    let editing:Bool
    @Published var item:Widget
    @Published var mode:Mode = .simple
    @Published var line=""
    @Published var shell=""
    @Published var kindName=""
    @Published var template=""
    @Published var notice=""
    @Published var result:CommandResult?
    @Published var running=false
    private var token:TrialToken?
    static let trials=DispatchGroup()
    deinit {token?.cancel()}
    private var approvedKey:String?
    private var testKey:String?
    private var lock:Bool
    static let choices:[(String,WidgetKind,WidgetPresentation?)]=[
        ("Digital Clock",.clock,nil),("Analog Clock",.clock,.dial),("Date",.date,nil),("Calendar",.date,.month),
        ("Text / Notes",.text,nil),("CPU Usage",.cpu,nil),("Memory Usage",.memory,nil),("Disk Usage",.disk,nil),("Battery",.battery,nil),("System Metrics",.metrics,nil),("Docker",.docker,nil),
        ("Terminal Application",.terminal,nil),("Custom Command",.command,nil),("Custom Script",.command,nil)]
    init(item existing:Widget?,lock:Bool) {
        editing=existing != nil;item=existing ?? Widget.make(.clock);self.lock=lock
        if let w=existing {
            kindName=w.kind == .terminal ? "Terminal Application":"Custom Command"
            line=CommandLineParser.join([w.executable]+w.arguments)
            if w.approved {approvedKey=w.providerKey}
            if w.executable=="/bin/bash",w.arguments.count==2,w.arguments.first=="-c" {
                mode = .shell;shell=w.arguments[1]
            } else {mode = .advanced}
        } else {choose("Digital Clock")}
    }
    func choose(_ title:String) {
        guard let entry=Self.choices.first(where:{$0.0==title}) else{return}
        cancel();kindName=title
        var w=Widget.make(entry.1)
        w.presentation=entry.2;w.name=title;w.desktop = !lock;w.lock=lock
        if entry.2 != nil {w.frame=LayoutRect(x:0.08,y:0.1,width:0.25,height:0.4);w.lockFrame=LayoutRect(x:0.06,y:0.32,width:0.24,height:0.38)}
        if entry.1 == .text {w.text="Your note"}
        if entry.1 == .terminal {w.frame=LayoutRect(x:0.05,y:0.1,width:0.52,height:0.54)}
        if entry.1 == .command {w.frame=LayoutRect(x:0.06,y:0.12,width:0.5,height:0.32)}
        if [.cpu,.disk,.memory,.battery].contains(entry.1){w.frame=LayoutRect(x:0.06,y:0.15,width:0.32,height:0.09)}
        item=w;mode = .simple;result=nil;notice="";template="";approvedKey=nil;testKey=nil;shell=""
        line=entry.1 == .terminal ? "btop":title=="Custom Script" ? "python3":""
    }
    func use(_ t:CommandTemplate) {
        choose(t.terminal ? "Terminal Application":t.title.hasSuffix("Script") ? "Custom Script":"Custom Command")
        template=t.title;line=t.line;item.name=t.title
    }
    func changeMode(_ new:Mode) {
        if new == .advanced && mode == .simple {
            if let parsed=try? CommandLineParser.resolve(line) {item.executable=parsed.0;item.arguments=parsed.1}
            else if let raw=try? CommandLineParser.tokens(line) {item.executable=raw[0];item.arguments=Array(raw.dropFirst())}
            else {item.executable="";item.arguments=[]}
        } else if new == .simple && mode == .advanced {line=CommandLineParser.join([item.executable]+item.arguments)}
        mode=new;notice=""
    }
    func candidate()throws->Widget {
        var w=item
        if w.needsCommand {
            switch mode {
            case .simple:(w.executable,w.arguments)=try CommandLineParser.resolve(line)
            case .advanced:
                if ["bash","sh","zsh","fish","dash","ksh"].contains(URL(fileURLWithPath:w.executable).lastPathComponent),
                   w.arguments.first.map({$0.hasPrefix("-") && $0.contains("c")}) == true,
                   !editing {throw ConfigError("Use Shell mode for shell expressions.")}
            case .shell:
                guard !shell.isEmpty else{throw ConfigError("Enter a shell expression.")}
                w.executable="/bin/bash";w.arguments=["-c",shell]
            }
            if w.kind == .command && ["btop","htop"].contains(URL(fileURLWithPath:w.executable).lastPathComponent) {
                throw ConfigError("Select Terminal · tmux for this interactive application.")
            }
            guard FileManager.default.isExecutableFile(atPath:NSString(string:w.executable).expandingTildeInPath) else{throw ConfigError("Executable not found or not executable.")}
            if let dir=w.expandedDirectory {
                var folder:ObjCBool=false
                guard FileManager.default.fileExists(atPath:dir,isDirectory:&folder),folder.boolValue else{throw ConfigError("Choose an existing working directory.")}
            }
            if kindName=="Custom Script" && mode != .shell && w.arguments.isEmpty && ["bash","sh","python3"].contains(URL(fileURLWithPath:w.executable).lastPathComponent) {throw ConfigError("Choose a script file.")}
            w.approved=true
            if w.providerKey != approvedKey {w.approved=false}
        }
        try w.validate()
        return w
    }
    func confirm(_ widget:Widget,testing:Bool)->Widget? {
        var w=widget
        if !w.needsCommand || (!testing && w.approved){return w}
        let alert=NSAlert()
        alert.messageText=testing ? "Run this command now?":"Allow this command on Apply?"
        let expression=["bash","sh","zsh","dash","fish","ksh"].contains(URL(fileURLWithPath:w.executable).lastPathComponent) && w.arguments.contains(where:{$0.hasPrefix("-") && $0.contains("c")})
        let target=mode == .shell || expression ? "This executes a shell expression. ":""
        alert.informativeText=target+"This program runs as your macOS user and can modify files or access the network.\n\n\(w.executable)\nArguments: \(w.arguments)\nDirectory: \(w.expandedDirectory ?? "Default")\n\(w.lock ? "Visible on Lock Screen.":"")"
        alert.addButton(withTitle:testing ? "Test Once":"Approve")
        alert.addButton(withTitle:"Cancel")
        if testing {alert.addButton(withTitle:"Test and Approve")}
        let answer=alert.runModal()
        guard answer == .alertFirstButtonReturn || answer == .alertThirdButtonReturn else{return nil}
        w.approved=true
        if !testing || answer == .alertThirdButtonReturn {approvedKey=w.providerKey}
        return w
    }
    func cancel(){token?.cancel();token=nil;running=false}
    func test(){
        do {guard let w=try confirm(candidate(),testing:true) else{return};start(w)}
        catch {notice=String(describing:error)}
    }
    func start(_ w:Widget){
        cancel();let task=TrialToken();token=task;notice="";running=true;result=nil;testKey=w.providerKey
        let resources=Bundle.main.resourceURL!.appendingPathComponent("Runtime")
        DispatchQueue.global(qos:.userInitiated).async(group:Self.trials) { [weak self] in
            let output=CommandTrial.run(w,resources:resources,token:task)
            DispatchQueue.main.async { [weak self] in
                guard let self=self,self.token === task else{return}
                self.result=output;self.running=false;self.token=nil
            }
        }
    }
    var currentResult:CommandResult? {
        guard let result,var w=try? candidate() else{return nil}
        w.approved=true;return w.providerKey==testKey ? result:nil
    }
    func pickFile(_ purpose:String) {
        let panel=NSOpenPanel();panel.canChooseDirectories=purpose=="directory";panel.canChooseFiles = !panel.canChooseDirectories
        guard panel.runModal() == .OK,let path=panel.url?.path else{return}
        switch purpose {
        case "directory":item.workingDirectory=path
        case "script":
            if mode == .advanced {item.arguments=[path]+Array(item.arguments.dropFirst())}
            else {line=CommandLineParser.join([(try? CommandLineParser.tokens(line).first) ?? "python3",path])}
        default:item.executable=path
        }
    }
}
