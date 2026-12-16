// SPDX-License-Identifier: GPL-3.0-only
#include "Monitor.h"
#include "DeckLinkAPI.h"
#include <cstring>

// Only used from the video queue. 1080p Rec.709 limited-range UYVY.
static IDeckLinkOutput *out=nullptr;
static IDeckLinkMutableVideoFrame *frame=nullptr;
static const int pixels=1920*1080;
void tvConvert(const unsigned char *s,unsigned char *d,int n){
    for(int i=0;i<n;i+=2,s+=8,d+=4){
        int b=s[0]+s[4],g=s[1]+s[5],r=s[2]+s[6];
        d[0]=(128*512+256+112*b-86*g-26*r)>>9;
        d[1]=16+((16*s[0]+157*s[1]+47*s[2]+128)>>8);
        d[2]=(128*512+256+112*r-102*g-10*b)>>9;
        d[3]=16+((16*s[4]+157*s[5]+47*s[6]+128)>>8);
    }
}
int tvSend(const unsigned char *src){
    void *buffer=nullptr;
    if(!frame || frame->GetBytes(&buffer)!=S_OK || !buffer)return 5;
    auto dest=static_cast<unsigned char*>(buffer);
    if(src)tvConvert(src,dest,pixels);
    else for(int i=0;i<pixels;i++){dest[i*2]=128;dest[i*2+1]=16;}
    return out->DisplayVideoFrameSync(frame)==S_OK ? 0 : 5;
}
void tvStop(){
    if(frame){tvSend(nullptr);frame->Release();frame=nullptr;}
    if(out){out->DisableVideoOutput();out->Release();out=nullptr;}
}
int tvStart(int rate){
    tvStop();
    BMDDisplayMode mode;
    switch(rate){
        case 5994:mode=bmdModeHD1080p5994;break;
        case 6000:mode=bmdModeHD1080p6000;break;
        case 5000:mode=bmdModeHD1080p50;break;
        case 2997:mode=bmdModeHD1080p2997;break;
        case 3000:mode=bmdModeHD1080p30;break;
        default:return 3;
    }
    auto it=CreateDeckLinkIteratorInstance();
    if(!it)return 1;
    IDeckLink *dev=nullptr;
    int matches=0;
    while(it->Next(&dev)==S_OK && dev){
        CFStringRef name=nullptr;
        if(dev->GetModelName(&name)==S_OK && name){
            if(CFStringFind(name,CFSTR("Monitor 3G"),kCFCompareCaseInsensitive).location!=kCFNotFound){
                ++matches;
                if(!out)dev->QueryInterface(IID_IDeckLinkOutput,reinterpret_cast<void**>(&out));
            }
            CFRelease(name);
        }
        dev->Release();
    }
    it->Release();
    if(matches>1){if(out)out->Release();out=nullptr;return 6;}
    if(!out)return 2;
    if(out->EnableVideoOutput(mode,bmdVideoOutputFlagDefault)!=S_OK){
        out->Release();out=nullptr;return 3;
    }
    if(out->CreateVideoFrame(1920,1080,3840,bmdFormat8BitYUV,bmdFrameFlagDefault,&frame)!=S_OK || !frame){
        tvStop();return 4;
    }
    return 0;
}
