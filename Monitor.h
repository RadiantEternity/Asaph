// SPDX-License-Identifier: GPL-3.0-only
#ifdef __cplusplus
extern "C" {
#endif
int tvStart(int rate);
int tvSend(const unsigned char *bgra);
void tvStop(void);
void tvConvert(const unsigned char *src, unsigned char *out, int pixels);
#ifdef __cplusplus
}
#endif
