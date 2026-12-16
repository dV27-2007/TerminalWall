import Foundation

struct BtopSnapshot: Codable { var date:Date; var raw:String; var source: Settings.Terminal? = nil }
struct DockerSnapshot: Codable { var date:Date; var boxes:[Box]; var state:String }
var cols:Int { settings.terminal.columns }
var rows:Int { settings.terminal.rows }
func validatedLines(_ raw:String)->[[Span]]? {
    guard raw.utf8.count < 512_000 else {return nil}
    let lines=parseANSI(raw)
    let text=lines.map{$0.map{$0.text}.joined()}.joined(separator:"\n").lowercased()
    if settings.terminal.isCustom {
        guard lines.contains(where: { $0.contains(where: { !$0.text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }) }) else { return nil }
    } else {
        guard lines.count >= rows-1, text.contains("cpu"), text.contains("mem"), text.contains("proc") else{return nil}
    }
    return Array(lines.prefix(rows))
}
struct MetricSampler {
    static func sample()->String {
        let p=ProcessInfo.processInfo
        var load=[Double](repeating:0,count:3);getloadavg(&load,3)
        return String(format:"Load %.2f  %.2f  %.2f\nMemory %.1f GiB · %d CPUs\nUptime %.0f minutes",load[0],load[1],load[2],Double(p.physicalMemory)/1073741824,p.activeProcessorCount,p.systemUptime/60)
    }
}
import IOKit.ps

enum SystemReadings {
    private static let gate=NSLock()
    private static var ticks:[UInt32]?
    static func sample(_ kind:WidgetKind)->CommandResult {
        func result(_ text:String)->CommandResult {CommandResult(text:text,state:"Live",succeeded:true)}
        func unavailable(_ msg:String)->CommandResult {CommandResult(text:"",state:msg,succeeded:false)}
        switch kind {
        case .cpu:
            gate.lock();defer{gate.unlock()}
            let host=mach_host_self();defer{mach_port_deallocate(mach_task_self_,host)}
            var info=host_cpu_load_info(),n=mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size/4)
            let cap=Int(n)
            let rc=withUnsafeMutablePointer(to:&info){p in p.withMemoryRebound(to:integer_t.self,capacity:cap){host_statistics(host,HOST_CPU_LOAD_INFO,$0,&n)}}
            guard rc==KERN_SUCCESS else{return unavailable("CPU counters unavailable")}
            let v=[info.cpu_ticks.0,info.cpu_ticks.1,info.cpu_ticks.2,info.cpu_ticks.3]
            defer{ticks=v}
            guard let old=ticks else{return result("CPU · sampling…")}
            let delta=zip(v,old).map{Double($0.0 &- $0.1)}
            let sum=delta.reduce(0,+)
            return result(sum>0 ? String(format:"CPU  %.1f%%",100*(sum-delta[2])/sum):"CPU · sampling…")
        case .memory:
            let host=mach_host_self();defer{mach_port_deallocate(mach_task_self_,host)}
            var vm=vm_statistics64(),n=mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size/4)
            let cap=Int(n)
            let rc=withUnsafeMutablePointer(to:&vm){p in p.withMemoryRebound(to:integer_t.self,capacity:cap){host_statistics64(host,HOST_VM_INFO64,$0,&n)}}
            guard rc==KERN_SUCCESS else{return unavailable("Memory counters unavailable")}
            let pages=max(0,Double(vm.internal_page_count)-Double(vm.purgeable_count))+Double(vm.wire_count)+Double(vm.compressor_page_count)
            return result(String(format:"RAM  %.1f / %.1f GiB",pages*Double(vm_kernel_page_size)/1073741824,Double(ProcessInfo.processInfo.physicalMemory)/1073741824))
        case .disk:
            guard let stats=try? FileManager.default.attributesOfFileSystem(forPath:NSHomeDirectory()),
                  let total=stats[.systemSize] as? NSNumber,let free=stats[.systemFreeSize] as? NSNumber else{return unavailable("Home volume unavailable")}
            return result(String(format:"Disk  %.1f / %.1f GiB",(total.doubleValue-free.doubleValue)/1073741824,total.doubleValue/1073741824))
        case .battery:
            guard let data=IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
                  let sources=IOPSCopyPowerSourcesList(data)?.takeRetainedValue() as? [CFTypeRef] else{return unavailable("Power information unavailable")}
            for source in sources {
                guard let item=IOPSGetPowerSourceDescription(data,source)?.takeUnretainedValue() as? [String:Any],
                      item[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                      let now=item[kIOPSCurrentCapacityKey] as? Int,let full=item[kIOPSMaxCapacityKey] as? Int,full>0 else{continue}
                return result("Battery  \(100*now/full)%  "+(item[kIOPSPowerSourceStateKey] as? String ?? ""))
            }
            return unavailable("No internal battery detected")
        default:return unavailable("Unsupported reading")
        }
    }
}
