// SPDX-License-Identifier: GPL-3.0-only
#include "Monitor.h"
#include "DeckLinkAPI.h"
#include <cstring>
#include <vector>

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
// Hold the exact interfaces listed in the picker. Re-enumerating by ordinal at
// start could put slides on a different device after a cable change.
struct Device {
    IDeckLink* device;
    IDeckLinkOutput* output;
};
static std::vector<Device> devices;
void tvForget(){
    for(auto d:devices){d.output->Release();d.device->Release();}
    devices.clear();
}
int tvScan(){
    tvForget();
    auto it=CreateDeckLinkIteratorInstance();
    if(!it)return -1;
    IDeckLink *dev=nullptr;
    while(it->Next(&dev)==S_OK && dev){
        IDeckLinkOutput *candidate=nullptr;
        if(dev->QueryInterface(IID_IDeckLinkOutput,reinterpret_cast<void**>(&candidate))==S_OK && candidate)
            devices.push_back({dev,candidate});
        else dev->Release();
    }
    it->Release();
    return static_cast<int>(devices.size());
}
static bool valid(int index){return index>=0 && static_cast<size_t>(index)<devices.size();}
long long tvPersistentID(int index){
    if(!valid(index))return 0;
    IDeckLinkProfileAttributes *attr=nullptr;
    if(devices[index].device->QueryInterface(IID_IDeckLinkProfileAttributes,reinterpret_cast<void**>(&attr))!=S_OK || !attr)return 0;
    int64_t value=0;
    auto result=attr->GetInt(BMDDeckLinkPersistentID,&value);
    attr->Release();
    return result==S_OK ? value : 0;
}
int tvDescribe(int index,char *name,int capacity,int *connections,int *bus,int *busy){
    if(!valid(index)||!name||capacity<1||!connections||!bus||!busy)return 0;
    auto dev=devices[index].device;
    *connections=0;*bus=0;*busy=0;name[0]=0;
    IDeckLinkProfileAttributes* attr=nullptr;
    if(dev->QueryInterface(IID_IDeckLinkProfileAttributes,reinterpret_cast<void**>(&attr))==S_OK && attr){
        int64_t bits=0;
        bool playback=attr->GetInt(BMDDeckLinkVideoIOSupport,&bits)!=S_OK || (bits&bmdDeviceSupportsPlayback);
        if(attr->GetInt(BMDDeckLinkVideoOutputConnections,&bits)==S_OK)*connections=static_cast<int>(bits);
        if(attr->GetInt(BMDDeckLinkDeviceInterface,&bits)==S_OK){
            if(bits==bmdDeviceInterfaceThunderbolt)*bus=1;
            if(bits==bmdDeviceInterfacePCI)*bus=2;
            if(bits==bmdDeviceInterfaceUSB)*bus=3;
        }
        attr->Release();
        if(!playback)return 0;
    }
    IDeckLinkStatus* status=nullptr;
    if(dev->QueryInterface(IID_IDeckLinkStatus,reinterpret_cast<void**>(&status))==S_OK && status){
        int64_t flags=0;
        if(status->GetInt(bmdDeckLinkStatusBusy,&flags)==S_OK)*busy=(flags&bmdDevicePlaybackBusy)!=0;
        status->Release();
    }
    CFStringRef label=nullptr;
    if(dev->GetDisplayName(&label)!=S_OK || !label)dev->GetModelName(&label);
    if(label){
        if(!CFStringGetCString(label,name,capacity,kCFStringEncodingUTF8))name[0]=0;
        CFRelease(label);
    }
    return 1;
}
static BMDDisplayMode hdMode(int rate){
    switch(rate){
        case 5994:return bmdModeHD1080p5994;
        case 6000:return bmdModeHD1080p6000;
        case 5000:return bmdModeHD1080p50;
        case 2997:return bmdModeHD1080p2997;
        case 3000:return bmdModeHD1080p30;
        case 2500:return bmdModeHD1080p25;
        case 2400:return bmdModeHD1080p24;
        case 2398:return bmdModeHD1080p2398;
        default:return bmdModeUnknown;
    }
}
int tvSupports(int index,int rate){
    auto mode=hdMode(rate);
    if(!valid(index)||mode==bmdModeUnknown)return 0;
    bool supported=false;
    BMDDisplayMode actual=bmdModeUnknown;
    return devices[index].output->DoesSupportVideoMode(bmdVideoConnectionUnspecified,mode,bmdFormat8BitYUV,
        bmdNoVideoOutputConversion,bmdSupportedVideoModeDefault,&actual,&supported)==S_OK && supported;
}
int tvStart(int index,int rate){
    if(out)return 6;
    auto mode=hdMode(rate);
    if(mode==bmdModeUnknown)return 3;
    if(!valid(index))return 2;
    if(!tvSupports(index,rate))return 3;
    out=devices[index].output;
    out->AddRef();
    if(out->EnableVideoOutput(mode,bmdVideoOutputFlagDefault)!=S_OK){
        out->Release();out=nullptr;return 3;
    }
    if(out->CreateVideoFrame(1920,1080,3840,bmdFormat8BitYUV,bmdFrameFlagDefault,&frame)!=S_OK || !frame){
        tvStop();return 4;
    }
    return 0;
}
