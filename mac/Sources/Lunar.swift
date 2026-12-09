import Foundation

struct LDate: Hashable {
    var d: Int, m: Int, y: Int, leap: Bool
    var short: String { "\(d)/\(m)\(leap ? " nhuận" : "") ÂL" }
}

struct LMonth { let start: Int; let len: Int }

/// Thuật toán âm lịch Việt Nam của Hồ Ngọc Đức, múi giờ UTC+7.
enum Lunar {
    static let tz = 7.0
    private static var cache: [String: LMonth?] = [:]

    static func INT(_ x: Double) -> Int { Int(floor(x)) }

    static func jd(_ d: Int, _ m: Int, _ y: Int) -> Int {
        let a = (14 - m) / 12, yy = y + 4800 - a, mm = m + 12 * a - 3
        return d + (153 * mm + 2) / 5 + 365 * yy + yy / 4 - yy / 100 + yy / 400 - 32045
    }

    static func date(_ jd: Int) -> (d: Int, m: Int, y: Int) {
        let a = jd + 32044, b = (4 * a + 3) / 146097, c = a - b * 146097 / 4
        let d = (4 * c + 3) / 1461, e = c - 1461 * d / 4, m = (5 * e + 2) / 153
        return (e - (153 * m + 2) / 5 + 1, m + 3 - 12 * (m / 10), b * 100 + d - 4800 + m / 10)
    }

    static func newMoon(_ k: Int) -> Double {
        let kk = Double(k), T = kk / 1236.85, T2 = T * T, T3 = T2 * T, dr = Double.pi / 180
        var jd1 = 2415020.75933 + 29.53058868 * kk + 0.0001178 * T2 - 0.000000155 * T3
        jd1 += 0.00033 * sin((166.56 + 132.87 * T - 0.009173 * T2) * dr)
        let M = 359.2242 + 29.10535608 * kk - 0.0000333 * T2 - 0.00000347 * T3
        let Mpr = 306.0253 + 385.81691806 * kk + 0.0107306 * T2 + 0.00001236 * T3
        let F = 21.2964 + 390.67050646 * kk - 0.0016528 * T2 - 0.00000239 * T3
        var c1 = (0.1734 - 0.000393 * T) * sin(M * dr) + 0.0021 * sin(2 * dr * M)
        c1 = c1 - 0.4068 * sin(Mpr * dr) + 0.0161 * sin(dr * 2 * Mpr)
        c1 = c1 - 0.0004 * sin(dr * 3 * Mpr)
        c1 = c1 + 0.0104 * sin(dr * 2 * F) - 0.0051 * sin(dr * (M + Mpr))
        c1 = c1 - 0.0074 * sin(dr * (M - Mpr)) + 0.0004 * sin(dr * (2 * F + M))
        c1 = c1 - 0.0004 * sin(dr * (2 * F - M)) - 0.0006 * sin(dr * (2 * F + Mpr))
        c1 = c1 + 0.0010 * sin(dr * (2 * F - Mpr)) + 0.0005 * sin(dr * (2 * Mpr + M))
        let dt: Double
        if T < -11 { dt = 0.001 + 0.000839 * T + 0.0002261 * T2 - 0.00000845 * T3 - 0.000000081 * T * T3 }
        else { dt = -0.000278 + 0.000265 * T + 0.000262 * T2 }
        return jd1 + c1 - dt
    }

    static func sunLong(_ jdn: Double) -> Double {
        let T = (jdn - 2451545.0) / 36525, T2 = T * T, dr = Double.pi / 180
        let M = 357.52910 + 35999.05030 * T - 0.0001559 * T2 - 0.00000048 * T * T2
        let L0 = 280.46645 + 36000.76983 * T + 0.0003032 * T2
        var DL = (1.914600 - 0.004817 * T - 0.000014 * T2) * sin(dr * M)
        DL += (0.019993 - 0.000101 * T) * sin(dr * 2 * M) + 0.000290 * sin(dr * 3 * M)
        var L = (L0 + DL) * dr
        L = L - Double.pi * 2 * floor(L / (Double.pi * 2))
        return L
    }

    static func nmDay(_ k: Int) -> Int { INT(newMoon(k) + 0.5 + tz / 24) }
    static func sunSeg(_ d: Int) -> Int { INT(sunLong(Double(d) - 0.5 - tz / 24) / Double.pi * 6) }

