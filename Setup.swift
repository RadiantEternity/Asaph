// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import Darwin

enum BoothLayout:String,CaseIterable,Identifiable {
    case three="Three screens", four="Four screens", pair="Two screens", custom="Custom"
    var id:Self {self}
    var required:[Feed] {
        switch self {
        case .three: [.audience,.stream]
        case .four: [.audience,.stream,.stage]
        case .pair: [.audience]
        case .custom: []
        }
    }
    var subtitle:String {
        switch self {
        case .three:"Console, Audience and Stream"
        case .four:"Add Stage for the worship team"
        case .pair:"Console and Audience"
        case .custom:"Any combination of feeds"
        }
    }
    func remaining(_ feeds:[Feed])->String? {
        if self == .custom {return feeds.isEmpty ? "Assign at least one output." : nil}
        let missing=required.filter{!feeds.contains($0)}
        if !missing.isEmpty{return "Assign "+missing.map{$0.displayName}.joined(separator:" and ")}
        if feeds.count != required.count{return "Switch extra routes off or choose Custom."}
        return nil
    }
    static func suggested(_ capacity:Int)->Self {
        capacity>=3 ? .four : capacity==1 ? .pair : .three
    }
}

enum SetupFiles:String,CaseIterable,Identifiable {
    case intro="00-first-launch.mp4",mini="01-m1-mini.mp4",native="02-native-displays.mp4",check="03-rehearsal.mp4",guide="Asaph-Three-Screen-Setup.pdf"
    var id:Self {self}
    var title:String {
        switch self {
        case .intro:"First-launch setup"
        case .mini:"M1 mini + Monitor 3G"
        case .native:"Mac mini or MacBook Pro"
        case .check:"Before the service"
        case .guide:"Printable booth guide"
        }
    }
    @MainActor func open(){
        if let url=Bundle.main.url(forResource:rawValue,withExtension:nil),NSWorkspace.shared.open(url){return}
        NSWorkspace.shared.open(URL(string:"https://github.com/RadiantEternity/Asaph/tree/main/docs/setup")!)
    }
}

extension Booth {
    static let setupKey="completedOutputSetup.v1"
    static let chipName:String = {
        var size=0
        guard sysctlbyname("machdep.cpu.brand_string",nil,&size,nil,0)==0,size>0,size<512 else{return "Mac"}
        var bytes=[UInt8](repeating:0,count:size)
        guard sysctlbyname("machdep.cpu.brand_string",&bytes,&size,nil,0)==0 else{return "Mac"}
        return String(decoding:bytes.prefix(while:{$0 != 0}),as:UTF8.self)
    }()
    var setupFeeds:[Feed] {windows.values.map(\.feed)+(tvOn ? [tvFeed] : [])}
    var setupCapacity:Int {
        NSScreen.screens.filter{canRoute($0)}.count + ((tvOn || devices.contains{!$0.busy && !$0.rates.isEmpty}) ? 1:0)
    }
    var setupReady:Bool {program==nil && mode==nil && !tvBusy && !locked && !volunteer && outputTest==nil}
    func offerSetup(_ defaults:UserDefaults = .standard)->Bool {
        guard !defaults.bool(forKey:Self.setupKey),setupReady,launchProfile==nil,
              defaults.object(forKey:LaunchOutputs.key)==nil,feeds.isEmpty,error.isEmpty,!saveFailed else{return false}
        openSetup()
        return true
    }
    func openSetup(){
        guard setupReady else{return}
        cancelLaunch()
        launchStatus=""
        guidedSetup=true
        outputs=true
    }
    func dismissSetup(_ defaults:UserDefaults = .standard){
        endOutputTest()
        defaults.set(true,forKey:Self.setupKey)
        outputs=false
    }
    static func labeledBars(_ bars:CGImage,_ name:String,_ feed:Feed)->CGImage? {
        let card=ZStack {
            Image(decorative:bars,scale:1)
            VStack(spacing:18){
                Text(name).font(.system(size:53,weight:.medium)).foregroundStyle(.white)
                Text(feed.displayName).font(.system(size:95,weight:.bold)).foregroundStyle(screenMint)
            }.padding(55).background(.black,in:RoundedRectangle(cornerRadius:28))
        }.frame(width:1920,height:1080)
        return ImageRenderer(content:card).cgImage
    }
}

