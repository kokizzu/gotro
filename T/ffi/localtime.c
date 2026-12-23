#define _POSIX_C_SOURCE 200809L

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#ifndef _WIN32
static int is_tzif_file(const char *path) {
    FILE *file = fopen(path, "rb");
    if (!file) return 0;
    unsigned char signature[4];
    const size_t read = fread(signature, 1, sizeof(signature), file);
    fclose(file);
    return read == sizeof(signature) && memcmp(signature, "TZif", sizeof(signature)) == 0;
}

static int valid_go_zone_name(const char *name) {
    if (!name || !*name || *name == '/') return 0;
    const char *segment = name;
    for (const char *cursor = name;; cursor++) {
        if (*cursor == '\\') return 0;
        if (*cursor == '/' || *cursor == '\0') {
            const size_t length = (size_t)(cursor - segment);
            if (length == 0 || (length == 1 && segment[0] == '.')
                || (length == 2 && segment[0] == '.' && segment[1] == '.')) {
                return 0;
            }
            if (*cursor == '\0') return 1;
            segment = cursor + 1;
        }
    }
}

static int go_zone_file_exists(const char *name) {
    if (*name == '/') return is_tzif_file(name);
    if (!valid_go_zone_name(name)) return 0;
    static const char *const roots[] = {
        "/usr/share/zoneinfo",
        "/usr/share/lib/zoneinfo",
        "/usr/lib/locale/TZ",
        "/etc/zoneinfo",
    };
    for (size_t i = 0; i < sizeof(roots) / sizeof(roots[0]); i++) {
        char path[4096];
        const int length = snprintf(path, sizeof(path), "%s/%s", roots[i], name);
        if (length >= 0 && (size_t)length < sizeof(path) && is_tzif_file(path)) return 1;
    }
    return 0;
}

static int go_local_uses_utc_fallback(void) {
    const char *tz = getenv("TZ");
    if (!tz) return 0;
    if (*tz == ':') tz++;
    if (!*tz || strcmp(tz, "UTC") == 0) return 1;

    int has_posix_syntax = 0;
    for (const char *cursor = tz; *cursor; cursor++) {
        if ((*cursor >= '0' && *cursor <= '9') || *cursor == ',' || *cursor == '<' || *cursor == '>') {
            has_posix_syntax = 1;
            break;
        }
    }
    return has_posix_syntax && !go_zone_file_exists(tz);
}
#endif

static int64_t days_from_civil(int64_t year, int64_t month, int64_t day) {
    year -= month <= 2;
    const int64_t era = (year >= 0 ? year : year - 399) / 400;
    const int64_t year_of_era = year - era * 400;
    const int64_t adjusted_month = month + (month > 2 ? -3 : 9);
    const int64_t day_of_year = (153 * adjusted_month + 2) / 5 + day - 1;
    const int64_t day_of_era = year_of_era * 365 + year_of_era / 4 - year_of_era / 100 + day_of_year;
    return era * 146097 + day_of_era;
}

int32_t gotro_t_local_offset(int64_t unix_seconds, int64_t *utc_offset_seconds) {
    if (!utc_offset_seconds) return 0;

#ifndef _WIN32
    if (go_local_uses_utc_fallback()) {
        *utc_offset_seconds = 0;
        return 1;
    }
#endif

    const time_t timestamp = (time_t)unix_seconds;
    if ((int64_t)timestamp != unix_seconds) return 0;

    struct tm local_time;
    struct tm utc_time;
#ifdef _WIN32
    if (localtime_s(&local_time, &timestamp) != 0 || gmtime_s(&utc_time, &timestamp) != 0) return 0;
#else
    if (!localtime_r(&timestamp, &local_time) || !gmtime_r(&timestamp, &utc_time)) return 0;
#endif

    const int64_t local_days = days_from_civil((int64_t)local_time.tm_year + 1900, local_time.tm_mon + 1, local_time.tm_mday);
    const int64_t utc_days = days_from_civil((int64_t)utc_time.tm_year + 1900, utc_time.tm_mon + 1, utc_time.tm_mday);
    *utc_offset_seconds = (local_days - utc_days) * 86400
        + (int64_t)(local_time.tm_hour - utc_time.tm_hour) * 3600
        + (int64_t)(local_time.tm_min - utc_time.tm_min) * 60
        + (int64_t)(local_time.tm_sec - utc_time.tm_sec);
    return 1;
}
