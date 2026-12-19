// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import SQLite3
import CryptoKit
import NaturalLanguage

struct LocalEdition: Codable, Identifiable, Sendable {
    let id: UUID
    let title, code, digest, language: String
    let normalized, verses, duplicates, conflicts, skipped, blanks: Int

    func folder(_ root: URL) -> URL { root.appendingPathComponent(id.uuidString) }
    func open(_ root: URL) throws -> Bible {
        try Bible(folder(root).appendingPathComponent("index.sqlite").path)
    }
    var summary: String {
        var items = ["\(verses) readable verses"]
        if normalized > 0 { items.append("\(normalized) chapter labels corrected in single-chapter books") }
        if duplicates > 0 { items.append("\(duplicates) repeated entries") }
        if conflicts > 0 { items.append("\(conflicts) conflicting references withheld") }
        if skipped > 0 { items.append("\(skipped) out of range") }
        if blanks > 0 { items.append("\(blanks) blank") }
        return items.joined(separator: " · ")
    }
    static func list(_ root: URL) throws -> [Self] {
        guard FileManager.default.fileExists(atPath: root.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .compactMap { url -> Self? in
                guard UUID(uuidString: url.lastPathComponent) != nil,
                      let data = try? importBytes(url.appendingPathComponent("edition.json"), limit: 16384),
                      let edition = try? JSONDecoder().decode(Self.self, from: data),
                      edition.id.uuidString == url.lastPathComponent else { return nil }
                return edition
            }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }
}

private struct Address: Hashable {
    let book, chapter, number: Int
}

// Accept the plain-text XMLBIBLE subset only. Never load a DTD, remote resource or script.
private final class VerseParser: NSObject, XMLParserDelegate {
    static let chapters = [50,40,27,36,34,24,21,4,31,24,22,25,29,36,10,13,10,42,150,31,12,8,66,52,5,48,12,14,3,9,1,4,7,3,3,3,2,14,4,28,16,24,21,28,16,16,13,6,6,4,4,5,3,6,4,3,1,13,5,5,3,5,1,1,1,22]
    var rows = [Address:String]()
    var conflicts = Set<Address>()
    var code = "", sample = "", buffer = "", error = ""
    var normalized = 0, depth = 0, book = 0, chapter = 0, number = 0, duplicates = 0, skipped = 0, entries = 0
    func parse(_ data: Data) throws {
        guard !data.contains(0), String(data:data, encoding:.utf8) != nil,
              data.range(of:Data("<!".utf8)) == nil else {
            throw PassageError("Use plain UTF-8 XMLBIBLE without DTDs, comments or CDATA.")
        }
        let parser = XMLParser(data:data)
        parser.delegate = self
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        guard parser.parse(), error.isEmpty, depth == 0, !rows.isEmpty else {
            throw PassageError(error.isEmpty ? "Invalid or empty XMLBIBLE near line \(parser.lineNumber)." : error)
        }
    }
    func fail(_ parser: XMLParser, _ reason: String) {
        if error.isEmpty { error = reason + " (line \(parser.lineNumber))" }
        parser.abortParsing()
    }
    func parser(_ parser:XMLParser, didStartElement name:String, namespaceURI:String?,
                qualifiedName:String?, attributes a:[String:String]) {
        guard depth < 4, ["XMLBIBLE","BIBLEBOOK","CHAPTER","VERS"][depth] == name else {
            return fail(parser,"Expected XMLBIBLE with numbered books, chapters and plain text verses.")
        }
        switch depth {
        case 0: code = (a["biblename"] ?? "").clean
        case 1:
            guard let n = Int(a["bnumber"] ?? ""), (1...66).contains(n) else { return fail(parser,"Expected book 1–66.") }
            book = n-1
            if let label = a["bname"], let known = Bible.aliases[label.lowercased().filter({$0.isLetter || $0.isNumber})], known != book {
                return fail(parser,"Book name and number disagree.")
            }
        case 2:
            guard let n = Int(a["cnumber"] ?? ""), (0...999).contains(n) else { return fail(parser,"Invalid chapter.") }
            chapter = n
            if Self.chapters[book] == 1 && n > 1 { chapter = 1; normalized += 1 }
        default:
            entries += 1
            guard entries <= 60000, let n = Int(a["vnumber"] ?? ""), (0...999).contains(n) else { return fail(parser,"Invalid verse or too many entries.") }
            number = n
            buffer = ""
        }
        depth += 1
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if depth == 4 {
            guard buffer.utf8.count + string.utf8.count <= 16384 else { return fail(parser,"Verse too long.") }
            buffer += string
        } else if !string.clean.isEmpty { fail(parser,"Unexpected text outside a verse.") }
    }
    func parser(_ parser:XMLParser, didEndElement name:String, namespaceURI:String?, qualifiedName:String?) {
        depth -= 1
        guard name == "VERS" else { return }
        guard chapter > 0, chapter <= Self.chapters[book], number > 0 else { skipped += 1; return }
        let key = Address(book:book,chapter:chapter,number:number)
        let text = buffer.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ")
        if sample.utf8.count < 4096 { sample += " " + text }
        if let prior = rows[key] {
            duplicates += 1
            if !prior.isEmpty && !text.isEmpty && text != prior { conflicts.insert(key) }
            if conflicts.contains(key) || !prior.isEmpty { return }
        }
        rows[key] = text
    }
}

enum BibleXML {
    static func install(_ url: URL, in root: URL) throws -> LocalEdition {
        guard url.pathExtension.lowercased() == "xml",
              let data = try? importBytes(url,limit:32*1024*1024) else { throw PassageError("Choose a readable XML file up to 32 MB.") }
        let existing = try LocalEdition.list(root)
        let digest = Data(SHA256.hash(data:data)).base64EncodedString()
        if let old = existing.first(where:{$0.digest == digest}) { throw PassageError("Already installed as \(old.code).") }
        let parser = VerseParser()
        try parser.parse(data)
        let title = String(url.deletingPathExtension().lastPathComponent.prefix(96))
        let name = parser.code.isEmpty ? title : parser.code
        let base = title.lowercased() == "revised tagalog popular version" ? "RTPV" : title.lowercased() == "american standard version" ? "ASV" : String(name.uppercased().filter{$0.isLetter || $0.isNumber}.prefix(16))
        guard !base.isEmpty else { throw PassageError("Translation needs a readable name.") }
        var code = base, suffix = 2
        while code == "WEB" || existing.contains(where:{$0.code == code}) {
            code = "\(base)-\(suffix)"; suffix += 1
        }
        let blanks = parser.rows.values.filter(\.isEmpty).count
        let count = parser.rows.count - blanks - parser.conflicts.count
        guard count > 0 else { throw PassageError("No unambiguous verses found.") }
        let lang = title.lowercased().contains("tagalog") ? "tl" : NLLanguageRecognizer.dominantLanguage(for:parser.sample)?.rawValue ?? ""
        let edition = LocalEdition(id:UUID(),title:title,code:code,digest:digest,
            language:Locale.current.localizedString(forLanguageCode:lang) ?? lang,
            normalized:parser.normalized,verses:count,duplicates:parser.duplicates,conflicts:parser.conflicts.count,skipped:parser.skipped,blanks:blanks)
        let fm = FileManager.default
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        let stage = root.appendingPathComponent(".import-"+edition.id.uuidString)
        try fm.createDirectory(at:stage,withIntermediateDirectories:false)
        defer { try? fm.removeItem(at:stage) }
        try write(parser,code,stage.appendingPathComponent("index.sqlite"))
        try JSONEncoder().encode(edition).write(to:stage.appendingPathComponent("edition.json"))
        try fm.moveItem(at:stage,to:edition.folder(root))
        return edition
    }
    private static func write(_ parsed:VerseParser,_ code:String,_ target:URL) throws {
        var db:OpaquePointer?, stmt:OpaquePointer?
        defer { sqlite3_finalize(stmt); sqlite3_close(db) }
        let failure = PassageError("Could not save the Bible index. Check free disk space.")
        guard sqlite3_open(target.path,&db) == SQLITE_OK,
              sqlite3_exec(db,"BEGIN; CREATE TABLE verses(version TEXT,book INTEGER,chapter INTEGER,verse INTEGER,body TEXT);",nil,nil,nil) == SQLITE_OK,
              sqlite3_prepare_v2(db,"INSERT INTO verses VALUES(?,?,?,?,?)",-1,&stmt,nil) == SQLITE_OK else { throw failure }
        let transient = unsafeBitCast(-1,to:sqlite3_destructor_type.self)
        guard sqlite3_bind_text(stmt,1,code,-1,transient) == SQLITE_OK else { throw failure }
        for (k,body) in parsed.rows {
            guard sqlite3_bind_int(stmt,2,Int32(k.book)) == SQLITE_OK,
                  sqlite3_bind_int(stmt,3,Int32(k.chapter)) == SQLITE_OK,
                  sqlite3_bind_int(stmt,4,Int32(k.number)) == SQLITE_OK,
                  sqlite3_bind_text(stmt,5,parsed.conflicts.contains(k) ? "" : body,-1,transient) == SQLITE_OK,
                  sqlite3_step(stmt) == SQLITE_DONE, sqlite3_reset(stmt) == SQLITE_OK else { throw failure }
        }
        let sql = """
        CREATE UNIQUE INDEX refs ON verses(version,book,chapter,verse);
        CREATE VIRTUAL TABLE words USING fts5(body,content='verses',content_rowid='rowid');
        INSERT INTO words(words) VALUES('rebuild');
        COMMIT;
        """
        guard sqlite3_exec(db,sql,nil,nil,nil) == SQLITE_OK else { throw failure }
    }
}
