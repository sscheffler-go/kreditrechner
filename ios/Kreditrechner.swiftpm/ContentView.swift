import SwiftUI
import UIKit

extension Color {
    static let navy = Color(red: 11 / 255, green: 46 / 255, blue: 87 / 255)
    static let tilgung = Color(red: 0x2A / 255, green: 0x78 / 255, blue: 0xD6 / 255)
    static let zinsen = Color(red: 0xE0 / 255, green: 0x60 / 255, blue: 0x3F / 255)
    static let sonder = Color(red: 0x8A / 255, green: 0x63 / 255, blue: 0xD2 / 255)
}

struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}

struct ContentView: View {
    @EnvironmentObject var store: LoanStore
    @State private var exportFile: ExportFile?
    @State private var message: String?
    @State private var compactTab = 0

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                if geo.size.width >= 1000 {
                    HStack(spacing: 0) {
                        InputPanel()
                            .frame(width: 400)
                        Divider()
                        ResultsView()
                    }
                } else {
                    TabView(selection: $compactTab) {
                        InputPanel()
                            .tabItem { Label("Eingaben", systemImage: "slider.horizontal.3") }
                            .tag(0)
                        ResultsView()
                            .tabItem { Label("Ergebnis", systemImage: "tablecells") }
                            .tag(1)
                    }
                }
            }
            .navigationTitle(store.input.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Kreditrechner" : store.input.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.navy, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        UIPasteboard.general.string = store.tableText()
                        flash("Tilgungsplan kopiert – in Excel oder Numbers einfügen.")
                    } label: {
                        Label("Kopieren", systemImage: "doc.on.doc")
                    }
                    .disabled(store.result == nil)

                    Button {
                        exportExcel()
                    } label: {
                        Label("Excel-Export", systemImage: "square.and.arrow.up")
                    }
                    .disabled(store.result == nil)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { hideKeyboard() }
                }
            }
            .overlay(alignment: .bottom) {
                if let message {
                    Text(message)
                        .font(.callout)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .padding(.bottom, 30)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .sheet(item: $exportFile) { file in
                ShareSheet(items: [file.url])
            }
        }
    }

    private func exportExcel() {
        guard let r = store.result else { return }
        let data = XLSXWriter.build(input: store.input, result: r)
        let base = store.input.name
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " _.-")).inverted)
            .joined()
            .trimmingCharacters(in: .whitespaces)
        let name = (base.isEmpty ? "Kredit" : base) + " Tilgungsplan.xlsx"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            exportFile = ExportFile(url: url)
        } catch {
            flash("Die Excel-Datei konnte nicht erstellt werden.")
        }
    }

    private func flash(_ text: String) {
        withAnimation { message = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            withAnimation { if message == text { message = nil } }
        }
    }
}

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// Teilen-Menü: In Dateien sichern, in Excel öffnen, per Mail senden …
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
