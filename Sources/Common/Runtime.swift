import Foundation
import Darwin

struct RuntimePaths {
    let directory:URL
    var config:URL {directory.appendingPathComponent("config.json")}
    var applied:URL {directory.appendingPathComponent("applied.json")}
    var effective:URL {FileManager.default.fileExists(atPath:applied.path) ? applied : config}
    static var current:RuntimePaths {
        let args=CommandLine.arguments
        if let i=args.firstIndex(of:"--runtime"),args.indices.contains(i+1) {return RuntimePaths(directory:URL(fileURLWithPath:args[i+1],isDirectory:true))}
        return RuntimePaths(directory:URL(fileURLWithPath:"/Users/Shared/TerminalWall-v1-\(getuid())",isDirectory:true))
    }
}
func privateDirectory(_ url:URL,create:Bool=false) throws {
    if create && !FileManager.default.fileExists(atPath:url.path) { try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]) }
    var s=stat()
    guard lstat(url.path,&s)==0,(s.st_mode & S_IFMT)==S_IFDIR,s.st_uid==getuid(),(s.st_mode & 0o077)==0 else {throw ConfigError("Unsafe private directory: \(url.lastPathComponent)")}
}
func atomicPrivateWrite(_ data:Data,to url:URL,durable:Bool=true) throws {
    try privateDirectory(url.deletingLastPathComponent())
    let temp=url.deletingLastPathComponent().appendingPathComponent(".write-\(UUID().uuidString)")
    defer {try? FileManager.default.removeItem(at:temp)}
    let fd=open(temp.path,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0o600)
    guard fd>=0 else {throw ConfigError("Cannot create private temporary file")}
    let handle=FileHandle(fileDescriptor:fd,closeOnDealloc:true)
    try handle.write(contentsOf:data);if durable {try handle.synchronize()};try handle.close()
    guard rename(temp.path,url.path)==0 else {throw ConfigError("Atomic configuration rename failed")}
}
func encodeConfig(_ value:Settings) throws -> Data {
    try value.validate();let e=JSONEncoder();e.outputFormatting=[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes];let data=try e.encode(value)
    guard data.count<=512000 else{throw ConfigError("Configuration exceeds 512 KB")};return data
}
struct ConfigurationStore {
    let paths:RuntimePaths
    func save(_ value:Settings) throws {try atomicPrivateWrite(encodeConfig(value),to:paths.config)}
    func apply(_ value:Settings) throws {
        let data=try encodeConfig(value)
        if let old=try? Data(contentsOf:paths.applied),old != data {try atomicPrivateWrite(old,to:paths.directory.appendingPathComponent("previous-applied.json"))}
        try atomicPrivateWrite(data,to:paths.applied)
    }
    func rollback() throws {
        let url=paths.directory.appendingPathComponent("previous-applied.json"), value=try Settings.read(url)
        try atomicPrivateWrite(encodeConfig(value),to:paths.applied)
    }
}
// Atomic writers replace the inode. Check ctime as well for in-place edits with a restored mtime.
struct FileRevision:Equatable {
    let inode:ino_t,bytes:off_t,seconds:Int,nanos:Int,device:dev_t
    init?(_ url:URL,limit:Int) {
        var info=stat()
        guard stat(url.path,&info)==0,info.st_size<=limit else{return nil}
        inode=info.st_ino;bytes=info.st_size;device=info.st_dev
        seconds=info.st_ctimespec.tv_sec;nanos=info.st_ctimespec.tv_nsec
    }
}
func renewRequest(_ url:URL) {
    var info=stat()
    if lstat(url.path,&info)==0,(info.st_mode & S_IFMT)==S_IFREG,info.st_uid==getuid(),info.st_nlink==1,
       utimensat(AT_FDCWD,url.path,nil,AT_SYMLINK_NOFOLLOW)==0 {return}
    try? atomicPrivateWrite(Data("active".utf8),to:url,durable:false)
}
final class ConfigurationWatcher {
    private var last:Data?,revision:FileRevision?
    var error:String?
    func poll(_ url:URL) -> Settings? {
        guard let token=FileRevision(url,limit:512000) else {revision=nil;error="Missing or oversized configuration";return nil}
        guard token != revision else{return nil}
        do {
            let data=try Data(contentsOf:url);revision=token;guard data != last else {error=nil;return nil}
            let value=try JSONDecoder().decode(Settings.self,from:data);try value.validate();last=data;error=nil;return value
        } catch {self.error=String(describing:error);return nil}
    }
}
struct InstanceLease {
    let descriptor:Int32
    init(_ url:URL) throws {
        let fd=open(url.path,O_CREAT|O_RDWR|O_NOFOLLOW,0o600)
        guard fd>=0 else {throw ConfigError("Cannot open instance lease")}
        var s=stat()
        guard fstat(fd,&s)==0,s.st_uid==getuid(),(s.st_mode & S_IFMT)==S_IFREG,(s.st_mode & 0o077)==0,flock(fd,LOCK_EX|LOCK_NB)==0 else {close(fd);throw ConfigError("Already running or unsafe instance lease")}
        descriptor=fd
    }
}
private let snapshotCacheLock=NSLock()
private var snapshotCache:[String:(FileRevision,Any)]=[:]
func readSnapshot<T:Decodable>(_ type:T.Type,at url:URL)->T? {
    guard let token=FileRevision(url,limit:4_000_000) else{return nil}
    let key=String(reflecting:type)+"|"+url.path
    snapshotCacheLock.lock();defer{snapshotCacheLock.unlock()}
    if let old=snapshotCache[key],old.0==token {return old.1 as? T}
    guard let d=try? Data(contentsOf:url),let value=try? JSONDecoder().decode(type,from:d) else{return nil}
    if snapshotCache.count>256 {snapshotCache.removeAll()}
    snapshotCache[key]=(token,value);return value
}
func writeSnapshot<T:Encodable>(_ value:T,to url:URL) {do {try atomicPrivateWrite(JSONEncoder().encode(value),to:url,durable:false)} catch {NSLog("TerminalWall snapshot write: %@",String(describing:error))}}
func shellQuote(_ value:String)->String {"'"+value.replacingOccurrences(of:"'",with:"'\\''")+"'"}

func terminalSocket(for directory:URL)->URL {
    // Darwin sockaddr_un has a short fixed path limit. Hash only the namespace, never user content.
    var hash:UInt64=14695981039346656037
    for byte in directory.standardizedFileURL.path.utf8 {hash=(hash ^ UInt64(byte)) &* 1099511628211}
    return URL(fileURLWithPath:"/private/tmp/tw-\(getuid())-\(String(hash,radix:16))",isDirectory:true).appendingPathComponent("s")
}
