#include <RingBuffer/RingBuffer.h>
int main(void) {
    TPCircularBuffer b = {0};
    int32_t n;
    assert(!TPCircularBufferInit(&b, 0));
    assert(!TPCircularBufferInit(&b, INT32_MAX));
    assert(!_TPCircularBufferInit(&b, 100, 1));
    for (int i = 0; i < 100; ++i) {
        assert(TPCircularBufferInit(&b, 3001));
        assert(b.length >= 3001);
        memset(TPCircularBufferHead(&b, &n), 1, b.length);
        TPCircularBufferProduce(&b, b.length);
        assert(!TPCircularBufferHead(&b, &n) && !n);
        TPCircularBufferConsume(&b, b.length - 2);
        assert(TPCircularBufferProduceBytes(&b, "abcd", 4));
        void *p = TPCircularBufferTail(&b, &n);
        assert(n == 6 && !memcmp(p, "\1\1abcd", 6));
        TPCircularBufferClear(&b);
        assert(!TPCircularBufferTail(&b, &n) && !n);
        assert(TPCircularBufferProduceBytes(&b, "zyx", 3));
        assert(!memcmp(TPCircularBufferTail(&b, &n), "zyx", 3));
        TPCircularBufferCleanup(&b);
        assert(!b.buffer);
    }
}
