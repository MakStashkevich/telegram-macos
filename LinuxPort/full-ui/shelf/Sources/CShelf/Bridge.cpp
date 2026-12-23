#include "Bridge.h"
#include "shelf-pack.hpp"
struct ShelfHandle {
    mapbox::ShelfPack pack;
    int32_t next = 0, count = 0;
    ShelfHandle(int32_t w, int32_t h) : pack(w,h) {}
};
ShelfHandle *shelf_create(int32_t w, int32_t h) {
    return new ShelfHandle(w,h);
}
void shelf_destroy(ShelfHandle *s) { delete s; }
bool shelf_empty(ShelfHandle *s) { return s->count == 0; }
ShelfPackItem shelf_add(ShelfHandle *s, int32_t w, int32_t h) {
    if (w>0 && h>0 && s->next<INT32_MAX) {
        if (auto b=s->pack.packOne(s->next++,w,h)) {
            ++s->count;
            return {b->id,b->x,b->y,b->w,b->h};
        }
    }
    return {-1,0,0,0,0};
}
void shelf_remove(ShelfHandle *s, int32_t id) {
    if (auto bin=s->pack.getBin(id)) {
        s->pack.unref(*bin);
        --s->count;
    }
}
