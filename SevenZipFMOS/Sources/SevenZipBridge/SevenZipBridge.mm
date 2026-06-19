#import "SevenZipBridge.h"
#include "../../../lib7zip/7zip_api.h"
#include <vector>
#include <cstring>

static NSError* sz_make_error(int code) {
    return [NSError errorWithDomain:@"SevenZipErrorDomain"
                              code:code
                          userInfo:@{NSLocalizedDescriptionKey:
                              @(sz_error_str(code))}];
}

// ---- SZEntry ----

@implementation SZEntry {
    sz_item_info_t _info;
}

- (instancetype)initWithInfo:(const sz_item_info_t*)info {
    if (!(self = [super init])) return nil;
    memcpy(&_info, info, sizeof(_info));
    return self;
}

- (NSString*)path          { return @(_info.path); }
- (uint64_t)size           { return _info.size; }
- (uint64_t)compressedSize { return _info.compressed; }
- (uint32_t)crc            { return _info.crc; }
- (BOOL)isDirectory        { return _info.is_dir != 0; }

@end

// ---- SZArchive ----

@implementation SZArchive {
    sz_archive_t _handle;
    NSString*    _path;
    NSArray<SZEntry*>* _entries;
}

- (nullable instancetype)initWithPath:(NSString*)path error:(NSError**)error {
    if (!(self = [super init])) return nil;

    sz_archive_t h = NULL;
    int r = sz_open(path.UTF8String, &h);
    if (r != SZ_OK) {
        if (error) *error = sz_make_error(r);
        return nil;
    }

    _handle = h;
    _path   = path;

    // Pre-load all entries
    uint32_t count = 0;
    sz_item_count(h, &count);
    NSMutableArray* entries = [NSMutableArray arrayWithCapacity:count];
    for (uint32_t i = 0; i < count; i++) {
        sz_item_info_t info;
        memset(&info, 0, sizeof(info));
        if (sz_item_info(h, i, &info) == SZ_OK) {
            [entries addObject:[[SZEntry alloc] initWithInfo:&info]];
        }
    }
    _entries = [entries copy];
    return self;
}

- (void)dealloc { if (_handle) sz_close(_handle); }

- (NSArray<SZEntry*>*)entries { return _entries; }
- (NSString*)path             { return _path; }

- (BOOL)extractTo:(NSString*)destDir
         progress:(nullable SZProgressBlock)progress
            error:(NSError**)error {

    struct Ctx { SZProgressBlock blk; BOOL cancelled; };
    Ctx ctx;
    ctx.blk = progress;
    ctx.cancelled = NO;

    sz_progress_fn fn = NULL;
    if (progress) {
        fn = [](uint64_t p, uint64_t t, void* c) -> int {
            Ctx* ctx = (Ctx*)c;
            ctx->cancelled = !ctx->blk(p, t);
            return ctx->cancelled ? 1 : 0;
        };
    }

    int r = sz_extract(_handle, destDir.UTF8String, fn, progress ? &ctx : NULL);
    if (r != SZ_OK && error) *error = sz_make_error(r);
    return r == SZ_OK;
}

+ (BOOL)compress:(NSArray<NSString*>*)paths
              to:(NSString*)outPath
          format:(NSString*)format
        progress:(nullable SZProgressBlock)progress
           error:(NSError**)error {

    std::vector<const char*> cPaths;
    cPaths.reserve(paths.count);
    for (NSString* p in paths) cPaths.push_back(p.UTF8String);

    int r = sz_compress(cPaths.data(), (int)cPaths.size(),
                        outPath.UTF8String, format.UTF8String,
                        NULL, NULL);
    if (r != SZ_OK && error) *error = sz_make_error(r);
    return r == SZ_OK;
}

@end
