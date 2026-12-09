import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct Backup: Codable {
    var app = "am-lich"
    var version = 1
    var tasks: [LunarTask]
}

enum Exporter {
    /// Tạo nội dung file .ics: mỗi lần xuất hiện của việc âm lịch thành một sự kiện cả ngày.
    static func ics(tasks: [LunarTask], years: Int) -> (text: String, count: Int) {
        let today = Lunar.today(), to = today + Int(Double(years) * 365.25)
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        f.timeZone = TimeZone(identifier: "UTC")
        f.locale = Locale(identifier: "en_US_POSIX")
        let stamp = f.string(from: Date())
        var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Am lich//VI", "CALSCALE:GREGORIAN", "METHOD:PUBLISH",
                     "X-WR-CALNAME:Âm lịch", "X-WR-TIMEZONE:Asia/Ho_Chi_Minh"]
        var n = 0
        for o in occurrences(tasks, from: today, to: to) {
            n += 1
            var desc = "Ngày \(o.l.d) tháng \(Lunar.monthNames[o.l.m - 1])\(o.l.leap ? " nhuận" : "") năm \(Lunar.yearName(o.l.y))"
            if !o.task.note.isEmpty { desc += "\n" + o.task.note }
            lines += ["BEGIN:VEVENT", "UID:\(o.task.id)-\(ymd(o.jd))@amlich", "DTSTAMP:\(stamp)",
                      "DTSTART;VALUE=DATE:\(ymd(o.jd))", "DTEND;VALUE=DATE:\(ymd(o.jd + 1))",
                      "SUMMARY:" + esc("\(o.task.title) (\(o.l.short))"), "DESCRIPTION:" + esc(desc), "TRANSP:TRANSPARENT"]
            if o.task.remind >= 0 {
                let trig = o.task.remind == 0 ? "PT7H" : "-PT\(o.task.remind * 24 - 7)H"
                lines += ["BEGIN:VALARM", "ACTION:DISPLAY", "DESCRIPTION:" + esc(o.task.title), "TRIGGER:\(trig)", "END:VALARM"]
            }
            lines.append("END:VEVENT")
        }
        lines.append("END:VCALENDAR")
        return (lines.map(fold).joined(separator: "\r\n") + "\r\n", n)
    }

    static func ymd(_ j: Int) -> String {
        let (d, m, y) = Lunar.date(j)
        return String(format: "%04d%02d%02d", y, m, d)
    }

    static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: "\n", with: "\\n")
    }

    /// Gập dòng dài hơn 75 byte theo chuẩn iCalendar.
    static func fold(_ line: String) -> String {
        var out = "", n = 0
        for ch in line {
            let b = String(ch).utf8.count
            if n + b > 74 { out += "\r\n "; n = 1 }
            out.append(ch)
            n += b
        }
        return out
    }

    @MainActor static func save(_ data: Data, name: String, ext: String) -> URL? {
        let p = NSSavePanel()
        p.nameFieldStringValue = name
        if let t = UTType(filenameExtension: ext) { p.allowedContentTypes = [t] }
        p.canCreateDirectories = true
        guard p.runModal() == .OK, let url = p.url else { return nil }
        do { try data.write(to: url, options: .atomic); return url } catch { return nil }
    }

    @MainActor static func open(ext: String) -> URL? {
        let p = NSOpenPanel()
        if let t = UTType(filenameExtension: ext) { p.allowedContentTypes = [t] }
        p.allowsMultipleSelection = false
        p.canChooseDirectories = false
        guard p.runModal() == .OK else { return nil }
        return p.url
    }
}

struct ExportView: View {
    @EnvironmentObject var store: Store
    @State private var years = 10
    @State private var withHolidays = false
    @State private var msg = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Xuất file").font(.title3.bold())
            Text("File .ics mở được bằng app Lịch trên mọi máy Mac, iPhone, iPad. Gửi file qua AirDrop, Mail hoặc Tin nhắn, bấm vào file rồi chọn “Thêm tất cả”.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Picker("Tính trước", selection: $years) {
                Text("5 năm").tag(5); Text("10 năm").tag(10); Text("20 năm").tag(20); Text("50 năm").tag(50)
            }
            Toggle("Kèm các ngày lễ âm lịch", isOn: $withHolidays)
            HStack {
                Button("Lưu file .ics…") { exportICS() }
                Button("Gửi qua AirDrop…") { airdrop() }
            }
            Divider().padding(.vertical, 4)
            Text("Sao lưu danh sách việc để chuyển sang app Âm lịch trên máy Mac khác, hoặc giữ phòng khi cần.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Sao lưu (.json)…") { backup() }
                Button("Nhập từ bản sao lưu…") { restore() }
            }
            if !msg.isEmpty {
                Text(msg).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var list: [LunarTask] { store.tasks + (withHolidays ? holidays : []) }

    private func icsData() -> (Data, Int) {
        let r = Exporter.ics(tasks: list, years: years)
        return (Data(r.text.utf8), r.count)
    }

    private func exportICS() {
        let (d, n) = icsData()
        guard n > 0 else { msg = "Chưa có việc nào để xuất."; return }
        if let url = Exporter.save(d, name: "Am lich.ics", ext: "ics") {
            msg = "Đã lưu \(n) sự kiện vào “\(url.lastPathComponent)”."
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    private func airdrop() {
        let (d, n) = icsData()
        guard n > 0 else { msg = "Chưa có việc nào để xuất."; return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Am lich.ics")
        do { try d.write(to: url, options: .atomic) } catch { msg = "Không tạo được file."; return }
        if let s = NSSharingService(named: .sendViaAirDrop), s.canPerform(withItems: [url]) {
            s.perform(withItems: [url])
            msg = "Đang gửi \(n) sự kiện qua AirDrop. Trên iPhone, mở file rồi chọn “Thêm tất cả”."
        } else {
            msg = "AirDrop chưa bật trên máy này. Hãy dùng “Lưu file .ics…” rồi gửi qua Mail hoặc Tin nhắn."
        }
    }

    private func backup() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        guard let d = try? enc.encode(Backup(tasks: store.tasks)) else { msg = "Không tạo được bản sao lưu."; return }
        if let url = Exporter.save(d, name: "Am lich - sao luu.json", ext: "json") {
            msg = "Đã sao lưu \(store.tasks.count) việc vào “\(url.lastPathComponent)”."
        }
    }

    private func restore() {
        guard let url = Exporter.open(ext: "json"), let d = try? Data(contentsOf: url) else { return }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let decoded = (try? dec.decode(Backup.self, from: d))?.tasks ?? (try? dec.decode([LunarTask].self, from: d))
        guard let incoming = decoded else { msg = "File này không phải bản sao lưu của app Âm lịch."; return }
        var all = store.tasks
        var added = 0, updated = 0
        for t in incoming where !t.isHoliday {
            if let i = all.firstIndex(where: { $0.id == t.id }) { all[i] = t; updated += 1 } else { all.append(t); added += 1 }
        }
        store.tasks = all
        msg = "Đã nhập \(added) việc mới, cập nhật \(updated) việc đã có."
    }
}
