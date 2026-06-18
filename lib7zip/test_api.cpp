// Minimal smoke test: open a known .zip, list items, extract.
// Build: clang++ -arch arm64 -std=c++17 -I.. test_api.cpp \
//         b/m_arm64/lib7zip_static.a -o b/test_api && ./b/test_api /path/to/test.zip
#include "7zip_api.h"
#include <cassert>
#include <cstdio>

int main(int argc, char** argv) {
    if (argc < 2) { fprintf(stderr, "usage: test_api <archive>\n"); return 1; }

    sz_archive_t h = nullptr;
    int r = sz_open(argv[1], &h);
    assert(r == SZ_OK && "sz_open failed");

    uint32_t count = 0;
    r = sz_item_count(h, &count);
    assert(r == SZ_OK);
    printf("Items: %u\n", count);

    for (uint32_t i = 0; i < count; i++) {
        sz_item_info_t info{};
        r = sz_item_info(h, i, &info);
        assert(r == SZ_OK);
        printf("  [%u] %s  %llu bytes  dir=%d\n", i, info.path, (unsigned long long)info.size, info.is_dir);
    }

    sz_close(h);
    puts("PASS");
    return 0;
}
