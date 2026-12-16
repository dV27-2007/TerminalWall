import Foundation
import Darwin

struct CommandResult {var text:String;var state:String;var succeeded:Bool;var exitCode:Int32?=nil;var containers:[Box]?=nil}
// A dedicated POSIX process group makes deadlines cover descendants, including shells the user explicitly selected.
enum CommandRunner {
    static func run(_ executable:String,_ arguments:[String],timeout:Double=3,limit:Int=65536,environment:[String:String]=[:],cleanupDescendants:Bool=true,directory:String?=nil,cancelled:()->Bool={false}) -> CommandResult {
        func fail(_ s:String)->CommandResult {CommandResult(text:"",state:s,succeeded:false)}
        guard executable.hasPrefix("/"),FileManager.default.isExecutableFile(atPath:executable),arguments.count<=128,!([executable]+arguments).contains(where:{$0.utf8.contains(0)}) else {return fail("Executable missing or invalid")}
        var descriptors:[Int32]=[0,0];guard pipe(&descriptors)==0 else{return fail("Cannot open output pipe")}
        let input=descriptors[0],output=descriptors[1]
        var actions:posix_spawn_file_actions_t?;posix_spawn_file_actions_init(&actions)
        var outputOpen=true
        defer {if outputOpen {close(output)};posix_spawn_file_actions_destroy(&actions);close(input)}
        posix_spawn_file_actions_adddup2(&actions,output,STDOUT_FILENO)
        posix_spawn_file_actions_adddup2(&actions,output,STDERR_FILENO)
        posix_spawn_file_actions_addopen(&actions,STDIN_FILENO,"/dev/null",O_RDONLY,0)
        posix_spawn_file_actions_addclose(&actions,input);posix_spawn_file_actions_addclose(&actions,output)
        if let directory {
            guard directory.hasPrefix("/"), !directory.utf8.contains(0) else{return fail("Invalid working directory")}
            let error:Int32
            if #available(macOS 26,*) {error=posix_spawn_file_actions_addchdir(&actions,directory)}
            else {error=posix_spawn_file_actions_addchdir_np(&actions,directory)}
            guard error==0 else{return fail("Cannot select working directory")}
        }
        if cancelled(){return fail("Cancelled")}
        var attr:posix_spawnattr_t?;posix_spawnattr_init(&attr);defer{posix_spawnattr_destroy(&attr)}
        var defaults=sigset_t(),mask=sigset_t();sigemptyset(&defaults);sigemptyset(&mask)
        for sig in [SIGTERM,SIGINT,SIGHUP,SIGPIPE,SIGQUIT,SIGALRM] {sigaddset(&defaults,sig)}
        posix_spawnattr_setsigdefault(&attr,&defaults);posix_spawnattr_setsigmask(&attr,&mask)
        posix_spawnattr_setflags(&attr,Int16(POSIX_SPAWN_SETPGROUP|POSIX_SPAWN_CLOEXEC_DEFAULT|POSIX_SPAWN_SETSIGDEF|POSIX_SPAWN_SETSIGMASK));posix_spawnattr_setpgroup(&attr,0)
        let home=FileManager.default.homeDirectoryForCurrentUser.path
        var env=["HOME":home,"PATH":"/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin","LANG":"en_US.UTF-8","LC_ALL":"en_US.UTF-8","TERM":"xterm-256color","TMPDIR":NSTemporaryDirectory()]
        for (k,v) in environment where ["XDG_CONFIG_HOME","TERM"].contains(k) {env[k]=v}
        var argv=([executable]+arguments).map{strdup($0)}+[nil]
        var envp=env.sorted{$0.key<$1.key}.map{strdup("\($0.key)=\($0.value)")}+[nil]
        defer {argv.compactMap{$0}.forEach{free($0)};envp.compactMap{$0}.forEach{free($0)}}
        var pid:pid_t=0
        let rc=posix_spawn(&pid,executable,&actions,&attr,&argv,&envp);close(output);outputOpen=false
        guard rc==0 else{return fail("Cannot launch executable (\(rc))")}
        _=fcntl(input,F_SETFL,O_NONBLOCK)
        let deadline=ProcessInfo.processInfo.systemUptime+max(0.1,timeout)
        var data=Data(),buffer=[UInt8](repeating:0,count:8192),status:Int32=0,done=false,eof=false,problem:String?
        while !done || !eof {
            if cancelled(){problem="Cancelled";break}
            let n=Darwin.read(input,&buffer,buffer.count)
            if n>0 {data.append(contentsOf:buffer.prefix(n));if data.count>limit {problem="Output limit exceeded";break}}
            else if n==0 {eof=true}
            if !done {let result=waitpid(pid,&status,WNOHANG);done=result==pid || result<0}
            if done && eof {break}
            if ProcessInfo.processInfo.systemUptime>=deadline {problem="Command timed out";break}
            if n<=0 {
                if eof {usleep(10_000)}
                else {var fd=pollfd(fd:input,events:Int16(POLLIN),revents:0);_ = Darwin.poll(&fd,1,20)}
            }
        }
        // Always reap the leader and clean up descendants even if stdout was closed early.
        if cleanupDescendants || problem != nil {kill(-pid,SIGKILL)}
        if !done {while waitpid(pid,&status,0)<0 && errno==EINTR {}}
        if let problem=problem {return fail(problem)}
        if status & 127 != 0 {return CommandResult(text:String(decoding:data,as:UTF8.self),state:"Terminated by signal \(status & 127)",succeeded:false)}
        guard status==0 else{return CommandResult(text:String(decoding:data,as:UTF8.self),state:"Command exited with status \((status>>8)&255)",succeeded:false,exitCode:(status>>8)&255)}
        return CommandResult(text:String(decoding:data,as:UTF8.self),state:"Live",succeeded:true,exitCode:0)
    }
}
func command(_ exe:String,_ args:[String],timeout:Double=3)->String? {let r=CommandRunner.run(exe,args,timeout:timeout,limit:512000);return r.succeeded ? r.text : nil}
func boundedPanelCommand(_ exe:String,_ args:[String])->String? {let r=CommandRunner.run(exe,args);return r.succeeded ? r.text : nil}
