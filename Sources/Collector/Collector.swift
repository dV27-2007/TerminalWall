import Foundation
import AppKit
import CoreGraphics
import Darwin

var settings=Settings()
struct CollectorHealth:Codable {var date:Date;var configurationError:String?;var jobs:Int;var active:Bool}
final class Collector {
    let shared:URL,resources:URL
    let watcher=ConfigurationWatcher()
    var timer:Timer?,jobs=Set<String>(),samples:[String:WidgetSample]=[:],next:[String:Date]=[:]
    var sessions:[String:TerminalSession]=[:],observers:[NSObjectProtocol]=[]
    var locked=false,sleeping=false,lastHeartbeat=Date.distantPast,lastConfigPoll=Date.distantPast
    var lastTerminalState:String?
    var lastSession=Date.distantPast,observedLock=false
    var revision=0,stopping=false
    let work=DispatchQueue(label:"terminalwall.providers",qos:.utility,attributes:.concurrent)
    init(shared:URL,resources:URL){self.shared=shared;self.resources=resources}
    func start(){
        let dc=DistributedNotificationCenter.default()
        observers.append(dc.addObserver(forName:NSNotification.Name("com.apple.screenIsLocked"),object:nil,queue:.main){[weak self] _ in self?.locked=true})
        observers.append(dc.addObserver(forName:NSNotification.Name("com.apple.screenIsUnlocked"),object:nil,queue:.main){[weak self] _ in self?.locked=false;self?.observedLock=false})
        let nc=NSWorkspace.shared.notificationCenter
        observers.append(nc.addObserver(forName:NSWorkspace.screensDidSleepNotification,object:nil,queue:.main){[weak self] _ in self?.sleeping=true})
        observers.append(nc.addObserver(forName:NSWorkspace.screensDidWakeNotification,object:nil,queue:.main){[weak self] _ in self?.sleeping=false;self?.next=[:]})
        let t=Timer(timeInterval:0.5,repeats:true){[weak self] _ in self?.tick()};t.tolerance=0.05;RunLoop.main.add(t,forMode:.common);timer=t;tick()
    }
    func recent(_ name:String,_ seconds:Double=8)->Bool {
        var st=stat()
        guard lstat(shared.appendingPathComponent(name).path,&st)==0 else{return false}
        let d=Date(timeIntervalSince1970:Double(st.st_mtimespec.tv_sec)+Double(st.st_mtimespec.tv_nsec)*1e-9)
        let age=Date().timeIntervalSince(d);return age>=(-2) && age<seconds
    }
    func tick(){
        guard !stopping else{return}
        let now=Date()
        if now.timeIntervalSince(lastConfigPoll)>=1 {
            lastConfigPoll=now
            if let value=watcher.poll(RuntimePaths(directory:shared).effective) {
                settings=value;revision+=1;next=[:];samples=[:]
                // Queues own sessions. Each session compares only its provider key, so style edits preserve the TUI.
                writeSnapshot(value,to:shared.appendingPathComponent("collector-applied.json"))
            }
        }
        if !sleeping && now.timeIntervalSince(lastSession)>=3 {
            let session=CGSessionCopyCurrentDictionary() as? [String:Any]
            observedLock=(session?["CGSSessionScreenIsLocked"] as? Bool) ?? false;lastSession=now
        }
        let screenLocked=observedLock || locked
        let desktop = !sleeping && recent("desktop-request")
        let saver = !sleeping && (recent("request") || recent("test",120) || screenLocked)
        if now.timeIntervalSince(lastHeartbeat)>=5 {
            lastHeartbeat=now;writeSnapshot(CollectorHealth(date:now,configurationError:watcher.error,jobs:jobs.count,active:desktop || saver),to:shared.appendingPathComponent("health.json"))
        }
        guard desktop || saver else {
            if !samples.isEmpty {samples.removeAll();next.removeAll()}
            for key in Array(sessions.keys) where !jobs.contains(key) {let s=sessions.removeValue(forKey:key)!;work.async(flags:.barrier){s.stop()}}
            return
        }
        let config=settings
        if let widgets=config.widgets {
            let visible=widgets.filter {$0.enabled && ((desktop && $0.desktop) || (saver && $0.lock))}
            let groups=Dictionary(grouping:visible.filter{![WidgetKind.clock,.date,.text].contains($0.kind)},by:{$0.providerKey})
            let retained=Set(groups.keys)
            if now==lastHeartbeat {
                for (key,session) in sessions where retained.contains(key) && !jobs.contains(key) {session.keepAlive()}
            }
            for key in Array(sessions.keys) where !retained.contains(key) && !jobs.contains(key) {let s=sessions.removeValue(forKey:key)!;work.async(flags:.barrier){s.stop()}}
            for (key,group) in groups {
                guard let w=group.first, jobs.count<4,!jobs.contains(key),now >= (next[key] ?? .distantPast) else{continue}
                let interval=group.map{item in
                    item.classicRole == .panel && item.kind == .docker && saver && item.lock ? min(desktop && item.desktop ? item.refreshSeconds:3600,config.lock.dockerSeconds):item.refreshSeconds
                }.min() ?? 5
                let session:TerminalSession?
                if w.kind == .terminal && w.approved {
                    if sessions[key]==nil {sessions[key]=TerminalSession(resources:resources,directory:shared.appendingPathComponent("tui-\(w.id)"))}
                    session=sessions[key]
                } else {session=nil}
                schedule(key,interval:interval){
                    var result=CommandResult(text:"",state:"Command approval required",succeeded:false)
                    switch w.kind {
                    case .cpu,.memory,.disk,.battery:result=SystemReadings.sample(w.kind)
                    case .metrics:result=CommandResult(text:MetricSampler.sample(),state:"Live",succeeded:true)
                    case .docker:
                        let (boxes,state)=docker(config.docker);result=CommandResult(text:([state]+boxes.map{"\($0.name)  \($0.context)  \($0.status)"}).joined(separator:"\n"),state:state,succeeded:true,containers:boxes)
                    case .command:
                        if w.approved {result=CommandRunner.run(NSString(string:w.executable).expandingTildeInPath,w.arguments,timeout:w.timeoutSeconds,limit:w.outputLimit,directory:w.expandedDirectory)}
                    case .terminal:
                        if w.approved {result=session!.sample(executable:NSString(string:w.executable).expandingTildeInPath,arguments:w.arguments,columns:w.columns,rows:w.rows,workingDirectory:w.expandedDirectory)}
                    default:break
                    }
                    return result
                } completion:{result in
                    let budget=max(1024,512000/max(1,config.widgets?.count ?? 1))
                    let truncated=result.text.utf8.count>budget
                    let text=String(decoding:result.text.utf8.prefix(budget),as:UTF8.self)
                    for widget in group {self.samples[widget.id]=WidgetSample(date:Date(),text:text,state:truncated ? "Output truncated to shared snapshot budget":result.state,providerKey:widget.providerKey,error:!result.succeeded || truncated,containers:widget.classicRole == .panel ? result.containers.map{Array($0.prefix(max(1,budget/1100)))}:nil)}
                    writeSnapshot(WidgetSnapshot(date:Date(),samples:self.samples,configuration:"\(self.revision)"),to:self.shared.appendingPathComponent("widgets.json"))
                }
            }
        } else {
            for key in Array(sessions.keys) where key != "classic-terminal" && !jobs.contains(key) {let s=sessions.removeValue(forKey:key)!;work.async(flags:.barrier){s.stop()}}
            let terminal=(desktop && config.desktop.showBtop) || (saver && config.lockTerminalVisible)
            if terminal && (!config.terminal.isCustom || config.commandsApproved != false),let argv=config.terminal.argv(btop:findExecutable("btop")),let exe=argv.first {
                let key="classic-terminal"
                if sessions[key]==nil {sessions[key]=TerminalSession(resources:resources,directory:shared.appendingPathComponent("tui-classic"))}
                let session=sessions[key]!
                schedule(key,interval:config.terminal.refreshSeconds){session.sample(executable:exe,arguments:Array(argv.dropFirst()),columns:config.terminal.columns,rows:config.terminal.rows)} completion:{result in
                    if self.lastTerminalState != result.state {
                        self.lastTerminalState=result.state
                        writeSnapshot(WidgetSample(date:Date(),text:result.succeeded ? "":result.text,state:result.state,providerKey:"classic",error:!result.succeeded),to:self.shared.appendingPathComponent("terminal-status.json"))
                    }
                    if result.succeeded {writeSnapshot(BtopSnapshot(date:Date(),raw:result.text,source:config.terminal),to:self.shared.appendingPathComponent("btop.json"))}
                }
            } else if !jobs.contains("classic-terminal"),let s=sessions.removeValue(forKey:"classic-terminal") {work.async(flags:.barrier){s.stop()}}
            if (desktop && config.desktop.showDocker && !config.desktopCustomPanel) || (saver && config.lock.showDocker) {
                let interval=min(desktop ? config.desktop.dockerSeconds:3600,saver ? config.lock.dockerSeconds:3600)
                schedule("classic-docker",interval:interval){
                    let (boxes,state)=docker(config.docker)
                    return CommandResult(text:String(decoding:(try? JSONEncoder().encode(DockerSnapshot(date:Date(),boxes:boxes,state:state))) ?? Data(),as:UTF8.self),state:state,succeeded:true,containers:boxes)
                } completion:{result in try? atomicPrivateWrite(Data(result.text.utf8),to:self.shared.appendingPathComponent("docker.json"),durable:false)}
            }
            if desktop && config.desktop.showDocker && config.desktopCustomPanel && config.commandsApproved != false {
                schedule("classic-panel",interval:config.desktop.dockerSeconds){CommandRunner.run(NSString(string:config.desktop.panelExecutable ?? "").expandingTildeInPath,config.desktop.panelArguments ?? [])} completion:{result in
                    writeSnapshot(WidgetSample(date:Date(),text:result.text,state:result.state,providerKey:config.desktop.panelExecutable ?? ""),to:self.shared.appendingPathComponent("panel.json"))
                }
            }
        }
    }
    func schedule(_ key:String,interval:Double,run:@escaping()->CommandResult,completion:@escaping(CommandResult)->Void){
        guard !jobs.contains(key),Date()>=(next[key] ?? .distantPast),jobs.count<4 else{return}
        jobs.insert(key);let token=revision
        work.async {
            let result=run()
            DispatchQueue.main.async {
                self.jobs.remove(key)
                if token==self.revision {self.next[key]=Date().addingTimeInterval(result.succeeded ? interval:min(2,interval))} else {self.next.removeValue(forKey:key)}
                if token==self.revision && !self.stopping {completion(result)}
            }
        }
    }
    func stop(){stopping=true;timer?.invalidate();work.sync(flags:.barrier){};sessions.values.forEach{$0.stop()};sessions=[:]}
}
@main struct Main {
    static func main(){
        guard CommandLine.arguments.count>=3 else{fputs("Usage: collector SHARED RESOURCES\n",stderr);return}
        umask(0o077)
        let shared=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true),resources=URL(fileURLWithPath:CommandLine.arguments[2],isDirectory:true)
        do {
            try privateDirectory(shared)
            let lease=try InstanceLease(shared.appendingPathComponent("collector.lease"))
            let collector=Collector(shared:shared,resources:resources)
            var signals:[DispatchSourceSignal]=[]
            for sig in [SIGTERM,SIGINT] {signal(sig,SIG_IGN);let source=DispatchSource.makeSignalSource(signal:sig,queue:.main);source.setEventHandler {collector.stop();exit(0)};source.resume();signals.append(source)}
            collector.start();withExtendedLifetime((collector,lease,signals)){RunLoop.main.run()}
        } catch {fputs("Collector: \(error)\n",stderr);exit(1)}
    }
}
