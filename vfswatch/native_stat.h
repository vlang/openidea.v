#ifndef OPENIDEA_VFS_NATIVE_STAT_H
#define OPENIDEA_VFS_NATIVE_STAT_H
#include <stdint.h>
#include <stdlib.h>
#ifdef _WIN32
#include <windows.h>
static int64_t openidea_vfs_mtime_ns(const char *path) {
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!n) return 0;
    WCHAR *wide = (WCHAR *)malloc((size_t)n * sizeof(WCHAR));
    if (!wide) return 0;
    MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, n);
    WIN32_FILE_ATTRIBUTE_DATA data;
    int ok = GetFileAttributesExW(wide, GetFileExInfoStandard, &data);
    free(wide);
    if (!ok) return 0;
    ULARGE_INTEGER stamp;
    stamp.LowPart = data.ftLastWriteTime.dwLowDateTime;
    stamp.HighPart = data.ftLastWriteTime.dwHighDateTime;
    return ((int64_t)stamp.QuadPart - INT64_C(116444736000000000)) * 100;
}
#else
#include <sys/stat.h>
static int64_t openidea_vfs_mtime_ns(const char *path) {
    struct stat data;
    if (lstat(path, &data) != 0) return 0;
#if defined(__APPLE__)
    return (int64_t)data.st_mtimespec.tv_sec * INT64_C(1000000000) + data.st_mtimespec.tv_nsec;
#else
    return (int64_t)data.st_mtim.tv_sec * INT64_C(1000000000) + data.st_mtim.tv_nsec;
#endif
}
#endif
#endif
