#include <stdint.h>
#include <stdbool.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct ShelfHandle ShelfHandle;
typedef struct { int32_t itemId, x, y, width, height; } ShelfPackItem;
ShelfHandle *shelf_create(int32_t w, int32_t h);
ShelfPackItem shelf_add(ShelfHandle *, int32_t w, int32_t h);
void shelf_remove(ShelfHandle *, int32_t id);
bool shelf_empty(ShelfHandle *);
void shelf_destroy(ShelfHandle *);
#ifdef __cplusplus
}
#endif
