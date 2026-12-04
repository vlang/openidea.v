#ifndef OPENIDEA_AGENTHOST_PATHS_H
#define OPENIDEA_AGENTHOST_PATHS_H
#include <stdlib.h>
#include <errno.h>
#include <string.h>
#ifdef _WIN32
#include <windows.h>
#endif
static int openidea_agenthost_canonical(const char *path, char *output, int capacity) {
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
