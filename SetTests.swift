// SPDX-License-Identifier: GPL-3.0-only
import Foundation
@main struct SetTests {
    static func main()throws{
        let hymn=Deck(title:"Song One",slides:[Slide("Test","Library lyrics")])
        let second=Deck(title:"Second",slides:[Slide("Test","Other lyrics")])
        var l=Library([hymn,second])
        let old=l.current
        l.create("Week two",l.order)
        l.order.swapAt(0,1);l.order.append(second.id)
        let data=try JSONEncoder().encode(l)
        var restored=try JSONDecoder().decode(Library.self,from:data)
        precondition(restored.service.map(\.id)==[second.id,hymn.id,second.id])
        restored.order.remove(at:2);restored.current=old
        precondition(restored.order==[hymn.id,second.id])
        let url=URL(fileURLWithPath:".build/set.zip")
        precondition((try? OnSong.files(Array(repeating:url,count:101),l.decks)) == nil)
        let rows=try OnSong.files([url],l.decks)
        precondition(rows.count==3 && rows[0].selected==hymn.id)
        precondition(rows[1].imported?.slides.first?.text=="Let us sing\nTogether")
        precondition(rows[2].title=="Song One" && rows[2].selected==hymn.id)
        precondition(SetEntry("unknown",nil,l.decks).selected==nil)
        precondition(SetEntry("Song One",nil,[hymn,hymn]).selected==nil)
        precondition("01 - Song One".unnumbered=="Song One")
        if CommandLine.arguments.count==2{
            let original=try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
            let migrated=try JSONDecoder().decode(Library.self,from:original)
            let roundtrip=try JSONDecoder().decode(Library.self,from:JSONEncoder().encode(migrated))
            precondition(roundtrip.decks==migrated.decks && roundtrip.order==migrated.order)
            print("Read-only migration:",migrated.decks.count,"presentations,",roundtrip.order.count,"items")
        }
        print("Weekly duplication, ordering, repeated titles, ZIP chart import and title matching passed")
    }
}
