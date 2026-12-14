// Vehicle stream accelerator. Lua owns the combat rules and image caches.
// No retained sprite pointers. Only contact candidates go back to Lua.
#include "pd_api.h"
#include <math.h>

static PlaydateAPI *pd;
typedef struct {
    float x, y, dx, dy, lastX, lastY, hx, hy, width;
    int born, age;
    LCDBitmap *image;
} Round;

// At most four new records per frame, crossing a 520 x 240 viewport.
// Return false at capacity so Lua can still run an ordinary sprite.
#define CAPACITY 512
static Round rounds[CAPACITY];
static int count, readIndex, writeIndex;
static float left, right, bottom;
static int frame;

static int reset(lua_State *L) {
    count = readIndex = writeIndex = 0;
    return 0;
}

static int append(lua_State *L) {
    const struct playdate_lua *lua = pd->lua;
    LCDBitmap *image = lua->getBitmap(9);
    if (count >= CAPACITY || !image) {
        lua->pushBool(0);
        return 1;
    }
    Round *r = &rounds[count++];
    r->x = r->lastX = lua->getArgFloat(1);
    r->y = r->lastY = lua->getArgFloat(2);
    r->dx = lua->getArgFloat(3);
    r->dy = lua->getArgFloat(4);
    r->width = lua->getArgFloat(5);
    r->hx = lua->getArgFloat(6);
    r->hy = lua->getArgFloat(7);
    r->born = lua->getArgInt(8);
    r->age = 0;
    r->image = image;
    lua->pushBool(1);
    return 1;
}

static void keep(Round *r) {
    if (r->age % 4 < 2 && (r->x < left || r->x > right || r->y < 0 || r->y > bottom)) return;
    if (r != &rounds[writeIndex]) rounds[writeIndex] = *r;
    ++writeIndex;
}

// First call starts a frame. Subsequent calls supply the previous contact's
// result, so hits can change the world before later queries in this tick.
static int advance(lua_State *L) {
    const struct playdate_lua *lua = pd->lua;
    if (lua->getArgCount() == 4) {
        frame = lua->getArgInt(1);
        left = lua->getArgFloat(2);
        right = lua->getArgFloat(3);
        bottom = lua->getArgFloat(4);
        readIndex = writeIndex = 0;
    } else if (readIndex && !lua->getArgBool(1)) {
        keep(&rounds[readIndex - 1]);
    }
    while (readIndex < count) {
        Round *r = &rounds[readIndex++];
        if (r->born != frame) {
            r->x += r->dx;
            r->y += r->dy;
            if (++r->age % 2 == 0) {
                float x = r->lastX, y = r->lastY, w = r->width;
                r->lastX = r->x;
                r->lastY = r->y;
                int n = 0;
                LCDSprite **hits = pd->sprite->querySpritesInRect(
                    (x < r->x ? x : r->x) - w/2, (y < r->y ? y : r->y) - w/2,
                    fabsf(r->x-x) + w, fabsf(r->y-y) + w, &n);
                if (hits) pd->system->realloc(hits, 0);
                if (n) {
                    lua->pushFloat(x);
                    lua->pushFloat(y);
                    lua->pushFloat(r->x);
                    lua->pushFloat(r->y);
                    lua->pushFloat(w);
                    return 5;
                }
            }
        }
        keep(r);
    }
    count = writeIndex;
    readIndex = 0;
    lua->pushNil();
    lua->pushInt(count);
    return 2;
}

static int draw(lua_State *L) {
    int x = pd->lua->getArgInt(1), y = pd->lua->getArgInt(2);
    for (int i = 0; i < count; ++i) {
        Round *r = &rounds[i];
        pd->graphics->drawBitmap(r->image, (int)floorf(r->x - r->hx + 0.5f) + x,
                                (int)floorf(r->y - r->hy + 0.5f) + y, kBitmapUnflipped);
    }
    return 0;
}

int eventHandler(PlaydateAPI *api, PDSystemEvent event, uint32_t arg) {
    if (event == kEventInitLua) {
        pd = api;
        const char *err = NULL;
        pd->lua->addFunction(reset, "streamReset", &err);
        pd->lua->addFunction(append, "streamAppend", &err);
        pd->lua->addFunction(advance, "streamAdvance", &err);
        pd->lua->addFunction(draw, "streamDraw", &err);
    }
    return 0;
}
