#pragma once
#include <stdint.h>
#include <stdbool.h>

typedef struct Walk Walk;
typedef enum { WalkEnter, WalkLeave, WalkFile, WalkProblem, WalkSkipped } WalkKind;

typedef struct {
    WalkKind kind;
    const char *name;
    const char *path;
    int depth;
    int error;
    int64_t modified;
    int64_t allocated;
    int64_t logical;
    uint64_t inode;
    int32_t device;
    bool linked;
} WalkEntry;

// Strings remain valid only until the next call to walk_next or walk_close.
Walk *walk_open(const char *path);
bool walk_next(Walk *walk, WalkEntry *out);
void walk_close(Walk *walk);
