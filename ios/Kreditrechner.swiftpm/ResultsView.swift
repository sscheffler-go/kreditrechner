import SwiftUI
import Charts

struct ResultsView: View {
    @EnvironmentObject var store: LoanStore
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 12) {
            if let r = store.result {
                KPIGrid(result: r, input: store.input)
                    .padding(.horizontal)
            } else if let e = store.errorText {
                Label(e, systemImage: "exclamationmark.triangle.fill")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.6)))
                    .padding(.horizontal)
            }

            Picker("Ansicht", selection: $tab) {
                Text("Tilgungsplan").tag(0)
                Text("Aufteilung").tag(1)
                Text("Kreditverlauf").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            if let r = store.result {
                switch tab {
                case 0:
                    PlanTable(result: r, input: store.input)
                case 1:
                    ScrollView { SplitView(result: r).padding() }
                default:
                    ScrollView { FlowView(result: r, principal: store.input.principal).padding() }
                }
            } else {
                Spacer()
            }
        }
        .padding(.top, 12)
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Kennzahlen

struct KPIGrid: View {
    let result: LoanResult
    let input: LoanInput

    var body: some View {
        let r = result
        let lastDiffers = abs(r.last.pay - r.payment) > 0.009
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], spacing: 10) {
            KPI(title: "Zahlbetrag je \(input.payFreq.periodName)",
                value: "\(r.payment.eur) €",
                note: lastDiffers ? "letzte Zahlung \(r.last.pay.eur) €" : "gleichbleibend",
                accent: true)
            KPI(title: "Laufzeit",
                value: "\(r.totalMonths / 12) J. \(r.totalMonths % 12) M.",
                note: "\(r.count) Zahlungen · bis \(LoanCalc.dueLabel(start: input.start, t: r.count, freq: input.payFreq))")
            KPI(title: "Zinsen gesamt",
                value: "\(r.interest.eur) €",
                note: "\((r.interest / input.principal * 100).de1) % der Kreditsumme")
            KPI(title: "Gesamtkosten",
                value: "\(r.total.eur) €",
                note: r.extra > 0 ? "inkl. \(r.extra.eur) € Sondertilgung" : "Summe aller Zahlungen")
        }
    }
}

struct KPI: View {
    let title: String
    let value: String
    let note: String
    var accent = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.footnote).foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
                .foregroundStyle(accent ? Color.tilgung : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Tilgungsplan

struct PlanTable: View {
    let result: LoanResult
    let input: LoanInput

    enum Item: Identifiable {
        case start
        case row(PlanRow)
        case year(YearSum)

        var id: String {
            switch self {
            case .start: return "s"
            case .row(let r): return "r\(r.t)"
            case .year(let y): return "y\(y.year)"
            }
        }
    }

    private var items: [Item] {
        var out: [Item] = [.start]
        let m = input.payFreq.rawValue
        for (i, row) in result.rows.enumerated() {
            out.append(.row(row))
            if m > 1 && ((i + 1) % m == 0 || i == result.rows.count - 1) {
                out.append(.year(result.years[i / m]))
            }
        }
        return out
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 700)
            ScrollView(.horizontal, showsIndicators: false) {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                        Section {
                            ForEach(items) { item in
                                line(item)
                                Divider().opacity(0.5)
                            }
                        } header: {
                            header
                        }
                    }
                }
                .frame(width: width, height: geo.size.height)
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
    }

    private var header: some View {
        HStack(spacing: 0) {
            cell("Nr.", w: 50, align: .leading)
            cell("Fällig", w: 84, align: .leading)
            cell("Zins")
            cell("Tilgung")
            cell("Sondertilg.")
            cell("Zahlung")
            cell("Restschuld")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.vertical, 10)
        .background(Color.navy)
    }

    @ViewBuilder
    private func line(_ item: Item) -> some View {
        switch item {
        case .start:
            HStack(spacing: 0) {
                cell("0", w: 50, align: .leading).foregroundStyle(.secondary)
                cell(LoanCalc.dueLabel(start: input.start, t: 1, freq: input.payFreq), w: 84, align: .leading).foregroundStyle(.secondary)
                cell(""); cell(""); cell("")
                cell("Auszahlung").foregroundStyle(.secondary)
                cell(input.principal.eur).bold()
            }
            .italic()
            .padding(.vertical, 8)
        case .row(let x):
            HStack(spacing: 0) {
                cell("\(x.t)", w: 50, align: .leading).foregroundStyle(.secondary)
                cell(LoanCalc.dueLabel(start: input.start, t: x.t, freq: input.payFreq), w: 84, align: .leading).foregroundStyle(.secondary)
                cell(x.interest.eur).foregroundStyle(Color.zinsen)
                cell(x.til.eur).foregroundStyle(Color.tilgung)
                cell(x.extra > 0 ? x.extra.eur : "").foregroundStyle(Color.sonder)
                cell(x.pay.eur)
                cell(x.rest.eur).bold()
            }
            .padding(.vertical, 8)
        case .year(let y):
            HStack(spacing: 0) {
                cell("\(y.year). Jahr", w: 134, align: .leading)
                cell(y.interest.eur).foregroundStyle(Color.zinsen)
                cell(y.til.eur).foregroundStyle(Color.tilgung)
                cell(y.extra > 0 ? y.extra.eur : "").foregroundStyle(Color.sonder)
                cell(y.pay.eur)
                cell(y.rest.eur)
            }
            .font(.subheadline.bold())
            .padding(.vertical, 8)
            .background(Color(.tertiarySystemFill))
        }
    }

    private func cell(_ text: String, w: CGFloat? = nil, align: Alignment = .trailing) -> some View {
        Text(text)
            .monospacedDigit()
            .lineLimit(1)
            .frame(width: w, alignment: align)
            .frame(maxWidth: w == nil ? .infinity : w, alignment: align)
            .padding(.horizontal, 10)
    }
}

