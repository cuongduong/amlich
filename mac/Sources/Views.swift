import SwiftUI

let red = Color(red: 0.70, green: 0.08, blue: 0.11)
let gold = Color(red: 0.85, green: 0.60, blue: 0.0)

struct ContentView: View {
    @EnvironmentObject var store: Store
    @State var vy = Lunar.date(Lunar.today()).y
    @State var vm = Lunar.date(Lunar.today()).m
    @State var sel = Lunar.today()
    @State var editing: LunarTask?

    var body: some View {
        HStack(spacing: 0) {
            MonthView(vy: $vy, vm: $vm, sel: $sel, add: { add(at: sel) })
                .padding(20)
                .frame(minWidth: 560)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    DaySheet(sel: sel, edit: { editing = $0 }, add: { add(at: sel) })
                    UpcomingView(edit: { editing = $0 })
                    SavedView(edit: { editing = $0 }, addNew: { editing = $0 })
                    SyncView(sync: store.sync)
                    ExportView()
                }
                .padding(20)
            }
            .frame(width: 360)
        }
        .frame(minWidth: 960, minHeight: 680)
        .sheet(item: $editing) { t in
            TaskEditor(task: t, isNew: !store.tasks.contains(where: { $0.id == t.id })) { editing = nil }
                .environmentObject(store)
        }
        .toolbar {
            ToolbarItem {
                Button { add(at: sel) } label: { Label("Thêm việc", systemImage: "plus") }
                    .keyboardShortcut("n", modifiers: .command)
            }
        }
    }

    func add(at jd: Int) {
        let l = Lunar.lunar(jd)
        editing = LunarTask(rep: .year, d: l.d, m: l.m, y: l.y, leap: l.leap)
    }
}

struct MonthView: View {
    @EnvironmentObject var store: Store
    @Binding var vy: Int
    @Binding var vm: Int
    @Binding var sel: Int
    var add: () -> Void
    let today = Lunar.today()

    var body: some View {
        let first = Lunar.jd(1, vm, vy)
        let start = first - (Lunar.weekday(first) + 6) % 7
        let occ = Dictionary(grouping: occurrences(store.visible, from: start, to: start + 41), by: { $0.jd })
        let dim = Calendar.current.range(of: .day, in: .month, for: Lunar.toDate(first))?.count ?? 30
        let la = Lunar.lunar(first), lb = Lunar.lunar(first + dim - 1)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tháng \(vm), \(String(vy))").font(.system(size: 26, weight: .heavy))
                    Text("Âm lịch: tháng \(Lunar.monthNames[la.m - 1])\(la.leap ? " nhuận" : "")\(la.m != lb.m || la.leap != lb.leap ? " – " + Lunar.monthNames[lb.m - 1] + (lb.leap ? " nhuận" : "") : "") năm \(Lunar.yearName(lb.y))")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { step(-1) } label: { Image(systemName: "chevron.left") }.keyboardShortcut(.leftArrow, modifiers: .command)
                Button { step(1) } label: { Image(systemName: "chevron.right") }.keyboardShortcut(.rightArrow, modifiers: .command)
                Button("Hôm nay") { let d = Lunar.date(today); vy = d.y; vm = d.m; sel = today }
                Button("Thêm việc", action: add).buttonStyle(.borderedProminent).tint(red)
            }
            let cols = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: cols, spacing: 0) {
                ForEach(["T2", "T3", "T4", "T5", "T6", "T7", "CN"], id: \.self) { w in
                    Text(w).font(.caption.bold()).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(6)
                        .background(red.opacity(0.06))
                }
                ForEach(0..<42, id: \.self) { i in
                    let j = start + i
                    DayCell(jd: j, inMonth: Lunar.date(j).m == vm, isToday: j == today, isSel: j == sel,
                            isSunday: i % 7 == 6, items: occ[j] ?? [])
                        .onTapGesture(count: 2) { sel = j; add() }
                        .onTapGesture { sel = j; let d = Lunar.date(j); if d.m != vm { vm = d.m; vy = d.y } }
                }
            }
            .overlay(Rectangle().stroke(Color.secondary.opacity(0.25)))
            Text("Số nhỏ là ngày âm, chấm vàng là ngày rằm, chữ đỏ là mùng một. Bấm đúp vào một ngày để thêm việc.")
                .font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
    }

    func step(_ d: Int) {
        vm += d
        if vm < 1 { vm = 12; vy -= 1 }
        if vm > 12 { vm = 1; vy += 1 }
    }
}

