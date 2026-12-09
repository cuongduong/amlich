import Foundation
import SwiftUI

enum Repeat: String, Codable, CaseIterable, Identifiable {
    case year, month, once
    var id: String { rawValue }
    var label: String {
        switch self { case .year: return "Hằng năm"; case .month: return "Hằng tháng"; case .once: return "Một lần" }
    }
}

struct LunarTask: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var title: String = ""
    var note: String = ""
    var rep: Repeat = .year
    var d: Int = 1
    var m: Int = 1
    var y: Int = 2026
    var leap: Bool = false
    /// -1 không nhắc, 0 = 7h sáng cùng ngày, n = 7h sáng n ngày trước
    var remind: Int = 1
    var isHoliday: Bool = false
    var created: Date = Date()

    var repeatText: String {
        switch rep {
        case .year: return "Ngày \(d) tháng \(Lunar.monthNames[m - 1]) hằng năm"
        case .month: return "Ngày \(d) mỗi tháng âm"
        case .once: return "Ngày \(d) tháng \(Lunar.monthNames[m - 1])\(leap ? " nhuận" : "") năm \(Lunar.yearName(y)) (\(y))"
        }
    }
}

struct Occurrence: Identifiable, Hashable {
    let jd: Int
    let task: LunarTask
    let l: LDate
    var id: String { "\(task.id)-\(jd)" }
}

private let holidayList: [(Int, Int, String)] = [
    (1, 1, "Tết Nguyên Đán"), (2, 1, "Mùng 2 Tết"), (3, 1, "Mùng 3 Tết"), (15, 1, "Rằm tháng Giêng"),
    (3, 3, "Tết Hàn Thực"), (10, 3, "Giỗ Tổ Hùng Vương"), (15, 4, "Lễ Phật Đản"), (5, 5, "Tết Đoan Ngọ"),
    (15, 7, "Lễ Vu Lan"), (15, 8, "Tết Trung Thu"), (23, 12, "Ông Công Ông Táo"),

]

let holidays: [LunarTask] = holidayList.enumerated().map { (i, h) -> LunarTask in
    LunarTask(id: "holiday-\(i)", title: h.2, rep: .year, d: h.0, m: h.1, remind: -1, isHoliday: true)
}

func occurrences(_ tasks: [LunarTask], from: Int, to: Int) -> [Occurrence] {
    var out: [Occurrence] = []
    let y0 = Lunar.date(from).y - 1, y1 = Lunar.date(to).y + 1
    func add(_ t: LunarTask, _ mi: LMonth?, _ m: Int, _ y: Int, _ leap: Bool) {
        guard let mi = mi else { return }
        let dd = min(t.d, mi.len), j = mi.start + dd - 1
        if j >= from && j <= to { out.append(Occurrence(jd: j, task: t, l: LDate(d: dd, m: m, y: y, leap: leap))) }
    }
    if y0 <= y1 {
        for y in y0...y1 {
            for t in tasks {
                switch t.rep {
                case .year: add(t, Lunar.month(t.m, y, leap: false), t.m, y, false)
                case .once: if t.y == y { add(t, Lunar.month(t.m, y, leap: t.leap), t.m, y, t.leap) }
                case .month:
                    for m in 1...12 {
                        add(t, Lunar.month(m, y, leap: false), m, y, false)
                        add(t, Lunar.month(m, y, leap: true), m, y, true)
                    }
                }
            }
        }
    }
    return out.sorted { $0.jd != $1.jd ? $0.jd < $1.jd : $0.task.title < $1.task.title }
}

@MainActor
final class Store: ObservableObject {
    @Published var tasks: [LunarTask] = [] { didSet { save(); scheduleSync() } }
    @AppStorage("showHolidays") var showHolidays = true { didSet { objectWillChange.send() } }
    @AppStorage("syncEnabled") var syncEnabled = false { didSet { objectWillChange.send(); scheduleSync() } }
    @AppStorage("syncYears") var syncYears = 10 { didSet { objectWillChange.send(); scheduleSync() } }
    @AppStorage("syncHolidays") var syncHolidays = false { didSet { objectWillChange.send(); scheduleSync() } }
    let sync = CalendarSync()
    private var pending: Task<Void, Never>?
    private var loading = true

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AmLich", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("tasks.json")
    }

    init() {
        if let data = try? Data(contentsOf: fileURL),
           let list = try? JSONDecoder().decode([LunarTask].self, from: data) { tasks = list }
        loading = false
        scheduleSync()
    }

    var visible: [LunarTask] { showHolidays ? tasks + holidays : tasks }

    func save() {
        guard !loading, let data = try? JSONEncoder().encode(tasks) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func upsert(_ t: LunarTask) {
        if let i = tasks.firstIndex(where: { $0.id == t.id }) { tasks[i] = t } else { tasks.append(t) }
    }
    func delete(_ t: LunarTask) { tasks.removeAll { $0.id == t.id } }

    func scheduleSync() {
        guard !loading, syncEnabled else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self = self, !Task.isCancelled else { return }
            await self.syncNow()
        }
    }

    func syncNow() async {
        await sync.sync(tasks: tasks + (syncHolidays ? holidays : []), years: syncYears)
    }
}
