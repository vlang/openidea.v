#ifndef OPENIDEA_AGENTWORKTREE_NATIVE_STAT_H
#define OPENIDEA_AGENTWORKTREE_NATIVE_STAT_H
#include <stdint.h>
#include <stdlib.h>
#include <errno.h>
#include <string.h>
#ifndef _WIN32
#include <unistd.h>
#endif
static int openidea_agent_canonical(const char *path, char *output, int capacity) {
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
typedef struct { int present; uint32_t attributes, reparse_tag; } OpenideaAgentFileTag;
static OpenideaAgentFileTag openidea_agent_file_tag(const char *path) {
    OpenideaAgentFileTag result = {0, 0, 0};
#ifdef _WIN32
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) return result;
    wchar_t *wide = (wchar_t *)malloc((size_t)count * sizeof(wchar_t));
    if (!wide) return result;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) { free(wide); return result; }
    HANDLE handle = CreateFileW(wide, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS, NULL);
    free(wide);
    if (handle == INVALID_HANDLE_VALUE) return result;
    /* The pinned V Windows TCC import library does not export this function. */
    typedef BOOL (WINAPI *OpenideaAgentGetFileInfoEx)(HANDLE, int, void *, DWORD);
    OpenideaAgentGetFileInfoEx get_info = (OpenideaAgentGetFileInfoEx)GetProcAddress(GetModuleHandleW(L"kernel32.dll"), "GetFileInformationByHandleEx");
    struct { DWORD FileAttributes, ReparseTag; } info;
    int okay = get_info && get_info(handle, 9 /* FileAttributeTagInfo */, &info, sizeof(info));
    CloseHandle(handle);
    if (!okay) return result;
    result.present = 1;
    result.attributes = info.FileAttributes;
    result.reparse_tag = info.ReparseTag;
#endif
    return result;
}
typedef struct { int present; uint64_t length, modified_low, modified_high; } OpenideaAgentStamp;
static OpenideaAgentStamp openidea_agent_stamp(const char *path) {
    OpenideaAgentStamp result = {0, 0, 0, 0};
    uint64_t seconds, nanos;
#ifdef _WIN32
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) return result;
    wchar_t *wide = (wchar_t *)malloc((size_t)count * sizeof(wchar_t));
    if (!wide) return result;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) { free(wide); return result; }
    HANDLE handle = CreateFileW(wide, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL);
    free(wide);
    if (handle == INVALID_HANDLE_VALUE) return result;
    BY_HANDLE_FILE_INFORMATION info;
    int okay = GetFileInformationByHandle(handle, &info);
    CloseHandle(handle);
    if (!okay) return result;
    uint64_t ticks = ((uint64_t)info.ftLastWriteTime.dwHighDateTime << 32) | info.ftLastWriteTime.dwLowDateTime;
    if (ticks < UINT64_C(116444736000000000)) return result;
    ticks -= UINT64_C(116444736000000000);
    seconds = ticks / UINT64_C(10000000);
    nanos = (ticks % UINT64_C(10000000)) * UINT64_C(100);
    result.length = ((uint64_t)info.nFileSizeHigh << 32) | info.nFileSizeLow;
#else
    struct stat info;
    if (stat(path, &info) != 0 || info.st_mtime < 0) return result;
    seconds = (uint64_t)info.st_mtime;
#if defined(__APPLE__)
    nanos = (uint64_t)info.st_mtimespec.tv_nsec;
#else
    nanos = (uint64_t)info.st_mtim.tv_nsec;
#endif
    result.length = (uint64_t)info.st_size;
#endif
    uint64_t low_product = (seconds & UINT64_C(0xffffffff)) * UINT64_C(1000000000);
    uint64_t high_product = (seconds >> 32) * UINT64_C(1000000000);
    uint64_t combined = low_product + (high_product << 32);
    uint64_t high = (high_product >> 32) + (combined < low_product);
    uint64_t low = combined + nanos;
    result.modified_low = low;
    result.modified_high = high + (low < combined);
    result.present = 1;
    return result;
}
#endif
