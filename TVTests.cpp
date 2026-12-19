// SPDX-License-Identifier: GPL-3.0-only
#include "Monitor.h"
#include <cassert>
#include <cstdio>
int main(){
    unsigned char pixels[]={0,0,0,255,255,255,255,255,0,0,255,255,0,0,255,255};
    unsigned char dest[8]={};
    tvConvert(pixels,dest,4);
    assert(dest[0]==128 && dest[1]==16 && dest[2]==128 && dest[3]==235);
    assert(dest[4]==102 && dest[5]==63 && dest[6]==240 && dest[7]==63);
    assert(tvSend(nullptr)==5);
    assert(tvStart(0,1)==3);
    assert(tvStart(-1,5994)==2);
    assert(tvSupports(0,5994)==0);
    assert(tvDescribe(0,nullptr,0,nullptr,nullptr,nullptr)==0);
    tvForget();
    tvStop();
    puts("Video conversion, invalid mode and stopped state passed");
}
