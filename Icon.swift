// SPDX-License-Identifier: GPL-3.0-only
import AppKit
let page=CGPDFDocument(URL(fileURLWithPath:".build/mark.pdf") as CFURL)!.page(at:1)!
for s in [16,32,128,256,512]{
    for scale in 1...2{
        let n=s*scale
        let ctx=CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
        ctx.drawPDFPage(page)
        let bitmap=NSBitmapImageRep(cgImage:ctx.makeImage()!)
        let file=".build/Asaph.iconset/icon_\(s)x\(s)"+(scale==1 ? "" : "@2x")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
    }
}
