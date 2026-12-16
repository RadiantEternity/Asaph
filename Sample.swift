// SPDX-License-Identifier: GPL-3.0-only
import AVFoundation
import Foundation
@main struct Loop {
    static func main()throws{
        let file=URL(fileURLWithPath:"Evening Tide.mp4")
        let writer=try AVAssetWriter(outputURL:file,fileType:.mp4)
        let w=1920,h=1080,n=360
        let input=AVAssetWriterInput(mediaType:.video,outputSettings:[AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:w,AVVideoHeightKey:h,AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:5000000]])
        let adaptor=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,kCVPixelBufferWidthKey as String:w,kCVPixelBufferHeightKey as String:h])
        writer.add(input);precondition(writer.startWriting());writer.startSession(atSourceTime:.zero)
        for frame in 0..<n{
            while !input.isReadyForMoreMediaData{Thread.sleep(forTimeInterval:0.01)}
            var buf:CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil,adaptor.pixelBufferPool!,&buf)
            CVPixelBufferLockBaseAddress(buf!,[])
            let ptr=CVPixelBufferGetBaseAddress(buf!)!.assumingMemoryBound(to:UInt8.self)
            let stride=CVPixelBufferGetBytesPerRow(buf!)
            let t=Double(frame)*2*Double.pi/Double(n)
            DispatchQueue.concurrentPerform(iterations:16){part in
                for col in part*120..<(part+1)*120{
                    let x=Double(col)/1920.0
                    let a=0.19+0.23*cos(x*4.1+t)+0.12*sin(7*x-t)
                    let b=0.89+0.16*sin(4*x-t)+0.065*cos(8*x+t)
                    let c=0.77+0.13*sin(5*x-t+1.7)
                    let strength=0.6+0.3*cos(x*6+t)
                    for row in 0..<1080{
                        let y=Double(row)/1080.0
                        let d=y-a,e=y-b,f=y-c
                        let blue=strength/(1+15*d*d)
                        let purple=1/(1+22*e*e)
                        let teal=1/(1+35*f*f)
                        let i=row*stride+4*col
                        ptr[i]=UInt8(47+81*blue+88*purple+37*teal)
                        ptr[i+1]=UInt8(18+96*blue+23*purple+74*teal)
                        ptr[i+2]=UInt8(12+10*blue+94*purple+6*teal)
                        ptr[i+3]=255
                    }
                }
            }
            CVPixelBufferUnlockBaseAddress(buf!,[])
            precondition(adaptor.append(buf!,withPresentationTime:CMTime(value:Int64(frame),timescale:30)))
        }
        input.markAsFinished()
        let done=DispatchSemaphore(value:0);writer.finishWriting{done.signal()};done.wait()
        precondition(writer.status == .completed)
    }
}
