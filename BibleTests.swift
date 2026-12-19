// SPDX-License-Identifier: GPL-3.0-only
import Foundation
@main struct BibleTests{
    static func main()throws{
        let bible=try Bible(CommandLine.arguments[1])
        func check(_ q:String,_ n:Int,_ version:String="WEB")throws{
            let result=try bible.search(q,version)
            precondition(result.verses.count==n,q)
        }
        precondition((try? bible.search("John ٣:16","WEB")) == nil)
        try check("John 3:16–18",3)
        try check("1 Cor. 13:4-7",4)
        try check("1 John 3:16",1)
        try check("PSALMS 119",176)
        try check("Jn3:36-4:2",3,"WEB")
        try check("Jude 24",1)
        try check("Song of Solomon 2:1",1)
        for i in Bible.names.indices{
            let r=try bible.search(Bible.names[i]+" 1:1","WEB")
            precondition(r.verses[0].book==i)
        }
        let hit=try bible.search("faith hope love","WEB")
        precondition(!hit.reference && hit.verses.contains{$0.id=="1 Corinthians 13:13"})
        let phrase=try bible.search("\"good shepherd\"","WEB")
        precondition(phrase.verses.contains{$0.id=="John 10:11"})
        let v=try bible.search("Esther 8:9","WEB").verses[0]
        let pages=v.pages("WEB")
        precondition(pages.count>1 && pages.map(\.text).joined(separator:" ")==v.body)
        let absent=try bible.search("Acts 8:36-38","WEB")
        precondition(absent.verses.count==2 && absent.notice.contains("8:37"))
        for bad in ["Acts 8:37","John 3:99","John 1:2-1","John 0","John 3:1-","Fake 2:1","99:00"]{
            precondition((try? bible.search(bad,"WEB"))==nil,bad)
        }
        let deck=Reading(verses:try bible.search("John 3:16","WEB").verses).deck("WEB",3)
        let saved=try JSONDecoder().decode(Deck.self,from:JSONEncoder().encode(deck))
        precondition(saved.scripture==true && saved.slides[0].label.contains("John 3:16") && saved==deck)
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer{try? FileManager.default.removeItem(at:root)}
        let file=root.appendingPathComponent("Sample.xml")
        let xml="""
        <XMLBIBLE biblename="TEST"><BIBLEBOOK bnumber="43" bname="John"><CHAPTER cnumber="3">
        <VERS vnumber="16">Peace &amp; joy</VERS>
        <VERS vnumber="16">Peace &amp; joy</VERS>
        <VERS vnumber="17">Hello</VERS><VERS vnumber="17">Other</VERS>
        <VERS vnumber="18">വചനം</VERS></CHAPTER></BIBLEBOOK></XMLBIBLE>
        """
        try Data(xml.utf8).write(to:file)
        let installed=try BibleXML.install(file,in:root)
        precondition(installed.verses==2 && installed.duplicates==2 && installed.conflicts==1)
        precondition((try? BibleXML.install(file,in:root)) == nil)
        let local=try installed.open(root)
        let text=try local.search("John 3:16-18","TEST")
        precondition(text.verses.count==2 && text.notice.contains("3:17") && text.verses[0].body=="Peace & joy")
        let unicode=try local.search("വചനം","TEST")
        precondition(unicode.verses.first?.number==18)
        let pair=try Reading(verses:text.verses).parallel("TEST","WEB",bible,0)
        let restored=try JSONDecoder().decode(Deck.self,from:JSONEncoder().encode(pair))
        precondition(restored==pair && pair.slides[0].parallelText==deck.slides[0].text)
        let full=Reading(verses:try bible.search("John 3:16-18","WEB").verses)
        precondition((try? full.parallel("WEB","TEST",local,0)) == nil)
        try Data((xml+" ").utf8).write(to:file)
        let other=try BibleXML.install(file,in:root)
        precondition(other.code=="TEST-2")
        for invalid in ["<!DOCTYPE XMLBIBLE>"+xml, String(xml.dropLast()),"<html/>",xml.replacingOccurrences(of:"43",with:"67")] {
            try Data(invalid.utf8).write(to:file)
            precondition((try? BibleXML.install(file,in:root))==nil)
        }
        let editions=try LocalEdition.list(root)
        precondition(editions.count==2)
        print("XML validation, duplicate handling, Unicode, persistence and parallel references passed")
        print("Bible checks passed for 66 books, WEB, phrases, keywords, ranges, long verses, missing references and saved slides")
    }
}
