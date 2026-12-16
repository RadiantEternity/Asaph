// SPDX-License-Identifier: GPL-3.0-only
import AppKit
func field(_ n:Int,_ d:Data)->Data{
    func varint(_ n:Int)->[UInt8]{n<128 ? [UInt8(n)] : [UInt8(n%128+128)]+varint(n/128)}
    return Data(varint(8*n+2)+varint(d.count))+d
}
func s(_ str:String)->Data{Data(str.utf8)}
func cue(_ id:String)->Data{
    let rtf=s("{\\rtf1\\ansi Test \(id)}")
    let nested=[10,23,2,1,1,1,13,5].reversed().reduce(rtf){field($1,$0)}
    return field(13,field(1,field(1,s(id)))+nested)
}
func group(_ id:String)->Data{
    let uid=field(1,s(id))
    return field(12,field(1,field(1,uid)+field(2,s("Verse \(id)")))+field(2,uid))
}
@main struct Test{
    static func main()throws{
        let local=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data("abc".utf8).write(to:local,options:.withoutOverwriting)
        defer{try? FileManager.default.removeItem(at:local)}
        let contents=try importBytes(local,limit:3)
        precondition(contents.count==3 && (try? importBytes(local,limit:2))==nil)
        precondition((try? importBytes(local.deletingLastPathComponent(),limit:3))==nil)
        print("Bounded file reads and regular-file validation passed")
        let sel=field(1,s("arr"))
        let order=["2","1","2"].map{field(3,field(1,s($0)))}.reduce(Data(),+)
        let data=field(3,s("Fixture"))+field(10,sel)+field(11,field(1,sel)+order)+group("1")+group("2")+cue("1")+cue("2")
        let d=try readPro(data,"filename")
        precondition(d.title=="Fixture" && d.slides.map(\.text)==["Test 2","Test 1","Test 2"] && d.slides[0].label=="Verse 2")
        let t=try readText("Sunday\r\n\r\nVerse 1\r\nFirst\r\nSecond\r\n\r\nChorus\r\nRefrain here\r\nCCLI Song # 123","file")
        precondition(t.title=="Sunday" && t.slides.count==3 && t.slides[1].label=="Chorus")
        precondition((try? readPro(Data([0xff,0x80]),"bad"))==nil)
        let many=Array(repeating:field(3,field(1,s("1"))),count:10001).reduce(into:Data()){$0.append($1)}
        let longOrder=field(10,sel)+field(11,field(1,sel)+many)+group("1")+cue("1")
        precondition((try? readPro(longOrder,"long"))==nil)
        let json=try JSONEncoder().encode(d)
        let decoded=try JSONDecoder().decode(Deck.self,from:json)
        precondition(decoded==d)
        print("Passed import, arrangement, credits, invalid input and persistence checks")
    }
}
