import Foundation
let args=Array(CommandLine.arguments.dropFirst())
do {
    if args == ["defaults"] || args == ["starter"] {
        let encoder=JSONEncoder(); encoder.outputFormatting=[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        print(String(decoding:try encoder.encode(args == ["starter"] ? Settings.starter():Settings()),as:UTF8.self))
    } else if args.count==2 && args[0]=="validate" {
        _=try Settings.read(URL(fileURLWithPath:args[1])); print("Configuration OK")
    } else if args.count==2 && args[0]=="apply" {
        let paths=RuntimePaths(directory:URL(fileURLWithPath:args[1],isDirectory:true));try ConfigurationStore(paths:paths).apply(Settings.read(paths.config));print("Applied atomically")
    } else if args.count==2 && args[0]=="rollback" {
        try ConfigurationStore(paths:RuntimePaths(directory:URL(fileURLWithPath:args[1],isDirectory:true))).rollback();print("Previous applied settings restored")
    } else if args.count==3 && args[0]=="import" {
        let value=try Settings.read(URL(fileURLWithPath:args[1])).sanitizedImport();try atomicPrivateWrite(encodeConfig(value),to:URL(fileURLWithPath:args[2]));print("Imported with custom commands disabled")
    } else if args.count==5 && args[0]=="services" {
        let root=args[1],app=args[2],bridge=args[3],out=URL(fileURLWithPath:args[4],isDirectory:true)
        for name in ["desktop","collector"] {
            let argv=name=="desktop" ? [app+"/Contents/MacOS/TerminalWall","--background"]:[root+"/collector",bridge,root]
            let plist:[String:Any]=["Label":"com.local.terminalwall.v1."+name,"ProgramArguments":argv,"RunAtLoad":true,"KeepAlive":name=="collector","ThrottleInterval":10,"StandardOutPath":root+"/"+name+".log","StandardErrorPath":root+"/"+name+".log","Umask":63]
            try PropertyListSerialization.data(fromPropertyList:plist,format:.xml,options:0).write(to:out.appendingPathComponent("com.local.terminalwall.v1."+name+".plist"))
        }
    } else { throw ConfigError("Usage: config-tool defaults | validate FILE | apply DIRECTORY | rollback DIRECTORY | import FILE OUTPUT") }
} catch { fputs("\(error)\n",stderr); exit(1) }
