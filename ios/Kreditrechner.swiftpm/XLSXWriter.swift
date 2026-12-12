import Foundation

/// Erzeugt eine echte Excel-Datei (.xlsx) ohne fremde Bibliothek.
/// Blätter: Übersicht, Tilgungsplan (mit Summenformeln), Jahresübersicht.
enum XLSXWriter {

    // Stile: 0 normal, 1 fett, 2 Betrag, 3 Betrag fett (Summe), 4 Kopfzeile, 5 Prozent, 6 Titel
    enum Cell {
        case empty
        case text(String, Int)
        case num(Double, Int)
        case formula(String, Double, Int)
    }

    static func build(input p: LoanInput, result res: LoanResult) -> Data {
        let money = { (v: Double) -> Cell in .num(v, 2) }
        let head = { (s: String) -> Cell in .text(s, 4) }
        let txt = { (s: String) -> Cell in .text(s, 0) }

        // Tilgungsplan
        var plan: [[Cell]] = [
            [head("Nr."), head("Fällig"), head("Zins"), head("Tilgung"), head("Sondertilgung"), head("Zahlung"), head("Restschuld")],
            [.num(0, 0), txt("Auszahlung"), .empty, .empty, .empty, .empty, money(p.principal)]
        ]
        for x in res.rows {
            plan.append([.num(Double(x.t), 0),
                         txt(LoanCalc.dueLabel(start: p.start, t: x.t, freq: p.payFreq)),
                         money(x.interest), money(x.til), money(x.extra), money(x.pay), money(x.rest)])
        }
        let last = plan.count
        plan.append([.text("Summe", 1), .empty,
                     .formula("SUM(C3:C\(last))", res.interest, 3),
                     .formula("SUM(D3:D\(last))", r2(res.paid - res.interest), 3),
                     .formula("SUM(E3:E\(last))", res.extra, 3),
                     .formula("SUM(F3:F\(last))", res.paid, 3),
                     .empty])

        // Jahresübersicht
        var years: [[Cell]] = [[head("Kreditjahr"), head("Zinsen"), head("Tilgung"), head("Sondertilgung"), head("Zahlungen"), head("Restschuld Jahresende")]]
        for y in res.years {
            years.append([.num(Double(y.year), 0), money(y.interest), money(y.til), money(y.extra), money(y.pay), money(y.rest)])
        }
        let yl = years.count
        years.append([.text("Summe", 1),
                      .formula("SUM(B2:B\(yl))", res.interest, 3),
                      .formula("SUM(C2:C\(yl))", r2(res.paid - res.interest), 3),
                      .formula("SUM(D2:D\(yl))", res.extra, 3),
                      .formula("SUM(E2:E\(yl))", res.paid, 3),
                      .empty])

        // Übersicht
        let df = DateFormatter()
        df.locale = deLocale
        df.dateFormat = "dd.MM.yyyy"
        let title = p.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Kreditberechnung" : p.name
        let sumRow = last + 1
        let overview: [[Cell]] = [
            [.text(title, 6)],
            [],
            [.text("Eingaben", 1)],
            [txt("Kreditsumme"), money(p.principal)],
            [txt("Zinssatz p.a."), .num(p.rate / 100, 5)],
            [txt("Zahlungen"), txt(p.payFreq.label)],
            [txt("Zinsperiode"), txt(p.intFreq.label)],
            [txt("Zahlung fällig"), txt(p.timing == .pre ? "Periodenanfang" : "Periodenende")],
            [txt("Jährliche Sondertilgung"), money(p.sonder)],
            [txt("Schlussrate"), money(p.balloon)],
            [txt("Erste Zahlung"), txt(LoanCalc.dueLabel(start: p.start, t: 1, freq: p.payFreq))],
            [],
            [.text("Ergebnis", 1)],
            [txt("Zahlbetrag je \(p.payFreq.periodName)"), money(res.payment)],
            [txt("Letzte Zahlung"), money(res.last.pay)],
            [txt("Anzahl Zahlungen"), .num(Double(res.count), 0)],
            [txt("Laufzeit"), txt("\(res.totalMonths / 12) Jahr(e) \(res.totalMonths % 12) Monat(e)")],
            [txt("Zinsen gesamt"), .formula("'Tilgungsplan'!C\(sumRow)", res.interest, 2)],
            [txt("Sondertilgungen gesamt"), .formula("'Tilgungsplan'!E\(sumRow)", res.extra, 2)],
            [txt("Gesamtkosten (alle Zahlungen)"), .formula("'Tilgungsplan'!F\(sumRow)+'Tilgungsplan'!E\(sumRow)", res.total, 3)],
            [],
            [txt("Erstellt am \(df.string(from: Date()))")]
        ]

        let sheets: [(String, String)] = [
            ("Übersicht", sheetXML(overview, widths: [32, 22], freeze: 0)),
            ("Tilgungsplan", sheetXML(plan, widths: [8, 12, 14, 14, 15, 14, 16], freeze: 1)),
            ("Jahresübersicht", sheetXML(years, widths: [11, 14, 14, 15, 14, 22], freeze: 1))
        ]

        let ns = "http://schemas.openxmlformats.org/"
        var files: [(String, String)] = []

        var ct = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="\#(ns)package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>"#
        for i in sheets.indices {
            ct += #"<Override PartName="/xl/worksheets/sheet\#(i + 1).xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>"#
        }
        ct += "</Types>"
        files.append(("[Content_Types].xml", ct))

        files.append(("_rels/.rels", #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="\#(ns)package/2006/relationships"><Relationship Id="rId1" Type="\#(ns)officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>"#))

        var wb = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="\#(ns)spreadsheetml/2006/main" xmlns:r="\#(ns)officeDocument/2006/relationships"><sheets>"#
        for (i, s) in sheets.enumerated() {
            wb += #"<sheet name="\#(esc(s.0))" sheetId="\#(i + 1)" r:id="rId\#(i + 1)"/>"#
        }
        wb += #"</sheets><calcPr calcId="191029" fullCalcOnLoad="1"/></workbook>"#
        files.append(("xl/workbook.xml", wb))

        var rels = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="\#(ns)package/2006/relationships">"#
        for i in sheets.indices {
            rels += #"<Relationship Id="rId\#(i + 1)" Type="\#(ns)officeDocument/2006/relationships/worksheet" Target="worksheets/sheet\#(i + 1).xml"/>"#
        }
        rels += #"<Relationship Id="rId\#(sheets.count + 1)" Type="\#(ns)officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>"#
        files.append(("xl/_rels/workbook.xml.rels", rels))

        files.append(("xl/styles.xml", stylesXML(ns: ns)))

        for (i, s) in sheets.enumerated() {
            files.append(("xl/worksheets/sheet\(i + 1).xml", s.1))
        }

        return zip(files.map { ($0.0, Data($0.1.utf8)) })
    }

    // MARK: Blatt

    static func sheetXML(_ rows: [[Cell]], widths: [Double], freeze: Int) -> String {
        var body = ""
        for (ri, row) in rows.enumerated() {
            body += "<row r=\"\(ri + 1)\">"
            for (ci, cell) in row.enumerated() {
                let ref = colLetter(ci) + String(ri + 1)
                switch cell {
                case .empty:
                    break
                case .text(let s, let st):
                    body += "<c r=\"\(ref)\"\(styleAttr(st)) t=\"inlineStr\"><is><t xml:space=\"preserve\">\(esc(s))</t></is></c>"
                case .num(let v, let st):
                    body += "<c r=\"\(ref)\"\(styleAttr(st))><v>\(numString(v))</v></c>"
                case .formula(let f, let v, let st):
                    body += "<c r=\"\(ref)\"\(styleAttr(st))><f>\(esc(f))</f><v>\(numString(v))</v></c>"
                }
            }
            body += "</row>"
        }
        let views: String
        if freeze > 0 {
            views = "<sheetViews><sheetView workbookViewId=\"0\"><pane ySplit=\"\(freeze)\" topLeftCell=\"A\(freeze + 1)\" activePane=\"bottomLeft\" state=\"frozen\"/></sheetView></sheetViews>"
        } else {
            views = "<sheetViews><sheetView workbookViewId=\"0\"/></sheetViews>"
        }
        var cols = "<cols>"
        for (i, w) in widths.enumerated() {
            cols += "<col min=\"\(i + 1)\" max=\"\(i + 1)\" width=\"\(w)\" customWidth=\"1\"/>"
        }
        cols += "</cols>"
        return "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\">" + views + cols + "<sheetData>" + body + "</sheetData></worksheet>"
    }

    static func stylesXML(ns: String) -> String {
        ##"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="\##(ns)spreadsheetml/2006/main"><numFmts count="1"><numFmt numFmtId="164" formatCode="#,##0.00\ &quot;€&quot;"/></numFmts><fonts count="4"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font><font><b/><sz val="16"/><color rgb="FF0B2E57"/><name val="Calibri"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF0B2E57"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border><border><left/><right/><top style="thin"/><bottom style="double"/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="7"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/><xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/><xf numFmtId="164" fontId="1" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyBorder="1"/><xf numFmtId="0" fontId="2" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="center"/></xf><xf numFmtId="10" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/><xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs><cellStyles count="1"><cellStyle name="Standard" xfId="0" builtinId="0"/></cellStyles></styleSheet>"##
    }

    static func styleAttr(_ s: Int) -> String { s > 0 ? " s=\"\(s)\"" : "" }

    /// Punkt als Dezimaltrennzeichen, wie Excel es intern erwartet
    static func numString(_ v: Double) -> String {
        if v == v.rounded() && abs(v) < 1e15 { return String(Int64(v)) }
        return String(format: "%.15g", locale: Locale(identifier: "en_US_POSIX"), v)
    }

    static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func colLetter(_ index: Int) -> String {
        var i = index + 1
        var s = ""
        while i > 0 {
            let m = (i - 1) % 26
            s = String(Character(Unicode.Scalar(UInt8(65 + m)))) + s
            i = (i - 1) / 26
        }
        return s
    }

    // MARK: ZIP (unkomprimiert, reicht für .xlsx)

    static let crcTable: [UInt32] = (0..<256).map { n -> UInt32 in
        var c = UInt32(n)
        for _ in 0..<8 {
            c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1
        }
        return c
    }

    static func crc32(_ data: Data) -> UInt32 {
        var c: UInt32 = 0xFFFFFFFF
        for b in data {
            c = crcTable[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8)
        }
        return c ^ 0xFFFFFFFF
    }

    static func zip(_ files: [(String, Data)]) -> Data {
        var out = Data()
        var central = Data()
        for (name, data) in files {
            let nameData = Data(name.utf8)
            let crc = crc32(data)
            let offset = UInt32(out.count)
            let size = UInt32(data.count)

            out.le32(0x04034b50); out.le16(20); out.le16(0x0800); out.le16(0)
            out.le16(0); out.le16(0x21); out.le32(crc); out.le32(size); out.le32(size)
            out.le16(nameData.count); out.le16(0)
            out.append(nameData); out.append(data)

            central.le32(0x02014b50); central.le16(20); central.le16(20); central.le16(0x0800); central.le16(0)
            central.le16(0); central.le16(0x21); central.le32(crc); central.le32(size); central.le32(size)
            central.le16(nameData.count); central.le16(0); central.le16(0); central.le16(0); central.le16(0)
            central.le32(0); central.le32(offset)
            central.append(nameData)
        }
        let cdOffset = UInt32(out.count)
        let cdSize = UInt32(central.count)
        out.append(central)
        out.le32(0x06054b50); out.le16(0); out.le16(0)
        out.le16(files.count); out.le16(files.count)
        out.le32(cdSize); out.le32(cdOffset); out.le16(0)
        return out
    }
}

private extension Data {
    mutating func le16(_ v: Int) {
        append(UInt8(v & 0xFF))
        append(UInt8((v >> 8) & 0xFF))
    }
    mutating func le32(_ v: UInt32) {
        append(UInt8(v & 0xFF))
        append(UInt8((v >> 8) & 0xFF))
        append(UInt8((v >> 16) & 0xFF))
        append(UInt8((v >> 24) & 0xFF))
    }
}
