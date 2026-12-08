#define _POSIX_C_SOURCE 200809L

#include <stdint.h>
#include <time.h>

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
