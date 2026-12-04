#ifndef OPENIDEA_JAVASDK_METADATA_H
#define OPENIDEA_JAVASDK_METADATA_H
/* Platform timestamp precision missing from V os.Stat. No policy is in C. */
#ifdef _WIN32
#include <windows.h>
static long long openidea_java_mtime_nsec(const char *path) {
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!n) return -1;
    WCHAR *wide = (WCHAR *)malloc(n * sizeof(WCHAR));
    if (!wide) return -1;
    MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, n);
    HANDLE file = CreateFileW(wide, FILE_READ_ATTRIBUTES,
        FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL,
        OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
    free(wide);
    if (file == INVALID_HANDLE_VALUE) return -1;
    FILETIME modified;
    int ok = GetFileTime(file, NULL, NULL, &modified);
    CloseHandle(file);
    if (!ok) return -1;
    ULARGE_INTEGER ticks; ticks.LowPart = modified.dwLowDateTime; ticks.HighPart = modified.dwHighDateTime;
    return (long long)(ticks.QuadPart % 10000000ULL) * 100;
}
#else
#include <sys/stat.h>
static long long openidea_java_mtime_nsec(const char *path) {
    struct stat result;
    if (stat(path, &result)) return -1;
#ifdef __APPLE__
    return result.st_mtimespec.tv_nsec;
#else
    return result.st_mtim.tv_nsec;
#endif
}
#endif
#endif