struct SetupAssistant:View {
    @ObservedObject var b:Booth
    @State var step=0
    @State var layout:BoothLayout?
    @State private var tested=false
    @State private var testedRoutes:LaunchOutputs?
    @State private var confirmed=false
    private var plan:BoothLayout {layout ?? .suggested(b.setupCapacity)}
    private var missing:String? {plan.remaining(b.setupFeeds)}
    var body:some View {
        VStack(alignment:.leading,spacing:16){
            HStack{
                Image(systemName:"display.2").font(.title2).foregroundStyle(mint)
                Text("Output setup").font(.headline)
                Spacer()
                Menu("Setup videos & guide"){
                    ForEach(SetupFiles.allCases){file in Button(file.title){file.open()}}
                }.fixedSize()
            }
            HStack(spacing:6){
                ForEach(0..<3){i in
                    VStack(alignment:.leading,spacing:6){
                        Capsule().fill(i<=step ? mint:edge).frame(height:4)
                        Text(["1   Layout","2   Assign","3   Test & save"][i]).font(.caption.bold()).foregroundStyle(i==step ? Color.primary:muted)
                    }
                }
            }
            if step==0 {welcome}
            else if step==1 {assignment}
            else {review}
            Divider()
            HStack{
                Button(step==0 && b.feeds.isEmpty ? "Set up later" : "Exit setup"){b.dismissSetup()}
                    .keyboardShortcut(.cancelAction).disabled(b.tvBusy)
                Spacer()
                if step>0 {
                    Button("Back"){b.endOutputTest();tested=false;confirmed=false;step-=1}
                        .disabled(b.tvBusy)
                }
                if step<2 {
                    Button(step==0 ? "Assign outputs" : "Review outputs"){
                        layout=plan;step+=1
                    }.buttonStyle(.borderedProminent).disabled(!b.setupReady || (step==1 && missing != nil))
                }else{
                    Button("Save for launch & finish"){
                        guard readyToSave,b.saveReviewed(testedRoutes) else{return}
                        b.dismissSetup()
                    }.buttonStyle(.borderedProminent).disabled(!readyToSave)
                }
            }
        }
        .padding(24).frame(width:650).background(surface)
        .interactiveDismissDisabled()
        .onAppear{b.scanDisplays();b.scanPorts()}
        .onDisappear{b.endOutputTest();b.releaseScan()}
        .onChange(of:b.currentOutputs){_,_ in tested=false;confirmed=false}
    }
    private var readyToSave:Bool {tested && confirmed && testedRoutes != nil && testedRoutes==b.currentOutputs && missing==nil && b.setupReady}
    private var welcome:some View {
        VStack(alignment:.leading,spacing:13){
            Text("How many screens will you use?").font(.title.bold())
            Text("Count this console once. Count TVs sharing one picture as one destination.").foregroundStyle(muted)
            HStack{
                Label(Booth.chipName,systemImage:"desktopcomputer").lineLimit(1)
                Spacer()
                if b.scanning {ProgressView().controlSize(.small)}
                Text("\(b.setupCapacity) available outputs").fontWeight(.medium)
                Button("Refresh"){b.scanDisplays();b.scanPorts()}.disabled(b.scanning)
            }.padding(12).background(tile,in:RoundedRectangle(cornerRadius:10))
            ForEach(BoothLayout.allCases){option in
                Button{layout=option}label:{
                    HStack(spacing:14){
                        Image(systemName:plan==option ? "checkmark.circle.fill":"circle").foregroundStyle(plan==option ? mint:muted).font(.title3)
                        Text(option.rawValue).fontWeight(.semibold).frame(width:125,alignment:.leading)
                        Text(option.subtitle).foregroundStyle(muted)
                        Spacer()
                    }.padding(12).background(plan==option ? mint.opacity(0.09):tile,in:RoundedRectangle(cornerRadius:10))
                }.buttonStyle(.plain).accessibilityValue(plan==option ? "Selected":"")
            }
            Text(b.setupCapacity<plan.required.count ? "Connect more extended displays or one compatible Blackmagic playback device. You can also rehearse on this Mac with Set up later." : "Keep Asaph on your main display. Use extended displays with mirroring off. The console stays private.")
                .foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
        }
    }
    private var assignment:some View {
        VStack(alignment:.leading,spacing:10){
            Text("Stay off air. Assignments take effect immediately and stay active if you exit.").foregroundStyle(amber).fontWeight(.medium)
            Text("Audience → room TVs     •     Stream → switcher     •     Stage → stage monitor").foregroundStyle(muted)
            RoutePicker(b:b,guided:true)
            Text(missing ?? "Ready to check the screens.").fontWeight(.medium).foregroundStyle(missing==nil ? mint:amber)
        }
    }
    private var review:some View {
        VStack(alignment:.leading,spacing:14){
            Text("Check each destination").font(.title.bold())
            Text("Stay off air. Check the feed name and color bars on each physical display and the switcher input. The test stops after 10 seconds.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            ScrollView {
                VStack(spacing:8){
                    ForEach(NSScreen.screens,id:\.outputID){screen in
                        if let item=b.windows[screen.outputID] {
                            summary(screen.setupName+" · "+screen.localizedName,item.feed)
                        }
                    }
                    if b.tvOn {summary(b.tvDestination,b.tvFeed)}
                    if b.launchProfile != nil {Text(b.outputChange).font(.caption).foregroundStyle(amber).fixedSize(horizontal:false,vertical:true)}
                }
            }.frame(height:156)
            if let missing {Text(missing).foregroundStyle(amber)}
            if !b.launchStatus.isEmpty {Text(b.launchStatus).foregroundStyle(amber)}
            if !b.tvOn && b.tvMessage != "Off" {Text(b.tvMessage).foregroundStyle(amber)}
            Button(b.outputTest==nil ? "Identify & test all outputs · 10s":"Stop test"){
                if b.outputTest != nil {b.endOutputTest()}
                else {b.beginOutputTest(identify:true);tested=b.outputTest != nil;testedRoutes=b.currentOutputs;confirmed=false}
            }.disabled(b.outputTest==nil && (!b.canTestOutputs || missing != nil))
            Toggle("I saw the correct label on each screen.",isOn:$confirmed).disabled(!tested)
            Text("Saving replaces the previous startup routes. Program starts clear.").foregroundStyle(muted)
        }
    }
    private func summary(_ name:String,_ feed:Feed)->some View{
        HStack{Text(name).lineLimit(1);Spacer();Text(feed.displayName).fontWeight(.semibold).foregroundStyle(mint)}
            .padding(11).background(tile,in:RoundedRectangle(cornerRadius:9))
    }
}
extension NSScreen {
    var setupName:String {"Display "+String((NSScreen.screens.firstIndex(of:self) ?? 0)+1)}
}
