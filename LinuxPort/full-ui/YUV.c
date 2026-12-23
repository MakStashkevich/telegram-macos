#include <YuvConversion/YUV.h>
#include <stddef.h>
#include <stdlib.h>

// Telegram stores BGRA pixels and full-range BT.709 NV12 plus a separate alpha plane.
static uint8_t byte(double v) {
    return v < 0 ? 0 : v > 255 ? 255 : (uint8_t)(v + .5);
}
static bool valid(int w, int h, int stride) {
    return w > 0 && h > 0 && w <= INT32_MAX / 4 && stride >= w * 4;
}
static uint8_t channel(double v, int a, bool undo) {
    if (!a) return 0;
    return byte(byte(v) * (undo ? 255.0 / a : a / 255.0));
}
void encodeRGBAToYUVA(uint8_t *dst, const uint8_t *src, int w, int h, int stride,
                      bool compact, bool undo) {
    if (!src || !dst || !valid(w,h,stride) || (w|h)&1) return;
    size_t count = (size_t)w*h;
    uint8_t *alpha = dst + (compact ? count*2 : count*3/2);
    for (int y=0;y<h;y+=2) for (int x=0;x<w;x+=2) {
        double cb=0, cr=0;
        for (int k=0;k<4;k++) {
            size_t row=y+k/2, col=x+k%2, i=row*w+col;
            const uint8_t *p=src+row*stride+col*4;
            int a=p[3];
            double b=undo?channel(p[0],a,true):p[0], g=undo?channel(p[1],a,true):p[1],
                   r=undo?channel(p[2],a,true):p[2];
            double l=.2126*r+.7152*g+.0722*b;
            dst[i]=byte(l);
            cb+=(b-l)/1.8556;
            cr+=(r-l)/1.5748;
            if (!compact) alpha[i]=a;
            else if (i%2) alpha[i/2]|=a>>4;
            else alpha[i/2]=a&240;
        }
        size_t uv=count+(size_t)(y/2)*w+x;
        dst[uv]=byte(128+cb/4);
        dst[uv+1]=byte(128+cr/4);
    }
}
void resizeAndEncodeRGBAToYUVA(uint8_t *dst,const uint8_t *src,int w,int h,int stride,
                               int sw,int sh,int ss,bool undo) {
    if (!src || !dst || !valid(w,h,stride) || !valid(sw,sh,ss) || (w|h)&1) return;
    uint8_t *pixels=malloc((size_t)stride*h);
    if (!pixels) return;
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) {
        double u=(x+.5)*sw/w-.5, v=(y+.5)*sh/h-.5;
        if (u<0) u=0;
        if (v<0) v=0;
        int i=(int)u,j=(int)v;
        u-=i; v-=j;
        const uint8_t *a=src+(size_t)j*ss+4*i, *b=a+(j+1<sh?ss:0);
        int dx=i+1<sw?4:0;
        for (int c=0;c<4;c++)
            pixels[(size_t)y*stride+x*4+c]=byte((1-v)*((1-u)*a[c]+u*a[c+dx])+v*((1-u)*b[c]+u*b[c+dx]));
    }
    encodeRGBAToYUVA(dst,pixels,w,h,stride,true,undo);
    free(pixels);
}
void decodeYUVAToRGBA(const uint8_t *src,uint8_t *dst,int w,int h,int stride) {
    if (!src || !dst || !valid(w,h,stride) || (w|h)&1) return;
    size_t count=(size_t)w*h;
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) {
        size_t i=(size_t)y*w+x, uv=count+(size_t)(y/2)*w+(x&~1);
        int cb=src[uv]-128,cr=src[uv+1]-128,l=src[i];
        uint8_t *p=dst+(size_t)y*stride+x*4;
        int a=((src[2*count+i/2]>>(i%2?0:4))&15)*17;
        p[0]=channel(l+1.8556*cb,a,false);
        p[1]=channel(l-.187324*cb-.468124*cr,a,false);
        p[2]=channel(l+1.5748*cr,a,false);
        p[3]=a;
    }
}
// Video uses limited-range BT.601 I420. Alpha has the luma stride.
void decodeYUVAPlanesToRGBA(const uint8_t *yp,int ys,const uint8_t *u,int us,
                            const uint8_t *v,int vs,bool hasAlpha,const uint8_t *alpha,
                            uint8_t *dst,int w,int h,int stride,bool undo) {
    if (!valid(w,h,stride) || !yp || !u || !v || !dst || (hasAlpha&&!alpha) ||
        ys<w || us<(w+1)/2 || vs<(w+1)/2) return;
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) {
        size_t i=(size_t)y*ys+x, row=y/2;
        double l=(yp[i]-16)*255.0/219;
        int cb=u[row*us+x/2]-128, cr=v[row*vs+x/2]-128;
        int a=hasAlpha?alpha[i]:255;
        uint8_t *p=dst+(size_t)y*stride+x*4;
        p[0]=channel(l+2.017232*cb,a,undo);
        p[1]=channel(l-.391762*cb-.812968*cr,a,undo);
        p[2]=channel(l+1.596027*cr,a,undo);
        p[3]=a;
    }
}
