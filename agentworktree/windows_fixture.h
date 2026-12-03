#ifndef OPENIDEA_AGENTWORKTREE_WINDOWS_FIXTURE_H
#define OPENIDEA_AGENTWORKTREE_WINDOWS_FIXTURE_H
#ifdef _WIN32
static uint64_t openidea_agent_lock_file(const char *path) {
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) return 0;
    wchar_t *wide = (wchar_t *)malloc((size_t)count * sizeof(wchar_t));
    if (!wide) return 0;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) { free(wide); return 0; }
    HANDLE handle = CreateFileW(wide, GENERIC_READ, 0, NULL, OPEN_EXISTING, 0, NULL);
    free(wide);
    return handle == INVALID_HANDLE_VALUE ? 0 : (uint64_t)(uintptr_t)handle;
}
static void openidea_agent_unlock_file(uint64_t handle) { if (handle) CloseHandle((HANDLE)(uintptr_t)handle); }
static int openidea_agent_locked_remove_error(const char *path) {
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) return -1;
    wchar_t *wide = (wchar_t *)malloc((size_t)count * sizeof(wchar_t));
    if (!wide) return -1;
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) { free(wide); return -1; }
    int okay = DeleteFileW(wide);
    int error = okay ? 0 : (int)GetLastError();
    free(wide);
    return error;
}
#endif
#endif
