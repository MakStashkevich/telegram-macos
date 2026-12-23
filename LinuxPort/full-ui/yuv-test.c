#include <YuvConversion/YUV.h>
#include <assert.h>
#include <string.h>
int main(void) {
    uint8_t src[24]={0,0,255,255,0,0,255,255,0,0,0,0,0,0,255,255,0,0,255,255};
    uint8_t dst[24]={0}, packed[10]={0};
    encodeRGBAToYUVA(packed,src,2,2,12,true,false);
    assert(packed[0]==54 && packed[4]==99 && packed[5]==255 && packed[8]==255);
    decodeYUVAToRGBA(packed,dst,2,2,12);
    assert(dst[0]<=1 && dst[2]>=253 && dst[3]==255 && dst[14]>=253 && dst[8]==0);
    src[3]=0;src[7]=136;
    encodeRGBAToYUVA(packed,src,2,2,12,true,false);
    decodeYUVAToRGBA(packed,dst,2,2,12);
    assert(dst[2]==0 && dst[3]==0 && dst[7]==136);
    encodeRGBAToYUVA(packed,src,2,2,12,false,false);
    assert(packed[6]==0 && packed[7]==136);
    src[3]=src[7]=255;
    uint8_t scaled[40]={0};
    resizeAndEncodeRGBAToYUVA(scaled,src,4,4,16,2,2,12,true);
    assert(scaled[15]==54 && scaled[39]==255);
    uint8_t y[]={16,235,0,235,16,0}, uv[]={128};
    decodeYUVAPlanesToRGBA(y,3,uv,1,uv,1,false,NULL,dst,2,2,12,false);
    assert(dst[0]==0 && dst[4]==255 && dst[12]==255 && dst[16]==0);
}
