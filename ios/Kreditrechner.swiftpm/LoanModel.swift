import Foundation

// MARK: - Eingaben

enum Freq: Int, CaseIterable, Identifiable, Codable {
    case monthly = 12
    case quarterly = 4
    case yearly = 1

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .monthly: return "Monatlich"
        case .quarterly: return "pro Quartal"
        case .yearly: return "Jährlich"
        }
    }

    /// Name einer Periode, z. B. für „Zahlbetrag je Monat“
    var periodName: String {
        switch self {
        case .monthly: return "Monat"
        case .quarterly: return "Quartal"
        case .yearly: return "Jahr"
        }
    }

    /// Monate je Periode
    var months: Int { 12 / rawValue }
}

enum CalcMode: String, CaseIterable, Codable {
    case payment   // Zahlbetrag aus Laufzeit berechnen
    case term      // Laufzeit aus Zahlbetrag berechnen
}

enum Timing: String, CaseIterable, Codable {
    case pre    // Zahlung am Periodenanfang (wie iLohn+Kredit)
    case post   // Zahlung am Periodenende
}

struct LoanInput: Codable, Equatable {
    var name: String = ""
    var mode: CalcMode = .term
    var payFreq: Freq = .monthly
    var intFreq: Freq = .monthly
    var timing: Timing = .pre
    var principal: Double = 37000
    var rate: Double = 5
    var years: Int = 4
    var months: Int = 0
    var payment: Double = 850
    var sonder: Double = 0
    var balloon: Double = 0
    var start: Date = LoanInput.firstOfNextMonth()

    static func firstOfNextMonth() -> Date {
        let cal = Calendar.current
        let now = Date()
        let comps = cal.dateComponents([.year, .month], from: now)
        let first = cal.date(from: comps) ?? now
        return cal.date(byAdding: .month, value: 1, to: first) ?? now
    }

    static func firstOfMonth(_ d: Date) -> Date {
        let cal = Calendar.current
        return cal.date(from: cal.dateComponents([.year, .month], from: d)) ?? d
    }
}

// MARK: - Ergebnis

struct PlanRow: Identifiable {
    let t: Int
    let interest: Double
    let til: Double
    let extra: Double
    let pay: Double
    let rest: Double
    var id: Int { t }
}

struct YearSum: Identifiable {
    let year: Int
    var interest: Double = 0
    var til: Double = 0
    var extra: Double = 0
    var pay: Double = 0
    var rest: Double = 0
    var id: Int { year }
}

struct LoanResult {
    let payment: Double
    let rows: [PlanRow]
    let years: [YearSum]
    let interest: Double
    let extra: Double
    let paid: Double
    let total: Double
    let totalMonths: Int

    var count: Int { rows.count }
    var last: PlanRow { rows[rows.count - 1] }
}

struct LoanError: Error {
    let message: String
}

// MARK: - Rechenkern

func r2(_ x: Double) -> Double {
    ((x + Double.ulpOfOne) * 100).rounded() / 100
}

enum LoanCalc {

    /// Konformer Zinssatz je Zahlungsperiode
    static func periodRate(_ p: LoanInput) -> Double {
        let i = p.rate / 100
        let k = Double(p.intFreq.rawValue)
        let m = Double(p.payFreq.rawValue)
        return i == 0 ? 0 : pow(1 + i / k, k / m) - 1
    }

    static func periods(_ p: LoanInput) -> Int {
        let total = Double(p.years * 12 + p.months) / Double(p.payFreq.months)
        return max(1, Int((total - 1e-9).rounded(.up)))
    }

    /// Restschuld nach n Perioden ohne Begrenzung (linear im Zahlbetrag)
    static func rawEnd(_ p: LoanInput, pay: Double, n: Int, r: Double) -> Double {
        var b = p.principal
        let m = p.payFreq.rawValue
        for t in 1...n {
            if p.timing == .pre {
                b -= pay
                b += b * r
            } else {
                b += b * r
                b -= pay
            }
            if p.sonder > 0 && t % m == 0 { b -= p.sonder }
        }
        return b
    }

