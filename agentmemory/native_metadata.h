#ifndef OPENIDEA_MEMORY_METADATA_H
#define OPENIDEA_MEMORY_METADATA_H
#include <stdint.h>
#include <stdlib.h>
#include <errno.h>
#include <string.h>
#ifndef _WIN32
#include <unistd.h>
#endif
static double openidea_memory_modified_ms(const char *path) {
#ifdef _WIN32
    int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!size) return -1;
    wchar_t *wide = (wchar_t *)malloc((size_t)size * sizeof(wchar_t));
    if (!wide) return -1;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, size)) { free(wide); return -1; }
    HANDLE file = CreateFileW(wide, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
    free(wide);
    if (file == INVALID_HANDLE_VALUE) return -1;
    BY_HANDLE_FILE_INFORMATION info;
    int valid = GetFileInformationByHandle(file, &info);
    CloseHandle(file);
    if (!valid) return -1;
    uint64_t ticks = ((uint64_t)info.ftLastWriteTime.dwHighDateTime << 32) | info.ftLastWriteTime.dwLowDateTime;
    if (ticks < UINT64_C(116444736000000000)) return -1;
    return (double)((ticks - UINT64_C(116444736000000000)) / UINT64_C(10000));
#else
    struct stat info;
    if (stat(path, &info) != 0 || info.st_mtime < 0) return -1;
#if defined(__APPLE__)
    long nanos = info.st_mtimespec.tv_nsec;
#else
    long nanos = info.st_mtim.tv_nsec;
#endif
    return (double)((uint64_t)info.st_mtime * UINT64_C(1000) + (uint64_t)nanos / UINT64_C(1000000));
#endif
}
static int openidea_memory_remove_file(const char *path) {
#ifdef _WIN32
    int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!size) return EINVAL;
    wchar_t *wide = (wchar_t *)malloc((size_t)size * sizeof(wchar_t));
    if (!wide) return ENOMEM;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, size)) { free(wide); return EINVAL; }
    int ok = DeleteFileW(wide);
    DWORD result = ok ? 0 : GetLastError();
    free(wide);
    if (ok) return 0;
    if (result == ERROR_FILE_NOT_FOUND || result == ERROR_PATH_NOT_FOUND) return ENOENT;
    if (result == ERROR_DIRECTORY) return ENOTDIR;
    if (result == ERROR_ACCESS_DENIED) return EACCES;
    return EIO;
#else
    return unlink(path) == 0 ? 0 : errno;
#endif
}
static int openidea_memory_canonical(const char *path, char *output, int capacity) {
#ifdef _WIN32
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) return -EINVAL;
    wchar_t *wide = (wchar_t *)malloc((size_t)count * sizeof(wchar_t));
    if (!wide) return -ENOMEM;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) { free(wide); return -EINVAL; }
    HANDLE handle = CreateFileW(wide, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
    free(wide);
    if (handle == INVALID_HANDLE_VALUE) return -ENOENT;
    DWORD needed = GetFinalPathNameByHandleW(handle, NULL, 0, 0);
    if (!needed) { CloseHandle(handle); return -EACCES; }
    wchar_t *resolved = (wchar_t *)malloc(((size_t)needed + 1) * sizeof(wchar_t));
    if (!resolved) { CloseHandle(handle); return -ENOMEM; }
    DWORD written = GetFinalPathNameByHandleW(handle, resolved, needed + 1, 0);
    CloseHandle(handle);
    if (!written || written > needed) { free(resolved); return -EACCES; }
    int result = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, resolved, -1, output, capacity, NULL, NULL);
    DWORD conversion_error = result ? 0 : GetLastError();
    free(resolved);
    if (!result) return conversion_error == ERROR_NO_UNICODE_TRANSLATION ? -EINVAL : -ENAMETOOLONG;
    /* Keep the exact final path. V applies dunce 1.0.5's safe simplification. */
    return result - 1;
#else
    char *resolved = realpath(path, NULL);
    if (!resolved) return -errno;
    size_t length = strlen(resolved);
    if (length >= (size_t)capacity) { free(resolved); return -ENAMETOOLONG; }
    memcpy(output, resolved, length + 1);
    free(resolved);
    return (int)length;
#endif
}
#endif
