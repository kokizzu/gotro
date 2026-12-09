#include "goose.h"

#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>

#ifdef _WIN32
#include <windows.h>
typedef HMODULE gotro_zstd_library;
#else
#include <dlfcn.h>
typedef void *gotro_zstd_library;
#endif

typedef size_t (*gotro_zstd_compress_bound_fn)(size_t);
typedef size_t (*gotro_zstd_compress_fn)(void *, size_t, const void *, size_t, int);
typedef size_t (*gotro_zstd_decompress_fn)(void *, size_t, const void *, size_t);
typedef unsigned (*gotro_zstd_is_error_fn)(size_t);

typedef struct {
    gotro_zstd_library library;
    gotro_zstd_compress_bound_fn compress_bound;
    gotro_zstd_compress_fn compress;
    gotro_zstd_decompress_fn decompress;
    gotro_zstd_is_error_fn is_error;
} gotro_zstd_api;

static void gotro_zstd_close(gotro_zstd_library library) {
#ifdef _WIN32
    if (library) FreeLibrary(library);
#else
    if (library) dlclose(library);
#endif
}

static gotro_zstd_library gotro_zstd_open_one(const char *name) {
#ifdef _WIN32
    return LoadLibraryA(name);
#else
    return dlopen(name, RTLD_NOW | RTLD_LOCAL);
#endif
}

static void *gotro_zstd_symbol(gotro_zstd_library library, const char *name) {
#ifdef _WIN32
    return (void *)GetProcAddress(library, name);
#else
    return dlsym(library, name);
#endif
}

static int gotro_zstd_load(gotro_zstd_api *api) {
#ifdef _WIN32
    static const char *names[] = {"libzstd.dll", "zstd.dll"};
#elif defined(__APPLE__)
    static const char *names[] = {"libzstd.1.dylib", "libzstd.dylib"};
#else
    static const char *names[] = {"libzstd.so.1", "libzstd.so"};
#endif
    const size_t name_count = sizeof(names) / sizeof(names[0]);
    for (size_t i = 0; i < name_count && !api->library; ++i) {
        api->library = gotro_zstd_open_one(names[i]);
    }
    if (!api->library) return 0;

    api->compress_bound = (gotro_zstd_compress_bound_fn)gotro_zstd_symbol(api->library, "ZSTD_compressBound");
    api->compress = (gotro_zstd_compress_fn)gotro_zstd_symbol(api->library, "ZSTD_compress");
    api->decompress = (gotro_zstd_decompress_fn)gotro_zstd_symbol(api->library, "ZSTD_decompress");
    api->is_error = (gotro_zstd_is_error_fn)gotro_zstd_symbol(api->library, "ZSTD_isError");
    if (!api->compress_bound || !api->compress || !api->decompress || !api->is_error) {
        gotro_zstd_close(api->library);
        api->library = 0;
        return 0;
    }
    return 1;
}

typedef struct {
    const uint8_t *data;
    int64_t len;
} gotro_ch_bytes;

int32_t gotro_ch_zstd_compress(gotro_ch_bytes input, gs_rref output) {
    const size_t max_input_size = 16U * 1024U * 1024U;
    const size_t max_buffer_size = 17U * 1024U * 1024U;
    if (input.len < 0 || (uint64_t)input.len > max_input_size || (!input.data && input.len != 0)) return 0;

    gotro_zstd_api api = {0};
    if (!gotro_zstd_load(&api)) return 0;
    size_t input_size = (size_t)input.len;
    size_t capacity = api.compress_bound(input_size);
    if (api.is_error(capacity) || capacity > max_buffer_size) {
        gotro_zstd_close(api.library);
        return 0;
    }
    uint8_t empty_input = 0;
    const void *source = input.data ? input.data : &empty_input;
    void *buffer = malloc(capacity ? capacity : 1);
    if (!buffer) {
        gotro_zstd_close(api.library);
        return 0;
    }
    size_t compressed_size = api.compress(buffer, capacity, source, input_size, 3);
    int ok = !api.is_error(compressed_size) && compressed_size <= max_buffer_size;
    if (ok) gs_bld_append(output, buffer, compressed_size);
    free(buffer);
    gotro_zstd_close(api.library);
    return ok ? 1 : 0;
}

int32_t gotro_ch_zstd_decompress(gotro_ch_bytes input, uint64_t expected_length, gs_rref output) {
    const size_t max_frame_size = 16U * 1024U * 1024U;
    if (input.len < 0 || (uint64_t)input.len > max_frame_size || expected_length > max_frame_size
        || (!input.data && input.len != 0)) return 0;

    gotro_zstd_api api = {0};
    if (!gotro_zstd_load(&api)) return 0;
    size_t output_size = (size_t)expected_length;
    void *buffer = malloc(output_size ? output_size : 1);
    if (!buffer) {
        gotro_zstd_close(api.library);
        return 0;
    }
    uint8_t empty_input = 0;
    const void *source = input.data ? input.data : &empty_input;
    size_t decoded_size = api.decompress(buffer, output_size, source, (size_t)input.len);
    int ok = !api.is_error(decoded_size) && decoded_size == output_size;
    if (ok && decoded_size > 0) gs_bld_append(output, buffer, decoded_size);
    free(buffer);
    gotro_zstd_close(api.library);
    return ok ? 1 : 0;
}
