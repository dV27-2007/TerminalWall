import Foundation
func expect(_ test: @autoclosure () -> Bool, _ name: String) { if !test() { fatalError(name) } }
var gate=LockGate()
expect(gate.observe(locked:nil,now:0) == .wait,"unknown state must not fire")
expect(gate.observe(locked:false,now:1) == .wait,"unlocked must not fire")
expect(gate.observe(locked:true,now:2) == .fire,"tested immediate lock fires")
expect(gate.observe(locked:true,now:3) == .wait,"must not retry")
expect(gate.observe(locked:false,now:4) == .wait,"consumed gate cannot rearm")
expect(gate.observe(locked:true,now:5) == .wait,"new gate required for new cycle")
let ansi=parseANSI("\u{1B}[38;2;10;20;30mhello\u{1B}[0m\n\u{1B}[1mworld")
expect(ansi.count==2,"line count")
expect(ansi[0][0].style.fg==RGB(10,20,30),"truecolor")
expect(ansi[1][0].style.bold,"bold")
expect(RGB.hex("#141414")==RGB(20,20,20),"default background")
expect(RGB.hex("#-00000")==nil,"invalid hex")
let s=Settings(); try s.validate()
var invalid=s; invalid.desktop.x=0.8; invalid.desktop.width=0.5
do { try invalid.validate(); fatalError("invalid geometry accepted") } catch is ConfigError {}
invalid=s; invalid.terminal.refreshSeconds=0
do { try invalid.validate(); fatalError("zero interval accepted") } catch is ConfigError {}
invalid=s; invalid.docker.sockets=[Settings.Socket(name:"remote",path:"tcp://example.com:2375")]
do { try invalid.validate(); fatalError("remote endpoint accepted") } catch is ConfigError {}
var custom=s
custom.terminal.provider="command"; custom.terminal.executable="/usr/bin/top";custom.terminal.arguments=["-o","cpu"]
try custom.validate()
expect(custom.terminal.argv(btop:nil) == ["/usr/bin/top","-o","cpu"],"direct custom argv")
expect(!custom.lockTerminalVisible,"custom TUI hidden on lock by default")
custom.lock.showBtop=true;custom.lock.allowCustomTerminal=true;expect(custom.lockTerminalVisible,"explicit custom lock opt-in")
custom.terminal.executable="top";do {try custom.validate();fatalError("relative command accepted")} catch is ConfigError {}
custom.terminal.executable="/usr/bin/top";custom.desktop.panelProvider="command";custom.desktop.panelExecutable="/bin/df";try custom.validate()
expect(custom.desktopCustomPanel,"panel replacement")
custom.desktop.panelExecutable="";do {try custom.validate();fatalError("empty panel command accepted")} catch is ConfigError {}
print("PASS: providers, lock privacy, direct command validation")
print("PASS: lock gate, ANSI parsing, theme and settings bounds")

