import Foundation
import EventKit
import AppKit

/// Ghi các ngày âm (đã đổi sang dương) vào lịch "Âm lịch" trong app Lịch.
/// Lịch này do app quản lý: mỗi lần đồng bộ, các sự kiện từ 30 ngày trước trở đi được tạo lại.
@MainActor
final class CalendarSync: ObservableObject {
    @Published var status = "Chưa đồng bộ với app Lịch."
    @Published var busy = false
    private let store = EKEventStore()
    static let calendarTitle = "Âm lịch"

    func requestAccess() async -> Bool {
        if #available(macOS 14.0, *) {
            return (try? await store.requestFullAccessToEvents()) ?? false
        } else {
            return await withCheckedContinuation { c in
                store.requestAccess(to: .event) { ok, _ in c.resume(returning: ok) }
            }
        }
    }

    private func findOrCreateCalendar() -> EKCalendar? {
        if let id = UserDefaults.standard.string(forKey: "calendarID"), let c = store.calendar(withIdentifier: id) { return c }
        if let c = store.calendars(for: .event).first(where: { $0.title == Self.calendarTitle && $0.allowsContentModifications }) {
            UserDefaults.standard.set(c.calendarIdentifier, forKey: "calendarID")
            return c
        }
        let sources: [EKSource?] = [
            store.sources.first(where: { $0.sourceType == .calDAV && $0.title.lowercased().contains("icloud") }),
            store.defaultCalendarForNewEvents?.source,
            store.sources.first(where: { $0.sourceType == .local }),
        ]
        for case let src? in sources {
            let c = EKCalendar(for: .event, eventStore: store)
            c.title = Self.calendarTitle
            c.cgColor = NSColor.systemRed.cgColor
            c.source = src
            do {
                try store.saveCalendar(c, commit: true)
                UserDefaults.standard.set(c.calendarIdentifier, forKey: "calendarID")
                return c
            } catch { continue }
        }
        return nil
    }

    func sync(tasks: [LunarTask], years: Int) async {
        busy = true
        defer { busy = false }
        guard await requestAccess() else {
            status = "Chưa có quyền truy cập Lịch. Mở Cài đặt hệ thống › Quyền riêng tư & Bảo mật › Lịch và bật cho “Âm lịch”."
            return
        }
        guard let cal = findOrCreateCalendar() else { status = "Không tạo được lịch “Âm lịch”."; return }
        let today = Lunar.today(), from = today - 30, to = today + Int(Double(years) * 365.25)
        do {
            // Xoá sự kiện cũ (EventKit chỉ tìm tối đa ~4 năm mỗi lần, nên chia khúc). Quét tới 51 năm để dọn cả lần đồng bộ dài trước đó.
            var s = from
            let end = today + 51 * 366
            while s < end {
                let e = min(s + 3 * 365, end)
                let pred = store.predicateForEvents(withStart: Lunar.toDate(s), end: Lunar.toDate(e), calendars: [cal])
                for ev in store.events(matching: pred) { try store.remove(ev, span: .thisEvent, commit: false) }
                s = e
            }
            var n = 0
            for o in occurrences(tasks, from: from, to: to) {
                let ev = EKEvent(eventStore: store)
                ev.calendar = cal
                ev.title = "\(o.task.title) (\(o.l.short))"
                ev.isAllDay = true
                ev.startDate = Lunar.toDate(o.jd)
                ev.endDate = Lunar.toDate(o.jd)
                var notes = "Ngày \(o.l.d) tháng \(Lunar.monthNames[o.l.m - 1])\(o.l.leap ? " nhuận" : "") năm \(Lunar.yearName(o.l.y))"
                if !o.task.note.isEmpty { notes += "\n" + o.task.note }
                ev.notes = notes
                ev.availability = .free
                if o.task.remind >= 0 {
                    let offset = o.task.remind == 0 ? 7 * 3600.0 : Double(-o.task.remind * 86400 + 7 * 3600)
                    ev.addAlarm(EKAlarm(relativeOffset: offset))
                }
                try store.save(ev, span: .thisEvent, commit: false)
                n += 1
            }
            try store.commit()
            let f = DateFormatter(); f.dateFormat = "HH:mm"
            status = "Đã đồng bộ \(n) sự kiện vào lịch “\(cal.title)” (\(cal.source.title)) lúc \(f.string(from: Date()))."
        } catch {
            store.reset()
            status = "Đồng bộ lỗi: \(error.localizedDescription)"
        }
    }
}
