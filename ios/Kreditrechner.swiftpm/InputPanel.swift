import SwiftUI

struct InputPanel: View {
    @EnvironmentObject var store: LoanStore

    private var modeBinding: Binding<CalcMode> {
        Binding(get: { store.input.mode }, set: { store.setMode($0) })
    }

    private var yearsBinding: Binding<Int> {
        Binding(get: { store.input.years },
                set: { store.totalMonths = $0 * 12 + store.input.months })
    }

    private var startBinding: Binding<Date> {
        Binding(get: { store.input.start },
                set: { store.input.start = LoanInput.firstOfMonth($0) })
    }

    var body: some View {
        Form {
            Section {
                TextField("Bezeichnung, z. B. Autokredit", text: $store.input.name)
            }

            Section("Berechnung") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Berechnen")
                        Spacer()
                        Text(store.input.mode == .payment ? "Rate aus Laufzeit" : "Laufzeit aus Rate")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Picker("Berechnen", selection: modeBinding) {
                        Text("Zahlbetrag").tag(CalcMode.payment)
                        Text("Laufzeit").tag(CalcMode.term)
                    }
                    .pickerStyle(.segmented)
                }
                SegmentRow(title: "Zahlungen", selection: $store.input.payFreq)
                SegmentRow(title: "Zinsperiode", selection: $store.input.intFreq)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Zahlung fällig")
                    Picker("Zahlung fällig", selection: $store.input.timing) {
                        Text("Periodenanfang").tag(Timing.pre)
                        Text("Periodenende").tag(Timing.post)
                    }
                    .pickerStyle(.segmented)
                }
            }

            Section("Kredit") {
                VStack(spacing: 4) {
                    AmountField(title: "Kreditsumme", value: $store.input.principal)
                    Slider(value: $store.input.principal, in: 1000...300000, step: 500)
                }
                VStack(spacing: 4) {
                    HStack {
                        Text("Zinssatz p.a.")
                        Spacer()
                        NumberField(value: $store.input.rate, digits: 2, width: 80)
                        Text("%").foregroundStyle(.secondary)
                        Stepper("Zinssatz", value: $store.input.rate, in: 0...30, step: 0.05)
                            .labelsHidden()
                    }
                    Slider(value: $store.input.rate, in: 0...15, step: 0.05)
                }
            }

            Section {
                if store.input.mode == .payment {
                    Stepper(value: yearsBinding, in: 0...50) {
                        HStack { Text("Jahre"); Spacer(); Text("\(store.input.years)").monospacedDigit().bold() }
                    }
                    Stepper(value: $store.totalMonths, in: 1...600) {
                        HStack { Text("Monate"); Spacer(); Text("\(store.input.months)").monospacedDigit().bold() }
                    }
                } else if let r = store.result {
                    LabeledContent("Laufzeit") {
                        Text("\(r.totalMonths / 12) Jahre \(r.totalMonths % 12) Monate")
                            .bold().foregroundStyle(Color.tilgung)
                    }
                } else {
                    LabeledContent("Laufzeit", value: "–")
                }
            } header: {
                Text("Laufzeit")
            } footer: {
                if store.input.mode == .term { Text("Wird aus dem Zahlbetrag berechnet.") }
            }

            Section {
                if store.input.mode == .term {
                    HStack {
                        AmountField(title: "Zahlbetrag / \(store.input.payFreq.periodName)", value: $store.input.payment)
                        Stepper("Zahlbetrag", value: $store.input.payment, in: 0...10_000_000, step: 10)
                            .labelsHidden()
                    }
                } else if let r = store.result {
                    LabeledContent("Zahlbetrag / \(store.input.payFreq.periodName)") {
                        Text("\(r.payment.eur) €").bold().foregroundStyle(Color.tilgung)
                    }
                } else {
                    LabeledContent("Zahlbetrag", value: "–")
                }
            } header: {
                Text("Rate")
            } footer: {
                if store.input.mode == .payment { Text("Wird aus der Laufzeit berechnet.") }
            }

            Section("Extras") {
                AmountField(title: "Jährl. Sondertilgung", value: $store.input.sonder)
                AmountField(title: "Schlussrate", value: $store.input.balloon)
                DatePicker("Erste Zahlung", selection: startBinding, displayedComponents: .date)
                    .environment(\.locale, deLocale)
            }

            Section {
                Button("Auf Beispielwerte zurücksetzen", role: .destructive) { store.reset() }
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

struct SegmentRow: View {
    let title: String
    @Binding var selection: Freq

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
            Picker(title, selection: $selection) {
                ForEach(Freq.allCases) { f in
                    Text(f.label).tag(f)
                }
            }
            .pickerStyle(.segmented)
        }
    }
}

/// Zahlenfeld mit deutschem Format (Komma), übernimmt den Wert beim Verlassen
struct NumberField: View {
    @Binding var value: Double
    var digits: Int = 2
    var width: CGFloat = 150

    var body: some View {
        TextField("0", value: $value, format: .number.precision(.fractionLength(digits)).locale(deLocale))
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .frame(width: width)
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct AmountField: View {
    let title: String
    @Binding var value: Double

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            NumberField(value: $value)
            Text("€").foregroundStyle(.secondary)
        }
    }
}
