// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

extension Booth {
    var feeds:[String]{windows.keys.map(\.rawValue).sorted() + (tvOn ? ["Main TVs"] : [])}
    func stopTV(){
        tvGeneration+=1
        tvOn=false;tvBusy=false;tvMessage="Off"
        mixer.invalidate();tvQueue.async{self.mixer.reset();tvStop()}
    }
    func startTV(_ rate:Int32){
        guard !tvOn && !tvBusy else{return}
        tvGeneration+=1
        let token=tvGeneration
        tvBusy=true;tvMessage="Opening Monitor 3G…"
        tvQueue.async{
            let code=tvStart(rate)
            DispatchQueue.main.async{
                guard token==self.tvGeneration else{return}
                self.tvBusy=false
                if code != 0{self.tvFailure(code);return}
                self.tvOn=true
                self.tvMessage="Sending audience slides to Monitor 3G"
                self.sendTV()
            }
        }
    }
    func tvFailure(_ code:Int32){
        stopTV()
        switch code{
        case 1:tvMessage="Desktop Video unavailable. Check the Blackmagic driver on the booth Mac."
        case 2:tvMessage="Monitor 3G not found. Check Thunderbolt and Desktop Video Setup."
        case 3:tvMessage="Cannot open video mode. Release the device in other apps and check the rate."
        case 6:tvMessage="Multiple Monitor 3G devices found. Connect only the main TV unit."
        default:tvMessage="TV frame failed. Check the device and reopen output."
        }
        if !outputs{error=tvMessage}
    }
    @MainActor static func tvImage(_ cue:Cue)->CGImage?{
        let renderer=ImageRenderer(content:Frame(cue:cue).frame(width:1920,height:1080))
        renderer.scale=1
        renderer.isOpaque=true
        return renderer.cgImage
    }
    func sendTV(){
        guard tvOn else{return}
        if layers.background,program?.deck.videoFile != nil,let image=movies.image{sendMovie(image);return}
        let token=tvGeneration, item=routed(.audience),revision=mixer.invalidate()
        let fade=item?.deck.videoFile==nil && mode != .countdown ? layers.fade : 0
        DispatchQueue.main.async{
            guard self.tvOn,token==self.tvGeneration,self.mixer.current(revision) else{return}
            let image=item.flatMap{Self.tvImage($0)}
            if item != nil && image == nil{self.tvFailure(5);return}
            self.tvQueue.async{
                let code=self.mixer.draw(image,fade,revision,send:tvSend)
                if code != 0{DispatchQueue.main.async{if token==self.tvGeneration{self.tvFailure(5)}}}
            }
        }
    }
}
struct TVSettings:View{
    @ObservedObject var b:Booth
    @AppStorage("tvRate") var rate=5994
    var body:some View{
        VStack(alignment:.leading,spacing:9){
            Text("Main TVs · UltraStudio Monitor 3G").font(.title3.bold())
            Text("Thunderbolt • Full audience slides • Match the frame rate of your TV system.").font(.callout).foregroundStyle(muted)
            HStack{
                Picker("1080p",selection:$rate){
                    Text("59.94 Hz").tag(5994)
                    Text("60 Hz").tag(6000)
                    Text("50 Hz").tag(5000)
                    Text("29.97 Hz").tag(2997)
                    Text("30 Hz").tag(3000)
                }.disabled(b.tvOn || b.tvBusy).fixedSize()
                Spacer()
                if b.tvOn || b.tvBusy{Button("Stop TV output"){b.stopTV()}}
                else{Tool("Start TV output","tv"){b.startTV(Int32(rate))}}
            }
            Text(b.tvMessage).foregroundStyle(b.tvOn ? mint : muted).fixedSize(horizontal:false,vertical:true)
        }
    }
}
