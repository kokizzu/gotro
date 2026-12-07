#define _POSIX_C_SOURCE 200809L

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#else
#include <sys/stat.h>
#endif

typedef struct {
    const uint8_t *data;
    int64_t len;
} gotro_z_bytes;

int32_t gotro_z_file_mtime_ns(gotro_z_bytes path, int64_t *modified_ns) {
    if (!path.data || path.len < 2 || path.len > INT32_MAX || path.data[path.len - 1] != 0) return 0;
    if (memchr(path.data, 0, (size_t)path.len - 1) != NULL) return 0;

#ifdef _WIN32
    int path_len = (int)path.len - 1;
    int wide_len = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)path.data, path_len, NULL, 0);
    if (wide_len <= 0) return 0;
    wchar_t *wide_name = (wchar_t *)malloc(((size_t)wide_len + 1) * sizeof(wchar_t));
    if (!wide_name) return 0;
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)path.data, path_len, wide_name, wide_len) != wide_len) {
        free(wide_name);
        return 0;
    }
    wide_name[wide_len] = L'\0';
    WIN32_FILE_ATTRIBUTE_DATA info;
    int ok = GetFileAttributesExW(wide_name, GetFileExInfoStandard, &info) != 0;
    if (ok) {
        ULARGE_INTEGER ticks;
        ticks.HighPart = info.ftLastWriteTime.dwHighDateTime;
        ticks.LowPart = info.ftLastWriteTime.dwLowDateTime;
        const uint64_t unix_epoch_ticks = UINT64_C(116444736000000000);
        if (ticks.QuadPart >= unix_epoch_ticks) {
            *modified_ns = (int64_t)(ticks.QuadPart - unix_epoch_ticks) * 100;
        } else {
            *modified_ns = -(int64_t)(unix_epoch_ticks - ticks.QuadPart) * 100;
        }
    }
    free(wide_name);
    return ok;
#else
    struct stat info;
    int ok = stat((const char *)path.data, &info) == 0;
    if (!ok) return 0;
#if defined(__APPLE__)
    *modified_ns = (int64_t)info.st_mtimespec.tv_sec * INT64_C(1000000000) + info.st_mtimespec.tv_nsec;
#elif defined(_POSIX_C_SOURCE)
    *modified_ns = (int64_t)info.st_mtim.tv_sec * INT64_C(1000000000) + info.st_mtim.tv_nsec;
#else
    *modified_ns = (int64_t)info.st_mtime * INT64_C(1000000000);
#endif
    return 1;
#endif
}
