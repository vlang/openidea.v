#ifndef OPENIDEA_CHILDPROCESS_WINDOWS_NATIVE_H
#define OPENIDEA_CHILDPROCESS_WINDOWS_NATIVE_H

#include <windows.h>
#include <tlhelp32.h>
#include <wchar.h>

/* Pass the tool the single PID of the launch. Use the system executable and
 * terminate its stdout and stderr at NUL, including for a tree with many pids. */
static void openidea_taskkill(DWORD pid) {
    wchar_t program[MAX_PATH];
    UINT length = GetSystemDirectoryW(program, MAX_PATH);
    const wchar_t suffix[] = L"\\taskkill.exe";
    if (!length || length >= MAX_PATH - sizeof(suffix) / sizeof(wchar_t)) return;
    memcpy(program + length, suffix, sizeof(suffix));

    wchar_t args[MAX_PATH + 40];
    if (swprintf(args, sizeof(args) / sizeof(wchar_t), L"\"%ls\" /T /F /PID %lu",
                 program, (unsigned long)pid) < 0) return;
    SECURITY_ATTRIBUTES attributes = {sizeof(attributes), NULL, TRUE};
    HANDLE null_file = CreateFileW(L"NUL", GENERIC_READ | GENERIC_WRITE,
        FILE_SHARE_READ | FILE_SHARE_WRITE, &attributes, OPEN_EXISTING, 0, NULL);
    if (null_file == INVALID_HANDLE_VALUE) return;

    STARTUPINFOW startup = {0};
    startup.cb = sizeof(startup);
    startup.dwFlags = STARTF_USESTDHANDLES;
    startup.hStdInput = startup.hStdOutput = startup.hStdError = null_file;
    PROCESS_INFORMATION process = {0};
    BOOL started = CreateProcessW(program, args, NULL, NULL, TRUE,
        CREATE_NO_WINDOW, NULL, NULL, &startup, &process);
    CloseHandle(null_file);
    if (started) {
        CloseHandle(process.hThread);
        WaitForSingleObject(process.hProcess, INFINITE);
        CloseHandle(process.hProcess);
    }
}

static int openidea_exit_code(HANDLE process, unsigned int *code) {
    DWORD value = 0;
    BOOL result = GetExitCodeProcess(process, &value);
    *code = value;
    return result;
}

static void openidea_close_handle(HANDLE handle) {
    CloseHandle(handle);
}

static DWORD openidea_wait_handle(HANDLE process, DWORD timeout) {
    return WaitForSingleObject(process, timeout);
}

static void openidea_terminate_handle(HANDLE process) {
    TerminateProcess(process, 1);
}

static BOOL openidea_limit_job(HANDLE job) {
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits = {0};
    limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    return SetInformationJobObject(job, JobObjectExtendedLimitInformation, &limits, sizeof(limits));
}

static BOOL openidea_job_is_running(HANDLE job) {
    JOBOBJECT_BASIC_PROCESS_ID_LIST list = {0};
    if (!QueryInformationJobObject(job, JobObjectBasicProcessIdList, &list, sizeof(list), NULL)) {
        return GetLastError() == ERROR_MORE_DATA;
    }
    return list.NumberOfProcessIdsInList > 0;
}

static int openidea_local_absolute_path(const wchar_t *dir) {
    /* UNC paths (plain or verbatim) and relative/drive-relative paths are kept. */
    if (wcsncmp(dir, L"\\\\?\\", 4) == 0) dir += 4;
    wchar_t drive = dir[0];
    return ((drive >= L'A' && drive <= L'Z') || (drive >= L'a' && drive <= L'z'))
        && dir[1] == L':' && (dir[2] == L'\\' || dir[2] == L'/');
}

static int openidea_keep_path_entry(const wchar_t *dir) {
    if (!openidea_local_absolute_path(dir)) return 1;
    WIN32_FIND_DATAW entry;
    HANDLE search = FindFirstFileW(dir, &entry);
    if (search != INVALID_HANDLE_VALUE) {
        FindClose(search);
        return 1;
    }
    DWORD code = GetLastError();
    if (code == ERROR_FILE_NOT_FOUND || code == ERROR_PATH_NOT_FOUND || code == ERROR_DIRECTORY) {
        /* FindFirstFileW does not enumerate a volume root or a trailing separator. */
        return GetFileAttributesW(dir) != INVALID_FILE_ATTRIBUTES;
    }
    return 1;
}

#endif