let scratch=FileManager.default.temporaryDirectory.appendingPathComponent("tw-tests-\(UUID().uuidString)")
try privateDirectory(scratch,create:true)
defer{try? FileManager.default.removeItem(at:scratch)}
let paths=RuntimePaths(directory:scratch),store=ConfigurationStore(paths:paths)
try store.save(s);try store.apply(s)
let initial=try Data(contentsOf:paths.applied)
var changed=s;changed.theme.background="#123456";try store.save(changed)
let beforeApply=try Settings.read(paths.effective);expect(beforeApply.theme.background==s.theme.background,"saved remains unapplied")
try store.apply(changed);let afterApply=try Settings.read(paths.effective);expect(afterApply.theme.background=="#123456","atomic apply")
try store.rollback();let restored=try Data(contentsOf:paths.applied);expect(restored==initial,"rollback restores exact data")
let watcher=ConfigurationWatcher()
expect(watcher.poll(paths.effective) != nil,"first configuration")
expect(watcher.poll(paths.effective)==nil,"idempotent watch")
try atomicPrivateWrite(Data("{}".utf8),to:paths.applied)
expect(watcher.poll(paths.effective)==nil && watcher.error != nil,"invalid config retains last good state")
try store.apply(changed);expect(watcher.poll(paths.effective)?.theme.background=="#123456","watch recovers after invalid write")
var widget=Widget.make(.command);widget.executable="/usr/bin/printf";widget.arguments=["%s","literal $(touch /tmp/no) ' ; &"]
widget.approved=true;try widget.validate()
var wc=s;wc.widgets=[widget];try wc.validate()
let roundtrip=try JSONDecoder().decode(Settings.self,from:encodeConfig(wc));expect(roundtrip.widgets==wc.widgets,"widget round trip")
let imported=wc.sanitizedImport();expect(imported.widgets![0].approved==false && !imported.widgets![0].enabled && !imported.widgets![0].lock,"import never authorizes execution")
wc.widgets=[widget,widget];do{try wc.validate();fatalError("duplicate ID accepted")}catch is ConfigError{}
widget.frame.x=Double.nan;do{try widget.validate();fatalError("NaN accepted")}catch is ConfigError{}
expect(LayoutRect(x:2,y:-1,width:0.4,height:0.4).clamped()==LayoutRect(x:0.6,y:0,width:0.4,height:0.4),"normalized clamp")
expect(!SnapshotFreshness.isFresh(Date(timeIntervalSinceNow:-100),interval:1),"stale snapshot")
expect(!SnapshotFreshness.isFresh(Date(timeIntervalSinceNow:100),interval:1),"future snapshot")
expect(SnapshotFreshness.isFresh(Date(),interval:1),"fresh snapshot")
let quoted=shellQuote("a'b $(pwd)");expect(quoted=="'a'\\''b $(pwd)'","tmux argv quoting")
let literal=CommandRunner.run("/usr/bin/printf",["%s","$(echo injected); 'literal'"])
expect(literal.succeeded && literal.text=="$(echo injected); 'literal'","no shell evaluation")
let env=CommandRunner.run("/usr/bin/env",[]);expect(env.succeeded && !env.text.contains("SSH_AUTH_SOCK=") && !env.text.contains("TOKEN=") && !env.text.contains("DOCKER_HOST="),"environment allowlist")
let start=ProcessInfo.processInfo.systemUptime
let timeout=CommandRunner.run("/bin/sleep",["5"],timeout:0.15)
expect(!timeout.succeeded && timeout.state.contains("timed out") && ProcessInfo.processInfo.systemUptime-start<2,"deadline")
let flood=CommandRunner.run("/usr/bin/yes",[],timeout:2,limit:1024)
expect(!flood.succeeded && flood.state.contains("limit"),"output bounded")
let missing=CommandRunner.run("/missing/exe",[]);expect(!missing.succeeded,"missing executable")
let exit=CommandRunner.run("/usr/bin/false",[]);expect(!exit.succeeded,"failure status")
let childFile=scratch.appendingPathComponent("child.pid")
let tree=CommandRunner.run("/bin/sh",["-c","sleep 10 & echo $! > '\(childFile.path)'; wait"],timeout:0.2)
expect(!tree.succeeded,"descendant timeout")
if let text=try? String(contentsOf:childFile,encoding:.utf8),let pid=Int32(text.trimmingCharacters(in:.whitespacesAndNewlines)) {usleep(100000);expect(kill(pid,0) != 0,"descendant cleaned up")}
let lease=try InstanceLease(scratch.appendingPathComponent("test.lease"))
do{_=try InstanceLease(scratch.appendingPathComponent("test.lease"));fatalError("duplicate process lease accepted")}catch is ConfigError{}
close(lease.descriptor)
try FileManager.default.createSymbolicLink(atPath:scratch.appendingPathComponent("link").path,withDestinationPath:"/tmp")
do{try privateDirectory(scratch.appendingPathComponent("link"));fatalError("symlink directory accepted")}catch is ConfigError{}
expect(parseANSI("\u{1b}]0;hidden\u{7}visible").flatMap{$0}.map(\.text).joined()=="visible","OSC removed")
expect(parseANSI("\u{1b}[31mred\u{1b}[0mplain")[0].count==2,"SGR reset")
expect(parseANSI("\u{1b}[38:2::12:34:56mcolor")[0][0].style.fg==RGB(12,34,56),"colon truecolor")
print("PASS: widget schema, secure import, normalized layout, apply/rollback, hot reload, freshness, argv, environment, timeout, output limit, descendants, leases and symlinks")

expect(terminalSocket(for:scratch.appendingPathComponent(String(repeating:"x",count:200))).path.utf8.count<104,"Darwin Unix socket length bound")
var oversized=Settings();oversized.widgets=(0..<20).map{_ in var w=Widget();w.text=String(repeating:"x",count:32768);return w}
do{_=try encodeConfig(oversized);fatalError("oversized encoded config accepted")}catch is ConfigError{}
let snapshotFile=scratch.appendingPathComponent("sample.json")
writeSnapshot(WidgetSample(date:Date(),text:"one",state:"Live",providerKey:"test"),to:snapshotFile)
expect(readSnapshot(WidgetSample.self,at:snapshotFile)?.text=="one","snapshot initial cache")
writeSnapshot(WidgetSample(date:Date(),text:"two",state:"Live",providerKey:"test"),to:snapshotFile)
expect(readSnapshot(WidgetSample.self,at:snapshotFile)?.text=="two","atomic replacement invalidates snapshot cache")
print("PASS: socket path bound, encoded size bound, snapshot cache invalidation")

let previousSignal=signal(SIGTERM,SIG_IGN)
let inherited=CommandRunner.run("/bin/sh",["-c","kill -TERM $$; printf survived"],timeout:1)
signal(SIGTERM,previousSignal)
expect(!inherited.succeeded && !inherited.text.contains("survived"),"child signal dispositions reset")
print("PASS: provider signal dispositions reset despite collector signal handlers")

let starter=Settings.starter();try starter.validate()
expect(starter.widgets?.count==4 && starter.widgets?.allSatisfy{!$0.needsCommand && !$0.lock}==true,"fresh starter privacy and dependencies")
expect(WidgetKind.allCases.allSatisfy{!$0.title.isEmpty && !$0.summary.isEmpty},"widget library descriptions")
print("PASS: dependency-free privacy-safe Starter and descriptive widget library")
