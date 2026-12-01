#ifndef OPENIDEA_TOMCAT_NATIVE_STAT_H
#define OPENIDEA_TOMCAT_NATIVE_STAT_H
#include <stdint.h>
#ifdef _WIN32
#include <windows.h>
#include <stdlib.h>
static int64_t openidea_tomcat_mtime_ns(const char *path) {
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) return 0;
    wchar_t *wide = (wchar_t *)calloc((size_t)count, sizeof(wchar_t));
    if (!wide) return 0;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) { free(wide); return 0; }
    HANDLE file = CreateFileW(wide, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
    free(wide);
    if (file == INVALID_HANDLE_VALUE) return 0;
    BY_HANDLE_FILE_INFORMATION info;
    BOOL ok = GetFileInformationByHandle(file, &info);
    CloseHandle(file);
    if (!ok) return 0;
    ULARGE_INTEGER stamp;
    stamp.LowPart = info.ftLastWriteTime.dwLowDateTime;
    stamp.HighPart = info.ftLastWriteTime.dwHighDateTime;
    return ((int64_t)stamp.QuadPart - INT64_C(116444736000000000)) * 100;
}
#else
#include <sys/stat.h>
static int64_t openidea_tomcat_mtime_ns(const char *path) {
    struct stat info;
    if (stat(path, &info) != 0) return 0;
#if defined(__APPLE__)
    return (int64_t)info.st_mtimespec.tv_sec * INT64_C(1000000000) + info.st_mtimespec.tv_nsec;
#elif defined(__linux__) || defined(__FreeBSD__)
    return (int64_t)info.st_mtim.tv_sec * INT64_C(1000000000) + info.st_mtim.tv_nsec;
#else
    return (int64_t)info.st_mtime * INT64_C(1000000000);
#endif
}
#endif
#endif
