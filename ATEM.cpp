// SPDX-License-Identifier: GPL-3.0-only
#include "BMDSwitcherAPI.h"
#include <cstdio>
int main(int argc,char**argv){
    if(argc!=2)return 1;
    auto discovery=CreateBMDSwitcherDiscoveryInstance();
    if(!discovery){puts("Install Blackmagic ATEM Switchers software on this Mac.");return 1;}
    auto address=CFStringCreateWithCString(nullptr,argv[1],kCFStringEncodingUTF8);
    IBMDSwitcher* sw=nullptr;
    BMDSwitcherConnectToFailure reason;
    if(discovery->ConnectTo(address,&sw,&reason)!=S_OK || !sw){
        if(sw)sw->Release();
        discovery->Release();CFRelease(address);
        puts("Could not connect. Check the IP, network and ATEM software version.");return 1;
    }
    CFStringRef name=nullptr;
    char model[256]="ATEM";
    if(sw->GetProductName(&name)==S_OK && name){
        CFStringGetCString(name,model,sizeof(model),kCFStringEncodingUTF8);CFRelease(name);
    }
    printf("%s",model);
    IBMDSwitcherMixEffectBlockIterator* it=nullptr;
    if(sw->CreateIterator(IID_IBMDSwitcherMixEffectBlockIterator,(void**)&it)==S_OK && it){
        IBMDSwitcherMixEffectBlock* me=nullptr;
        if(it->Next(&me)==S_OK && me){
            BMDSwitcherInputId p,v;
            if(me->GetProgramInput(&p)==S_OK && me->GetPreviewInput(&v)==S_OK)
                printf("   •   Program %lld   /   Preview %lld",(long long)p,(long long)v);
            me->Release();
        }
        it->Release();
    }
    puts("");sw->Release();discovery->Release();CFRelease(address);
}