struct DayCell: View {
    let jd: Int, inMonth: Bool, isToday: Bool, isSel: Bool, isSunday: Bool
    let items: [Occurrence]
    var body: some View {
        let s = Lunar.date(jd), l = Lunar.lunar(jd)
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                Text("\(s.d)").font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(isToday ? .white : (isSunday ? red : .primary))
                    .frame(minWidth: 26, minHeight: 26)
                    .background(Circle().fill(isToday ? red : .clear))
                Spacer()
                HStack(spacing: 3) {
                    if l.d == 15 { Circle().fill(gold).frame(width: 7, height: 7) }
                    Text(l.d == 1 ? "1/\(l.m)\(l.leap ? "N" : "")" : "\(l.d)")
                        .font(.caption.weight(l.d == 1 ? .bold : .regular))
                        .foregroundStyle(l.d == 1 ? red : .secondary)
                }
            }
            ForEach(items.prefix(2)) { o in
                Text(o.task.title).font(.caption2).lineLimit(1)
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 4).fill((o.task.isHoliday ? gold : red).opacity(0.15)))
            }
            if items.count > 2 { Text("+\(items.count - 2)").font(.caption2).foregroundStyle(.secondary) }
            Spacer(minLength: 0)
        }
        .padding(5)
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
        .opacity(inMonth ? 1 : 0.4)
        .contentShape(Rectangle())
        .overlay(Rectangle().stroke(isSel ? red : Color.secondary.opacity(0.18), lineWidth: isSel ? 2 : 0.5))
    }
}

struct DaySheet: View {
    @EnvironmentObject var store: Store
    let sel: Int
    var edit: (LunarTask) -> Void
    var add: () -> Void
    var body: some View {
        let s = Lunar.date(sel), l = Lunar.lunar(sel)
        let len = Lunar.month(l.m, l.y, leap: l.leap)?.len ?? 30
        let items = occurrences(store.visible, from: sel, to: sel)
        VStack(spacing: 0) {
            HStack {
                Text("Tháng \(s.m) năm \(String(s.y))")
                Spacer()
                if sel == Lunar.today() { Text("Hôm nay") }
            }
            .font(.callout.bold()).foregroundStyle(.white).padding(10).background(red)
            Text("\(s.d)").font(.system(size: 80, weight: .heavy)).foregroundStyle(red).padding(.top, 8)
            Text(Lunar.weekdays[Lunar.weekday(sel)]).font(.headline)
            Divider().padding(.vertical, 10)
            HStack(spacing: 14) {
                VStack(spacing: 0) {
                    Text("\(l.d)").font(.system(size: 40, weight: .heavy))
                    Text("âm lịch").font(.caption.bold()).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tháng \(Lunar.monthNames[l.m - 1])\(l.leap ? " nhuận" : "") (\(len == 30 ? "đủ" : "thiếu")) năm \(Lunar.yearName(l.y))")
                    Text("Tháng \(Lunar.monthName(l.m, l.y))")
                    Text("Ngày \(Lunar.dayName(sel))")
                }.font(.callout)
                Spacer()
            }.padding(.horizontal, 12)
            VStack(alignment: .leading, spacing: 0) {
                if items.isEmpty {
                    Text("Chưa có việc nào ngày này.").foregroundStyle(.secondary).padding(.vertical, 8)
                }
                ForEach(items) { o in TaskRow(task: o.task, detail: o.l.short, edit: edit) }
                Button(action: add) { Text("Thêm việc vào ngày \(l.d)/\(l.m) âm").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).tint(red).controlSize(.large).padding(.top, 8)
            }.padding(12)
        }
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.2)))
        .shadow(color: red.opacity(0.15), radius: 10, y: 6)
    }
}

struct TaskRow: View {
    let task: LunarTask
    let detail: String
    var trailing: String? = nil
    var edit: (LunarTask) -> Void
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title).fontWeight(.semibold)
                Text(detail + (task.note.isEmpty ? "" : " · " + task.note)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let t = trailing { Text(t).font(.caption).foregroundStyle(.secondary) }
            if !task.isHoliday { Button("Sửa") { edit(task) }.buttonStyle(.link) }
        }
        .padding(.vertical, 6)
    }
}

struct UpcomingView: View {
    @EnvironmentObject var store: Store
    var edit: (LunarTask) -> Void
    var body: some View {
        let t = Lunar.today()
        let list = Array(occurrences(store.visible, from: t, to: t + 60).prefix(10))
        VStack(alignment: .leading, spacing: 0) {
            Text("Sắp tới").font(.title3.bold()).padding(.bottom, 4)
            if list.isEmpty { Text("Không có việc nào trong 60 ngày tới.").foregroundStyle(.secondary) }
            ForEach(list) { o in
                let n = o.jd - t
                TaskRow(task: o.task, detail: "\(o.l.short) · \(Lunar.weekdays[Lunar.weekday(o.jd)]) \(Lunar.solarText(o.jd))",
                        trailing: n == 0 ? "hôm nay" : n == 1 ? "ngày mai" : "còn \(n) ngày", edit: edit)
                Divider()
            }
        }
    }
}

