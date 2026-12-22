// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
@main struct BibleReview{
    @MainActor static func main()throws{
        _=NSApplication.shared
        let b=Booth()
        precondition(Booth.file.path.contains("AsaphTests"))
        b.bible=try Bible("Release-1.1.3/Asaph.app/Contents/Resources/Bible.sqlite")
        b.selected=samples[1].id;b.take(0)
        let verses=try b.bible!.search("John 3:16-18","WEB").verses
        let d=Reading(verses:verses).deck("WEB",1)
        b.insertReading(d,show:false)
        precondition(b.program?.deck.id==samples[1].id && b.library.order.last==d.id)
        let size=b.library.order.count
        b.insertReading(d,show:true)
        precondition(b.program?.deck.id==d.id && b.program?.index==0 && b.library.order.count==size)
        b.advance(1);precondition(b.program?.index==1)
        for feed in Feed.allCases{
            let frame=Frame(cue:Cue(deck:d,index:0),feed:feed).frame(width:1920,height:1080)
            let image=ImageRenderer(content:frame).cgImage!
            try NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/Bible-\(feed.id).png"))
        }
        let root=ScripturePanel(b:b).environment(\.colorScheme,.dark).frame(width:900,height:610).background(surface)
        let v=NSHostingView(rootView:root)
        let w=NSWindow(contentRect:NSRect(x:0,y:0,width:900,height:610),styleMask:[.borderless],backing:.buffered,defer:false)
        w.appearance=NSAppearance(named:.darkAqua);w.contentView=v
        w.alphaValue=0;w.orderFront(nil)
        RunLoop.main.run(until:Date().addingTimeInterval(0.4))
        v.layoutSubtreeIfNeeded()
        let rep=v.bitmapImageRepForCachingDisplay(in:v.bounds)!
        v.cacheDisplay(in:v.bounds,to:rep)
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/Scripture.png"))
        w.orderOut(nil)
        print("Verified live isolation, add and show, navigation and three rendered feeds")
    }
}
