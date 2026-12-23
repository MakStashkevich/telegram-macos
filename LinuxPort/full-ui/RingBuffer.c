#define _GNU_SOURCE
#include <RingBuffer/RingBuffer.h>
#include <sys/mman.h>
#include <unistd.h>

bool TPCircularBufferInit(TPCircularBuffer *b, int32_t n) {
    return _TPCircularBufferInit(b, n, sizeof(*b));
}

bool _TPCircularBufferInit(TPCircularBuffer *b, int32_t n, size_t size) {
    long page = sysconf(_SC_PAGESIZE);
    if (!b || size != sizeof(*b) || n <= 0 || page <= 0) return false;
    size_t len = ((size_t)n + page - 1) / page * page;
    if (len > INT32_MAX) return false;
    int fd = memfd_create("telegram-ring", MFD_CLOEXEC);
    if (fd < 0) return false;
    if (ftruncate(fd, len)) { close(fd); return false; }
    // Reserve both halves before mapping the same pages into each half.
    char *base = mmap(NULL, 2 * len, PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (base == MAP_FAILED) { close(fd); return false; }
    for (size_t offset = 0; offset < 2 * len; offset += len) {
        if (mmap(base + offset, len, PROT_READ | PROT_WRITE,
                 MAP_SHARED | MAP_FIXED, fd, 0) == MAP_FAILED) {
            munmap(base, 2 * len);
            close(fd);
            return false;
        }
    }
    close(fd);
    *b = (TPCircularBuffer){ .buffer = base, .length = (int32_t)len };
    return true;
}

void TPCircularBufferCleanup(TPCircularBuffer *b) {
    if (b->buffer) munmap(b->buffer, (size_t)b->length * 2);
    memset(b, 0, sizeof(*b));
}

void TPCircularBufferClear(TPCircularBuffer *b) {
    int32_t available;
    if (TPCircularBufferTail(b, &available)) TPCircularBufferConsume(b, available);
}