    static func calculate(_ input: LoanInput) -> Result<LoanResult, LoanError> {
        var p = input
        p.principal = max(0, p.principal)
        p.rate = max(0, p.rate)
        p.sonder = max(0, p.sonder)
        p.balloon = max(0, p.balloon)

        guard p.principal > 0 else {
            return .failure(LoanError(message: "Bitte eine Kreditsumme eingeben."))
        }

        let r = periodRate(p)
        let m = p.payFreq.rawValue
        var pay: Double
        var n = 0

        if p.mode == .payment {
            n = periods(p)
            let f0 = rawEnd(p, pay: 0, n: n, r: r)
            let f1 = rawEnd(p, pay: 1, n: n, r: r)
            pay = (f0 - p.balloon) / (f0 - f1)
            pay = (pay * 100 - 1e-6).rounded(.up) / 100
            if !(pay > 0) {
                return .failure(LoanError(message: "Mit diesen Werten ist keine regelmäßige Zahlung nötig – Sondertilgung oder Schlussrate decken den Kredit bereits."))
            }
        } else {
            pay = max(0, p.payment)
            let firstInterest = p.timing == .pre ? (p.principal - pay) * r : p.principal * r
            if !(pay > 0) {
                return .failure(LoanError(message: "Bitte einen Zahlbetrag größer als 0 eingeben."))
            }
            if pay <= firstInterest + 0.005 && !(p.sonder > 0) {
                return .failure(LoanError(message: "Der Zahlbetrag deckt nicht einmal die Zinsen (\(firstInterest.eur) € je \(p.payFreq.periodName)). Der Kredit würde nie getilgt."))
            }
        }

        var rows: [PlanRow] = []
        var b = p.principal
        var t = 0
        let limit = 1200

        while b > 0.004 && t < limit {
            t += 1
            var pt: Double
            let interest: Double
            if p.timing == .pre {
                pt = min(pay, b)
                let b1 = b - pt
                interest = r2(b1 * r)
                b = b1 + interest
            } else {
                interest = r2(b * r)
                let due = b + interest
                pt = min(pay, due)
                b = due - pt
            }
            var extra = 0.0
            if p.sonder > 0 && t % m == 0 && b > 0 {
                extra = min(p.sonder, b)
                b -= extra
            }
            if p.mode == .payment && t == n {
                pt += b          // Schlussrate / Restbetrag
                b = 0
            } else if p.mode == .term && p.balloon > 0 && b > 0 && b <= p.balloon + 0.004 {
                pt += b
                b = 0
            }
            b = r2(b)
            pt = r2(pt)
            rows.append(PlanRow(t: t, interest: interest, til: r2(pt - interest), extra: r2(extra), pay: pt, rest: b))
        }

        if b > 0.004 {
            return .failure(LoanError(message: "Der Kredit wäre nach 100 Jahren noch nicht getilgt. Bitte den Zahlbetrag erhöhen."))
        }

        let sumInterest = r2(rows.reduce(0) { $0 + $1.interest })
        let sumExtra = r2(rows.reduce(0) { $0 + $1.extra })
        let sumPaid = r2(rows.reduce(0) { $0 + $1.pay })

        return .success(LoanResult(
            payment: pay,
            rows: rows,
            years: yearGroups(rows, freq: p.payFreq),
            interest: sumInterest,
            extra: sumExtra,
            paid: sumPaid,
            total: r2(sumPaid + sumExtra),
            totalMonths: rows.count * p.payFreq.months
        ))
    }

    static func yearGroups(_ rows: [PlanRow], freq: Freq) -> [YearSum] {
        var groups: [YearSum] = []
        let m = freq.rawValue
        for (i, x) in rows.enumerated() {
            let y = i / m
            if y >= groups.count { groups.append(YearSum(year: y + 1)) }
            groups[y].interest += x.interest
            groups[y].til += x.til
            groups[y].extra += x.extra
            groups[y].pay += x.pay
            groups[y].rest = x.rest
        }
        for i in groups.indices {
            groups[i].interest = r2(groups[i].interest)
            groups[i].til = r2(groups[i].til)
            groups[i].extra = r2(groups[i].extra)
            groups[i].pay = r2(groups[i].pay)
        }
        return groups
    }

    static func dueDate(start: Date, t: Int, freq: Freq) -> Date {
        Calendar.current.date(byAdding: .month, value: (t - 1) * freq.months, to: start) ?? start
    }

    private static let monthYear: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "MM/yyyy"
        return f
    }()

    static func dueLabel(start: Date, t: Int, freq: Freq) -> String {
        monthYear.string(from: dueDate(start: start, t: t, freq: freq))
    }
}

// MARK: - Zahlenformat (deutsch)

let deLocale = Locale(identifier: "de_DE")

extension Double {
    /// 1.234,56
    var eur: String { formatted(.number.precision(.fractionLength(2)).locale(deLocale)) }
    /// 1.235
    var eur0: String { formatted(.number.precision(.fractionLength(0)).locale(deLocale)) }
    /// 12,3
    var de1: String { formatted(.number.precision(.fractionLength(1)).locale(deLocale)) }
}
