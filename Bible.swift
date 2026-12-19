// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import SQLite3

struct PassageError:LocalizedError{
    let message:String
    init(_ message:String){self.message=message}
    var errorDescription:String?{message}
}
struct Verse:Identifiable{
    let book:Int,chapter:Int,number:Int
    let body:String
    var id:String{"\(Bible.names[book]) \(chapter):\(number)"}
    func pages(_ version:String)->[Slide]{
        var parts=[String]()
        var words=body.split(separator:" ")[...]
        while !words.isEmpty{
            let count=words.reduce(-1){$0+$1.count+1}
            if count<=170{parts.append(words.joined(separator:" "));break}
            let target=count/((count+159)/160)
            var length = -1, cost=Int.max, best=1
            for (index,word) in words.enumerated(){
                length+=word.count+1
                if length>165{break}
                let bonus=".;:?!,".contains(word.last!) ? 20 : 0
                let score=abs(length-target)-bonus
                if score<cost{best=index+1;cost=score}
            }
            parts.append(words.prefix(best).joined(separator:" "))
            words=words.dropFirst(best)
        }
        return parts.enumerated().map{i,text in
            let page=parts.count>1 ? "  •  \(i+1)/\(parts.count)" : ""
            return Slide(id+"  ·  "+version+page,text)
        }
    }
}
struct Reading{
    let verses:[Verse]
    var title:String{
        guard let first=verses.first,let last=verses.last else{return ""}
        if first.id==last.id{return first.id}
        return first.id+"–"+(first.chapter==last.chapter ? "" : "\(last.chapter):")+"\(last.number)"
    }
    func deck(_ version:String,_ theme:Int)->Deck{
        Deck(title:title+" · "+version,slides:verses.flatMap{$0.pages(version)},theme:theme,scripture:true)
    }
}
struct BibleResult{
    var reference:Bool
    var verses:[Verse]
    var notice:String=""
}
final class Bible{
    static let names="Genesis|Exodus|Leviticus|Numbers|Deuteronomy|Joshua|Judges|Ruth|1 Samuel|2 Samuel|1 Kings|2 Kings|1 Chronicles|2 Chronicles|Ezra|Nehemiah|Esther|Job|Psalm|Proverbs|Ecclesiastes|Song of Solomon|Isaiah|Jeremiah|Lamentations|Ezekiel|Daniel|Hosea|Joel|Amos|Obadiah|Jonah|Micah|Nahum|Habakkuk|Zephaniah|Haggai|Zechariah|Malachi|Matthew|Mark|Luke|John|Acts|Romans|1 Corinthians|2 Corinthians|Galatians|Ephesians|Philippians|Colossians|1 Thessalonians|2 Thessalonians|1 Timothy|2 Timothy|Titus|Philemon|Hebrews|James|1 Peter|2 Peter|1 John|2 John|3 John|Jude|Revelation".components(separatedBy:"|")
    static let aliases:[String:Int]={
        let groups="gen ge gn|exo ex exod|lev lv|num nu nm|deu deut dt|jos josh|jdg judg|rut ru|1sa 1sam|2sa 2sam|1ki 1kgs|2ki 2kgs|1ch 1chr|2ch 2chr|ezr|neh|est esth|job|ps psa psalms|pro prov pr|ecc eccl|sol song songs sos songofsongs|isa is|jer|lam|eze ezek|dan dn|hos|joe jl|amo am|oba ob|jon|mic|nah|hab|zep zeph|hag|zec zech|mal|mat matt mt|mar mk mrk|luk lk|joh jn jhn|act ac|rom ro|1co 1cor|2co 2cor|gal|eph|phi phil php|col|1th 1thess|2th 2thess|1ti 1tim|2ti 2tim|tit|phm philem|heb|jam jas|1pe 1pet|2pe 2pet|1jo 1jn 1jhn|2jo 2jn 2jhn|3jo 3jn 3jhn|jud|rev revelations re".components(separatedBy:"|")
        var result=[String:Int]()
        for (i,name) in names.enumerated(){
            result[name.lowercased().replacingOccurrences(of:" ",with:"")]=i
            for word in groups[i].split(separator:" "){result[String(word)]=i}
        }
        return result
    }()
    private var db:OpaquePointer?
    init(_ path:String)throws{
        guard sqlite3_open_v2(path,&db,SQLITE_OPEN_READONLY,nil)==SQLITE_OK else{
            sqlite3_close(db);db=nil;throw PassageError("Cannot open this translation. Check the installation.")
        }
    }
    deinit{sqlite3_close(db)}
    private func query(_ clause:String,_ values:[String])throws->[Verse]{
        var stmt:OpaquePointer?
        let sql="SELECT book,chapter,verse,body FROM verses WHERE version=? AND "+clause+" ORDER BY book,chapter,verse LIMIT 1201"
        guard sqlite3_prepare_v2(db,sql,-1,&stmt,nil)==SQLITE_OK else{throw PassageError("Scripture search is unavailable.")}
        defer{sqlite3_finalize(stmt)}
        for (i,s) in values.enumerated(){sqlite3_bind_text(stmt,Int32(i+1),s,-1,unsafeBitCast(-1,to:sqlite3_destructor_type.self))}
        var verses=[Verse]()
        while true{
            let status=sqlite3_step(stmt)
            if status==SQLITE_DONE{break}
            guard status==SQLITE_ROW else{throw PassageError("Please check your search terms.")}
            verses.append(Verse(book:Int(sqlite3_column_int(stmt,0)),chapter:Int(sqlite3_column_int(stmt,1)),number:Int(sqlite3_column_int(stmt,2)),body:String(cString:sqlite3_column_text(stmt,3))))
        }
        return verses
    }
    func search(_ raw:String,_ version:String)throws->BibleResult{
        let s=raw.clean.lowercased().replacingOccurrences(of:"–",with:"-").replacingOccurrences(of:"—",with:"-")
        guard !s.isEmpty,s.count<=150 else{throw PassageError("Enter a reference or a few keywords.")}
        let pattern = #"^([1-3]?\s*[a-z. ]+?)\s*(\d{1,3})(?:\s*:\s*(\d{1,3})(?:\s*-\s*(?:(\d{1,3})\s*:\s*)?(\d{1,3}))?)?$"#
        let re=try NSRegularExpression(pattern:pattern)
        if let m=re.firstMatch(in:s,range:NSRange(s.startIndex...,in:s)){
            func part(_ i:Int)->String{Range(m.range(at:i),in:s).map{String(s[$0])} ?? ""}
            let key=part(1).filter{$0.isLetter || $0.isNumber}
            guard let book=Self.aliases[key] else{throw PassageError("Book not recognized. Try John 3:16 or 1 Cor 13.")}
            guard var chapter=Int(part(2)),(3...5).allSatisfy({part($0).isEmpty || Int(part($0)) != nil}) else{throw PassageError("Use digits 0–9 in references.")}
            var v=Int(part(3))
            if [30,56,62,63,64].contains(book),v==nil,chapter>1{v=chapter;chapter=1}
            let lastChapter=Int(part(4)) ?? chapter,last=Int(part(5)) ?? v
            var condition="book=? AND chapter BETWEEN ? AND ?"
            var args=[version,String(book),String(chapter),String(lastChapter)]
            if let v,let last{
                condition+=" AND (chapter>? OR verse>=?) AND (chapter<? OR verse<=?)"
                args += [String(chapter),String(v),String(lastChapter),String(last)]
            }
            let rows=try query(condition,args)
            guard let a=rows.first,let z=rows.last,rows.count<=1200,a.chapter==chapter,z.chapter==lastChapter,v==nil || (v==a.number && last==z.number) else{
                throw PassageError("Check the chapter and verse range for "+version+".")
            }
            var blank=rows.filter{$0.body.isEmpty}.map(\.id)
            for (prev,next) in zip(rows,rows.dropFirst()) where prev.chapter==next.chapter && next.number>prev.number+1 {
                blank.append("\(Self.names[book]) \(prev.chapter):\(prev.number+1)–\(next.number-1)")
            }
            let warning=blank.isEmpty ? "" : "No text in "+version+" for "+blank.prefix(3).joined(separator:", ")+(blank.count>3 ? " and more." : ".")
            let available=rows.filter{!$0.body.isEmpty}
            guard !available.isEmpty else{throw PassageError(warning)}
            return BibleResult(reference:true,verses:available,notice:warning)
        }
        if s.contains(":") || s.contains(where:{$0.isNumber}){throw PassageError("Try Psalm 23, John 3:16–18 or John 3:36–4:2.")}
        let terms=s.split(whereSeparator:{!$0.isLetter && !$0.unicodeScalars.contains(where:{CharacterSet.nonBaseCharacters.contains($0)})}).map{String($0)}
        guard !terms.isEmpty else{throw PassageError("Enter words to search.")}
        let phrase=s.hasPrefix("\"") && s.hasSuffix("\"")
        let expr=phrase ? "\""+terms.joined(separator:" ")+"\"" : terms.map{"\""+$0+"\""}.joined(separator:" AND ")
        let rows=try query("rowid IN (SELECT rowid FROM words WHERE words MATCH ?)",[version,expr])
        guard !rows.isEmpty else{throw PassageError("No verses found. Try fewer words or another translation.")}
        return BibleResult(reference:false,verses:Array(rows.prefix(150)),notice:rows.count>150 ? "First 150 matches. Add words to narrow the search." : "")
    }
}

extension Reading {
    // Align by reference, never by row position. Missing text must not shift later verses.
    func parallel(_ version: String, _ second: String, _ translation: Bible, _ theme: Int) throws -> Deck {
        var slides = [Slide]()
        for verse in verses {
            guard let other = try? translation.search(verse.id, second).verses.first, other.id == verse.id else {
                throw PassageError("No matching text for \(verse.id) in \(second). Choose another translation or turn off comparison.")
            }
            let left = verse.pages(version), right = other.pages(second)
            let total = max(left.count, right.count)
            for i in 0..<total {
                let suffix = total > 1 ? "  •  \(i+1)/\(total)" : ""
                var slide = Slide(verse.id+"  ·  "+version+" / "+second+suffix, left[min(i,left.count-1)].text)
                slide.parallelText = right[min(i,right.count-1)].text
                slides.append(slide)
            }
        }
        return Deck(title:title+" · "+version+" / "+second,slides:slides,theme:theme,scripture:true)
    }
}
