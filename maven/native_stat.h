#ifndef OPENIDEA_MAVEN_NATIVE_STAT_H
#define OPENIDEA_MAVEN_NATIVE_STAT_H
#include <stdint.h>
#ifdef _WIN32
#include <windows.h>
static int64_t openidea_maven_mtime_ns(const char *path) {
    WIN32_FILE_ATTRIBUTE_DATA info;
    if (!GetFileAttributesExA(path, GetFileExInfoStandard, &info)) return 0;
    ULARGE_INTEGER stamp;
    stamp.LowPart = info.ftLastWriteTime.dwLowDateTime;
    stamp.HighPart = info.ftLastWriteTime.dwHighDateTime;
    return ((int64_t)stamp.QuadPart - INT64_C(116444736000000000)) * 100;
}
#else
#include <sys/stat.h>
static int64_t openidea_maven_mtime_ns(const char *path) {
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
