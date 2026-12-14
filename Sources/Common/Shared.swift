import Foundation
struct Box: Codable { var name:String; var status:String; var context:String }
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
