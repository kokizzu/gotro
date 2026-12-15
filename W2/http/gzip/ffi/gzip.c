#include "goose.h"

#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>

#ifdef _WIN32
#include <windows.h>
typedef HMODULE gotro_gzip_library;
#else
#include <dlfcn.h>
typedef void *gotro_gzip_library;
#endif

// These declarations mirror zlib's stable public z_stream ABI. Loading its
// symbols dynamically avoids requiring zlib headers or a link-time dependency.
typedef unsigned char gotro_z_byte;
typedef unsigned int gotro_z_uint;
typedef unsigned long gotro_z_ulong;
typedef void *gotro_z_voidp;
typedef gotro_z_voidp (*gotro_z_alloc_fn)(gotro_z_voidp, gotro_z_uint, gotro_z_uint);
typedef void (*gotro_z_free_fn)(gotro_z_voidp, gotro_z_voidp);
typedef struct gotro_z_stream_s {
    gotro_z_byte *next_in;
    gotro_z_uint avail_in;
    gotro_z_ulong total_in;
    gotro_z_byte *next_out;
    gotro_z_uint avail_out;
    gotro_z_ulong total_out;
    char *msg;
    struct gotro_z_internal_state *state;
    gotro_z_alloc_fn zalloc;
    gotro_z_free_fn zfree;
    gotro_z_voidp opaque;
    int data_type;
    gotro_z_ulong adler;
    gotro_z_ulong reserved;
} gotro_z_stream;

typedef const char *(*gotro_z_version_fn)(void);
typedef int (*gotro_z_inflate_init2_fn)(gotro_z_stream *, int, const char *, int);
typedef int (*gotro_z_inflate_fn)(gotro_z_stream *, int);
typedef int (*gotro_z_inflate_end_fn)(gotro_z_stream *);

typedef struct {
    gotro_gzip_library library;
    gotro_z_version_fn version;
    gotro_z_inflate_init2_fn inflate_init2;
    gotro_z_inflate_fn inflate;
    gotro_z_inflate_end_fn inflate_end;
} gotro_gzip_api;

static void gotro_gzip_close(gotro_gzip_library library) {
#ifdef _WIN32
    if (library) FreeLibrary(library);
#else
    if (library) dlclose(library);
#endif
}

static gotro_gzip_library gotro_gzip_open_one(const char *name) {
#ifdef _WIN32
    return LoadLibraryA(name);
#else
    return dlopen(name, RTLD_NOW | RTLD_LOCAL);
#endif
}

static void *gotro_gzip_symbol(gotro_gzip_library library, const char *name) {
#ifdef _WIN32
    return (void *)GetProcAddress(library, name);
#else
    return dlsym(library, name);
#endif
}

static int gotro_gzip_load(gotro_gzip_api *api) {
#ifdef _WIN32
    static const char *names[] = {"zlib1.dll", "zlib.dll"};
#elif defined(__APPLE__)
    static const char *names[] = {"libz.1.dylib", "libz.dylib"};
#else
    static const char *names[] = {"libz.so.1", "libz.so"};
#endif
    const size_t name_count = sizeof(names) / sizeof(names[0]);
    for (size_t i = 0; i < name_count && !api->library; ++i) {
        api->library = gotro_gzip_open_one(names[i]);
    }
    if (!api->library) return 0;

    api->version = (gotro_z_version_fn)gotro_gzip_symbol(api->library, "zlibVersion");
    api->inflate_init2 = (gotro_z_inflate_init2_fn)gotro_gzip_symbol(api->library, "inflateInit2_");
    api->inflate = (gotro_z_inflate_fn)gotro_gzip_symbol(api->library, "inflate");
    api->inflate_end = (gotro_z_inflate_end_fn)gotro_gzip_symbol(api->library, "inflateEnd");
    if (!api->version || !api->inflate_init2 || !api->inflate || !api->inflate_end) {
        gotro_gzip_close(api->library);
        api->library = 0;
        return 0;
    }
    return 1;
}

typedef struct {
    const uint8_t *data;
    int64_t len;
} gotro_http_bytes;

int32_t gotro_http_gzip_available(void) {
    gotro_gzip_api api = {0};
    if (!gotro_gzip_load(&api)) return 0;
    gotro_gzip_close(api.library);
    return 1;
}

// Return 1 on success, -2 when decoded output exceeds max_output, and 0 for
// invalid/truncated gzip or an unavailable zlib operation. Concatenated gzip
// members are decoded once each, as with Go's default gzip.Reader multistream.
int32_t gotro_http_gzip_decode(gotro_http_bytes input, int64_t max_output, gs_rref output) {
    const size_t max_input = 16U * 1024U * 1024U;
    if (input.len < 0 || (uint64_t)input.len > max_input || max_output < 0 ||
        (!input.data && input.len != 0)) return 0;

    gotro_gzip_api api = {0};
    if (!gotro_gzip_load(&api)) return 0;

    gotro_z_byte empty_input = 0;
    gotro_z_stream stream = {0};
    if (api.inflate_init2(&stream, 31, api.version(), (int)sizeof(stream)) != 0) {
        gotro_gzip_close(api.library);
        return 0;
    }
    stream.next_in = (gotro_z_byte *)(input.data ? input.data : &empty_input);
    stream.avail_in = (gotro_z_uint)input.len;

    size_t output_size = 0;
    int32_t result = 0;
    int members = 0;
    int stream_initialized = 1;
    for (;;) {
        gotro_z_byte buffer[16384];
        stream.next_out = buffer;
        stream.avail_out = (gotro_z_uint)sizeof(buffer);
        gotro_z_uint input_before = stream.avail_in;
        int status = api.inflate(&stream, 0); // Z_NO_FLUSH
        size_t produced = sizeof(buffer) - stream.avail_out;
        if (produced > (size_t)max_output - output_size) {
            result = -2;
            break;
        }
        if (produced > 0) {
            gs_bld_append(output, buffer, produced);
            output_size += produced;
        }

        if (status == 1) { // Z_STREAM_END
            members++;
            if (stream.avail_in == 0) {
                result = 1;
                break;
            }
            gotro_z_byte *next_input = stream.next_in;
            gotro_z_uint remaining_input = stream.avail_in;
            api.inflate_end(&stream);
            stream_initialized = 0;
            stream = (gotro_z_stream){0};
            if (api.inflate_init2(&stream, 31, api.version(), (int)sizeof(stream)) != 0) break;
            stream_initialized = 1;
            stream.next_in = next_input;
            stream.avail_in = remaining_input;
            continue;
        }
        if (status != 0 || (produced == 0 && stream.avail_in == input_before)) break;
    }

    if (stream_initialized) api.inflate_end(&stream);
    gotro_gzip_close(api.library);
    if (members == 0 && result == 1) return 0;
    return result;
}