// MARK: - Aufteilung

struct SplitPart: Identifiable {
    let name: String
    let value: Double
    let color: Color
    var id: String { name }
}

struct SplitView: View {
    let result: LoanResult

    private var parts: [SplitPart] {
        [SplitPart(name: "Tilgung (Raten)", value: r2(result.paid - result.interest), color: .tilgung),
         SplitPart(name: "Sondertilgung", value: result.extra, color: .sonder),
         SplitPart(name: "Zinsen", value: result.interest, color: .zinsen)]
            .filter { $0.value > 0.004 }
    }

    var body: some View {
        let total = parts.reduce(0) { $0 + $1.value }
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 32) {
                donut(total: total).frame(width: 260, height: 260)
                list(total: total)
            }
            VStack(spacing: 24) {
                donut(total: total).frame(width: 240, height: 240)
                list(total: total)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func donut(total: Double) -> some View {
        ZStack {
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in
                let from = parts.prefix(i).reduce(0) { $0 + $1.value } / total
                let to = from + p.value / total
                Circle()
                    .trim(from: from, to: max(from, to - (parts.count > 1 ? 0.004 : 0)))
                    .stroke(p.color, style: StrokeStyle(lineWidth: 40, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 2) {
                Text("Gesamtkosten").font(.caption).foregroundStyle(.secondary)
                Text("\(total.eur0) €").font(.title3.bold()).monospacedDigit()
            }
        }
        .padding(20)
    }

    private func list(total: Double) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(parts) { p in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        RoundedRectangle(cornerRadius: 3).fill(p.color).frame(width: 12, height: 12)
                        Text(p.name)
                        Spacer()
                        Text("\(p.value.eur) €").bold().monospacedDigit()
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(.tertiarySystemFill))
                            Capsule().fill(p.color).frame(width: g.size.width * p.value / total)
                        }
                    }
                    .frame(height: 10)
                    Text("\((p.value / total * 100).de1) % der Gesamtkosten")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Text("Zinsen im Verhältnis zur Kreditsumme")
                Spacer()
                Text("\((result.interest / max(1, result.paid + result.extra - result.interest) * 100).de1) %").bold()
            }
            .font(.subheadline)
        }
        .frame(maxWidth: 520)
    }
}

// MARK: - Kreditverlauf

struct RestPoint: Identifiable {
    let year: Int
    let rest: Double
    var id: Int { year }
}

struct FlowView: View {
    let result: LoanResult
    let principal: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Zahlungen je Kreditjahr").font(.headline)
                Chart {
                    ForEach(result.years) { y in
                        BarMark(x: .value("Jahr", "\(y.year)"), y: .value("Betrag", y.til))
                            .foregroundStyle(by: .value("Art", "Tilgung"))
                        BarMark(x: .value("Jahr", "\(y.year)"), y: .value("Betrag", y.extra))
                            .foregroundStyle(by: .value("Art", "Sondertilgung"))
                        BarMark(x: .value("Jahr", "\(y.year)"), y: .value("Betrag", y.interest))
                            .foregroundStyle(by: .value("Art", "Zinsen"))
                    }
                }
                .chartForegroundStyleScale(["Tilgung": Color.tilgung, "Sondertilgung": Color.sonder, "Zinsen": Color.zinsen])
                .chartYAxis {
                    AxisMarks { v in
                        AxisGridLine()
                        AxisValueLabel {
                            if let d = v.as(Double.self) { Text(d.eur0) }
                        }
                    }
                }
                .frame(height: 280)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Restschuld am Ende jedes Kreditjahres").font(.headline)
                Chart {
                    ForEach(points) { p in
                        AreaMark(x: .value("Jahr", p.year), y: .value("Restschuld", p.rest))
                            .foregroundStyle(Color.tilgung.opacity(0.15))
                        LineMark(x: .value("Jahr", p.year), y: .value("Restschuld", p.rest))
                            .foregroundStyle(Color.tilgung)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                        PointMark(x: .value("Jahr", p.year), y: .value("Restschuld", p.rest))
                            .foregroundStyle(Color.tilgung)
                            .symbolSize(30)
                    }
                }
                .chartYAxis {
                    AxisMarks { v in
                        AxisGridLine()
                        AxisValueLabel {
                            if let d = v.as(Double.self) { Text(d.eur0) }
                        }
                    }
                }
                .frame(height: 220)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private var points: [RestPoint] {
        [RestPoint(year: 0, rest: principal)] + result.years.map { RestPoint(year: $0.year, rest: $0.rest) }
    }
}
