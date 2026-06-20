// 7zip_api.h — C API for lib7zip_static.a
// All strings are UTF-8. Caller owns nothing returned by value.
#ifndef LIB7ZIP_API_H
#define LIB7ZIP_API_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

// --- Result codes ---
#define SZ_OK           0
#define SZ_ERR_OPEN     1   // could not open/detect archive
#define SZ_ERR_PASSWORD 2   // wrong or missing password
#define SZ_ERR_IO       3   // read/write error
#define SZ_ERR_FORMAT   4   // unsupported format
#define SZ_ERR_MEM      5   // out of memory
#define SZ_ERR_PARAM    6   // bad argument

// --- Types ---
typedef struct sz_archive_impl* sz_archive_t;

// Progress callback: processed and total bytes. Return 0 to continue, non-zero to cancel.
typedef int (*sz_progress_fn)(uint64_t processed, uint64_t total, void* ctx);

typedef struct {
    char     path[2048];  // entry path inside archive (UTF-8)
    uint64_t size;        // uncompressed size in bytes
    uint64_t compressed;  // compressed size in bytes
    uint32_t crc;
    int      is_dir;      // 1 if directory entry
} sz_item_info_t;

// --- API ---

// Open an archive at `path` for reading. On success writes handle to *out.
int sz_open(const char* path, sz_archive_t* out);

// Return number of items in archive.
int sz_item_count(sz_archive_t h, uint32_t* out);

// Fill *info for item at index. Returns SZ_ERR_PARAM if index out of range.
int sz_item_info(sz_archive_t h, uint32_t index, sz_item_info_t* info);

// Extract all items to dest_dir. Optional progress callback (may be NULL).
// password: UTF-8; NULL or "" means no password (only 7z and zip entries need it)
int sz_extract(sz_archive_t h, const char* dest_dir, const char* password,
               sz_progress_fn cb, void* ctx);

// Close and free handle.
void sz_close(sz_archive_t h);

// Compress `count` file/dir paths into `out_path`.
// fmt: "7z", "zip", "tar", "gzip", "bzip2", "xz"  (NULL defaults to "7z")
// level: 0=store 1=fastest 3=fast 5=normal 7=maximum 9=ultra (-1=format default)
// password: UTF-8; NULL or "" means no encryption (only 7z and zip support it)
int sz_compress(const char** paths, int count, const char* out_path,
                const char* fmt, int level, const char* password,
                sz_progress_fn cb, void* ctx);

// Human-readable error string for a result code.
const char* sz_error_str(int code);

#ifdef __cplusplus
}
#endif

#endif // LIB7ZIP_API_H
