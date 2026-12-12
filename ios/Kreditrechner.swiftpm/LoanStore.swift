import Foundation
import SwiftUI

final class LoanStore: ObservableObject {
    @Published var input: LoanInput {
        didSet {
            if input != oldValue {
                recalc()
                save()
            }
        }
    }

    @Published private(set) var outcome: Result<LoanResult, LoanError> = .failure(LoanError(message: ""))

    private let key = "kreditrechner.input.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(LoanInput.self, from: data) {
            input = saved
        } else {
            input = LoanInput()
        }
        recalc()
    }

    var result: LoanResult? {
        if case .success(let r) = outcome { return r }
        return nil
    }

    var errorText: String? {
        if case .failure(let e) = outcome, !e.message.isEmpty { return e.message }
        return nil
    }

    private func recalc() {
        outcome = LoanCalc.calculate(input)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(input) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    /// Beim Umschalten wird der zuletzt berechnete Wert übernommen.
    func setMode(_ newMode: CalcMode) {
        guard newMode != input.mode else { return }
        var i = input
        if let r = result {
            if i.mode == .payment {
                i.payment = r.payment
            } else {
                i.years = r.totalMonths / 12
                i.months = r.totalMonths % 12
            }
        }
        i.mode = newMode
        input = i
    }

    /// Laufzeit in Monaten (1 bis 600)
    var totalMonths: Int {
        get { input.years * 12 + input.months }
        set {
            let t = min(600, max(1, newValue))
            var i = input
            i.years = t / 12
            i.months = t % 12
            input = i
        }
    }

    func reset() {
        input = LoanInput()
    }

    // Text für die Zwischenablage (Tabulator-getrennt, passt in Excel/Numbers)
    func tableText() -> String {
        guard let r = result else { return "" }
        var lines = ["Nr.\tFällig\tZins\tTilgung\tSondertilgung\tZahlung\tRestschuld",
                     "0\tAuszahlung\t\t\t\t\t\(input.principal.eur)"]
        for x in r.rows {
            lines.append([String(x.t),
                          LoanCalc.dueLabel(start: input.start, t: x.t, freq: input.payFreq),
                          x.interest.eur, x.til.eur, x.extra.eur, x.pay.eur, x.rest.eur].joined(separator: "\t"))
        }
        return lines.joined(separator: "\n")
    }
}