    static func month11(_ y: Int) -> Int {
        let off = jd(31, 12, y) - 2415021
        let k = INT(Double(off) / 29.530588853)
        var nm = nmDay(k)
        if sunSeg(nm) >= 9 { nm = nmDay(k - 1) }
        return nm
    }

    static func leapOffset(_ a11: Int) -> Int {
        let k = INT((Double(a11) - 2415021.076998695) / 29.530588853 + 0.5)
        var last = 0, i = 1, arc = sunSeg(nmDay(k + i))
        repeat { last = arc; i += 1; arc = sunSeg(nmDay(k + i)) } while arc != last && i < 14
        return i - 1
    }

    /// Dương lịch (theo số ngày Julius) -> âm lịch.
    static func lunar(_ dn: Int) -> LDate {
        let (_, _, yy) = date(dn)
        let k = INT((Double(dn) - 2415021.076998695) / 29.530588853)
        var ms = nmDay(k + 1)
        if ms > dn { ms = nmDay(k) }
        var a11 = month11(yy), b11 = a11, ly: Int
        if a11 >= ms { ly = yy; a11 = month11(yy - 1) } else { ly = yy + 1; b11 = month11(yy + 1) }
        let ld = dn - ms + 1, diff = INT(Double(ms - a11) / 29)
        var leap = false, lm = diff + 11
        if b11 - a11 > 365 {
            let lo = leapOffset(a11)
            if diff >= lo { lm = diff + 10; if diff == lo { leap = true } }
        }
        if lm > 12 { lm -= 12 }
        if lm >= 11 && diff < 4 { ly -= 1 }
        return LDate(d: ld, m: lm, y: ly, leap: leap)
    }

    /// Ngày đầu tháng âm và số ngày của tháng; nil nếu tháng nhuận không tồn tại.
    static func month(_ lm: Int, _ ly: Int, leap: Bool) -> LMonth? {
        let key = "\(lm)-\(ly)-\(leap)"
        if let c = cache[key] { return c }
        var a11: Int, b11: Int
        if lm < 11 { a11 = month11(ly - 1); b11 = month11(ly) } else { a11 = month11(ly); b11 = month11(ly + 1) }
        let k = INT(0.5 + (Double(a11) - 2415021.076998695) / 29.530588853)
        var off = lm - 11
        if off < 0 { off += 12 }
        var result: LMonth? = nil
        var valid = true
        if b11 - a11 > 365 {
            let lo = leapOffset(a11)
            var lpm = lo - 2
            if lpm < 0 { lpm += 12 }
            if leap && lm != lpm { valid = false }
            else if leap || off >= lo { off += 1 }
        } else if leap { valid = false }
        if valid {
            let s = nmDay(k + off)
            result = LMonth(start: s, len: nmDay(k + off + 1) - s)
        }
        cache[key] = result
        return result
    }

    static let monthNames = ["Giêng", "Hai", "Ba", "Tư", "Năm", "Sáu", "Bảy", "Tám", "Chín", "Mười", "Mười Một", "Chạp"]
    static let can = ["Giáp", "Ất", "Bính", "Đinh", "Mậu", "Kỷ", "Canh", "Tân", "Nhâm", "Quý"]
    static let chi = ["Tý", "Sửu", "Dần", "Mão", "Thìn", "Tỵ", "Ngọ", "Mùi", "Thân", "Dậu", "Tuất", "Hợi"]
    static let weekdays = ["Chủ nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"]
    static func yearName(_ y: Int) -> String { can[(y + 6) % 10] + " " + chi[(y + 8) % 12] }
    static func dayName(_ jd: Int) -> String { can[(jd + 9) % 10] + " " + chi[(jd + 1) % 12] }
    static func monthName(_ m: Int, _ y: Int) -> String { can[(y * 12 + m + 3) % 10] + " " + chi[(m + 1) % 12] }
    /// 0 = Chủ nhật
    static func weekday(_ jd: Int) -> Int { (jd + 1) % 7 }

    static func today() -> Int {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return jd(c.day!, c.month!, c.year!)
    }
    static func toDate(_ j: Int) -> Date {
        let (d, m, y) = date(j)
        return Calendar.current.date(from: DateComponents(year: y, month: m, day: d))!
    }
    static func solarText(_ j: Int) -> String { let (d, m, y) = date(j); return "\(d)/\(m)/\(y)" }
}
