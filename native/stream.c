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
// SDK numeric tag from constants.lua. Unmarked sprites always go to Lua.
#define STREAM_PASS_THROUGH 1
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
    // Rounds born together commonly cross the same empty space. Only
    // share negative results, and never across a return to Lua.
    int clearThrough = readIndex;
    while (readIndex < count) {
        Round *r = &rounds[readIndex++];
        if (r->born != frame) {
            r->x += r->dx;
            r->y += r->dy;
            if (++r->age % 2 == 0) {
                float x = r->lastX, y = r->lastY, w = r->width;
                r->lastX = r->x;
                r->lastY = r->y;
                if (readIndex <= clearThrough) {
                    keep(r);
                    continue;
                }
                float x0 = (x < r->x ? x : r->x) - w/2;
                float y0 = (y < r->y ? y : r->y) - w/2;
                float width = fabsf(r->x-x) + w, height = fabsf(r->y-y) + w;
                int end = readIndex;
                if (end < count && rounds[end].born == r->born) {
                    float x1 = x0 + width, y1 = y0 + height;
                    do {
                        const Round *s = &rounds[end];
                        if (s->age + 1 != r->age) break;
                        float u = s->x + s->dx, v = s->y + s->dy;
                        float a = (s->lastX < u ? s->lastX : u) - s->width/2;
                        float b = (s->lastY < v ? s->lastY : v) - s->width/2;
                        float c = a + (fabsf(u-s->lastX) + s->width);
                        float d = b + (fabsf(v-s->lastY) + s->width);
                        if (a < x0) x0 = a;
                        if (b < y0) y0 = b;
                        if (c > x1) x1 = c;
                        if (d > y1) y1 = d;
                        ++end;
                    } while (end < count && rounds[end].born == r->born);
                    // Round outwards to cover floating point differences.
                    width = ceilf(x1) - floorf(x0);
                    height = ceilf(y1) - floorf(y0);
                    x0 = floorf(x0);
                    y0 = floorf(y0);
                }
                int n = 0;
                LCDSprite **hits = pd->sprite->querySpritesInRect(x0, y0, width, height, &n);
                // Pickups and the rider can cover the entire origin of a
                // volley. Only discard a group if every hit is transparent.
                while (n && pd->sprite->getTag(hits[n-1]) == STREAM_PASS_THROUGH) --n;
                if (hits) pd->system->realloc(hits, 0);
                if (n) {
                    // Lua rechecks this round's exact sweep. It may alter
                    // the world, so the next round must query it again.
                    lua->pushFloat(x);
                    lua->pushFloat(y);
                    lua->pushFloat(r->x);
                    lua->pushFloat(r->y);
                    lua->pushFloat(w);
                    return 5;
                }
                clearThrough = end;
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
    int busy = pd->lua->getArgBool(3);
    for (int i = 0; i < count; ++i) {
        Round *r = &rounds[i];
        // Compaction keeps volleys contiguous, even when their first
        // member was removed. This only thins the displayed tracers.
        if (busy && i && r->born == rounds[i-1].born) continue;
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
