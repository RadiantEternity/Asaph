// SPDX-License-Identifier: GPL-3.0-only
#ifdef __cplusplus
extern "C" {
#endif
// All discovery and playback calls must be serialized on the video queue.
int tvScan(void);
long long tvPersistentID(int index);
void tvForget(void);
int tvDescribe(int index, char *name, int capacity, int *connections, int *bus, int *busy);
int tvSupports(int index, int rate);
int tvStart(int index, int rate);
int tvSend(const unsigned char *bgra);
void tvStop(void);
void tvConvert(const unsigned char *src, unsigned char *out, int pixels);
#ifdef __cplusplus
}
#endif