struct SavedView: View {
    @EnvironmentObject var store: Store
    var edit: (LunarTask) -> Void
    var addNew: (LunarTask) -> Void
    var body: some View {
        let t = Lunar.today()
        VStack(alignment: .leading, spacing: 6) {
            Text("Việc đã lưu").font(.title3.bold())
            HStack {
                Button("+ Mùng 1 và Rằm") {
                    store.upsert(LunarTask(title: "Mùng 1 — thắp hương", rep: .month, d: 1, remind: 0))
                    store.upsert(LunarTask(title: "Rằm — thắp hương", rep: .month, d: 15, remind: 0))
                }
                Button("+ Ngày giỗ") { addNew(LunarTask(title: "Giỗ ", rep: .year)) }
            }
            Toggle("Hiện ngày lễ âm lịch trên lịch", isOn: $store.showHolidays)
            if store.tasks.isEmpty { Text("Chưa có việc nào.").foregroundStyle(.secondary) }
            ForEach(store.tasks) { task in
                let next = occurrences([task], from: t, to: t + 800).first
                TaskRow(task: task, detail: task.repeatText + (next.map { " · lần tới \(Lunar.solarText($0.jd))" } ?? ""), edit: edit)
                    .contextMenu { Button("Xoá", role: .destructive) { store.delete(task) } }
                Divider()
            }
        }
    }
}

struct SyncView: View {
    @EnvironmentObject var store: Store
    @ObservedObject var sync: CalendarSync
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Đồng bộ với app Lịch").font(.title3.bold())
            Text("App tạo lịch “Âm lịch” (trong iCloud nếu có) và ghi sẵn ngày dương của từng việc. iPhone dùng cùng iCloud sẽ tự thấy.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Tự động cập nhật khi thêm hoặc sửa việc", isOn: $store.syncEnabled)
            Toggle("Kèm các ngày lễ âm lịch", isOn: $store.syncHolidays)
            Picker("Tính trước", selection: $store.syncYears) {
                Text("5 năm").tag(5); Text("10 năm").tag(10); Text("20 năm").tag(20); Text("50 năm").tag(50)
            }
            HStack {
                Button(sync.busy ? "Đang đồng bộ…" : "Đồng bộ ngay") { Task { await store.syncNow() } }
                    .disabled(sync.busy)
                if sync.busy { ProgressView().controlSize(.small) }
            }
            Text(sync.status).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct TaskEditor: View {
    @EnvironmentObject var store: Store
    @State var task: LunarTask
    let isNew: Bool
    var done: () -> Void

    var body: some View {
        let t = Lunar.today()
        let valid = task.rep != .once || Lunar.month(task.m, task.y, leap: task.leap) != nil
        let next = valid ? Array(occurrences([task], from: t, to: t + 1200).prefix(3)) : []
        VStack(alignment: .leading, spacing: 14) {
            Text(isNew ? "Thêm việc" : "Sửa việc").font(.title2.bold())
            Form {
                TextField("Việc cần làm", text: $task.title, prompt: Text("Ví dụ: Giỗ ông nội"))
                Picker("Lặp lại", selection: $task.rep) { ForEach(Repeat.allCases) { Text($0.label).tag($0) } }
                Picker("Ngày âm", selection: $task.d) {
                    ForEach(1...30, id: \.self) { d in Text(d == 1 ? "1 (mùng 1)" : d == 15 ? "15 (rằm)" : "\(d)").tag(d) }
                }
                if task.rep != .month {
                    Picker("Tháng âm", selection: $task.m) {
                        ForEach(1...12, id: \.self) { m in Text("\(m) · \(Lunar.monthNames[m - 1])").tag(m) }
                    }
                }
                if task.rep == .once {
                    Stepper("Năm âm: \(String(task.y)) (\(Lunar.yearName(task.y)))", value: $task.y, in: 1900...2199)
                    Toggle("Tháng nhuận", isOn: $task.leap)
                }
                Picker("Nhắc", selection: $task.remind) {
                    Text("Không nhắc").tag(-1); Text("7 giờ sáng cùng ngày").tag(0)
                    Text("7 giờ sáng hôm trước").tag(1); Text("3 ngày trước").tag(3); Text("1 tuần trước").tag(7)
                }
                TextField("Ghi chú", text: $task.note, prompt: Text("Đồ cúng, ai lo, gọi cho ai…"))
            }
            Group {
                if !valid { Text("Năm \(String(task.y)) không có tháng \(task.m) nhuận.").foregroundStyle(red) }
                else if next.isEmpty { Text("Ngày này đã qua.") }
                else {
                    Text("Rơi vào: " + next.map { Lunar.solarText($0.jd) + ($0.l.d < task.d ? " (tháng thiếu, tính ngày \($0.l.d))" : "") }.joined(separator: ", "))
                }
            }.font(.callout).foregroundStyle(.secondary)
            HStack {
                if !isNew {
                    Button("Xoá việc này", role: .destructive) { store.delete(task); done() }
                }
                Spacer()
                Button("Huỷ", action: done).keyboardShortcut(.cancelAction)
                Button("Lưu") {
                    task.title = task.title.trimmingCharacters(in: .whitespaces)
                    if task.rep == .month { task.m = 1 }
                    if task.rep != .once { task.leap = false }
                    store.upsert(task); done()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(task.title.trimmingCharacters(in: .whitespaces).isEmpty || !valid)
            }
        }
        .padding(22)
        .frame(width: 460)
    }
}
