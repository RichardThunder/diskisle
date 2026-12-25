#include "DiskWalk.h"
#include <errno.h>
#include <fts.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

struct Walk {
    FTS *tree;
    bool startup;
    dev_t systemDevice;
    dev_t dataDevice;
};

Walk *walk_open(const char *path) {
    Walk *walk = calloc(1, sizeof(Walk));
    if (!walk) return NULL;
    walk->startup = !strcmp(path, "/");
    // On the startup disk, macOS merges the system and writable Data volumes.
    // Permit both devices via the public paths, skipping the second mount tree.
    struct stat data;
    if (walk->startup && !stat("/System/Volumes/Data", &data))
        walk->dataDevice = data.st_dev;
    char *paths[] = { (char *)path, NULL };
    int flags = FTS_PHYSICAL | FTS_NOCHDIR;
    if (!walk->startup) flags |= FTS_XDEV;
    walk->tree = fts_open(paths, flags, NULL);
    if (!walk->tree) { free(walk); return NULL; }
    return walk;
}

bool walk_next(Walk *walk, WalkEntry *out) {
    FTSENT *e;
    while ((e = fts_read(walk->tree))) {
        *out = (WalkEntry){.name = e->fts_name, .path = e->fts_path, .depth = e->fts_level};
        switch (e->fts_info) {
            case FTS_D: {
                dev_t dev = e->fts_statp->st_dev;
                if (e->fts_level == 0) walk->systemDevice = dev;
                bool otherDevice = dev != walk->systemDevice &&
                    !(walk->startup && dev == walk->dataDevice);
                if (otherDevice || (walk->startup &&
                    (!strcmp(e->fts_path, "/System/Volumes") || !strcmp(e->fts_path, "/Volumes")))) {
                    fts_set(walk->tree, e, FTS_SKIP);
                    out->kind = WalkSkipped;
                    break;
                }
                out->kind = WalkEnter;
                out->modified = e->fts_statp->st_mtimespec.tv_sec;
                break;
            }
            case FTS_DP:
                out->kind = WalkLeave;
                break;
            case FTS_F: {
                struct stat *s = e->fts_statp;
                out->kind = WalkFile;
                out->allocated = s->st_blocks * 512;
                out->logical = s->st_size;
                out->modified = s->st_mtimespec.tv_sec;
                out->linked = s->st_nlink > 1;
                out->inode = s->st_ino;
                out->device = s->st_dev;
                break;
            }
            case FTS_NS: case FTS_ERR: case FTS_DNR: case FTS_DC:
                out->kind = WalkProblem;
                out->error = e->fts_errno ? e->fts_errno : ELOOP;
                break;
            default:
                out->kind = WalkSkipped; // symbolic links, devices, sockets
        }
        return true;
    }
    return false;
}

void walk_close(Walk *walk) {
    fts_close(walk->tree);
    free(walk);
}
