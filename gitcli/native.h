#ifndef OPENIDEA_GITCLI_NATIVE_H
#define OPENIDEA_GITCLI_NATIVE_H

#include <stdint.h>
#include <string.h>

#ifndef _WIN32
#include <errno.h>
#include <poll.h>
#include <sys/stat.h>
#include <unistd.h>

static int openidea_git_read_fd(int fd, unsigned char *data, int cap) {
    if (fd < 0) return -2;
    struct pollfd pipe = {fd, POLLIN, 0};
    int ready;
    do { ready = poll(&pipe, 1, 0); } while (ready < 0 && errno == EINTR);
    if (ready < 0 || (pipe.revents & POLLNVAL)) return -2;
    if (!ready) return 0;
    ssize_t count;
    do { count = read(fd, data, (size_t)cap); } while (count < 0 && errno == EINTR);
    if (count < 0) return errno == EAGAIN || errno == EWOULDBLOCK ? 0 : -2;
    return count ? (int)count : -1;
}

static int openidea_git_stamp(const void *path, uint64_t *size, uint64_t *modified) {
    struct stat info;
    if (stat(path, &info) != 0) return 0;
    *size = (uint64_t)info.st_size;
#if defined(__APPLE__) || defined(__NetBSD__)
    *modified = (uint64_t)info.st_mtimespec.tv_sec * 1000000000 + info.st_mtimespec.tv_nsec;
#else
    *modified = (uint64_t)info.st_mtim.tv_sec * 1000000000 + info.st_mtim.tv_nsec;
#endif
    return 1;
}
#else
#include <windows.h>
#include <wchar.h>

static int openidea_git_stamp(const void *path, uint64_t *size, uint64_t *modified) {
    WIN32_FILE_ATTRIBUTE_DATA info;
    if (!GetFileAttributesExW(path, GetFileExInfoStandard, &info)) return 0;
    *size = (uint64_t)info.nFileSizeHigh << 32 | info.nFileSizeLow;
    *modified = (uint64_t)info.ftLastWriteTime.dwHighDateTime << 32 | info.ftLastWriteTime.dwLowDateTime;
    return 1;
}

typedef struct OpenideaGitProcess {
    HANDLE process;
    HANDLE out;
    HANDLE err;
} OpenideaGitProcess;

static unsigned int openidea_git_start(
    const wchar_t *exe, wchar_t *command, wchar_t *environment, const wchar_t *cwd,
    const wchar_t *input, OpenideaGitProcess *result, unsigned int *pid
) {
    SECURITY_ATTRIBUTES security = {sizeof(security), NULL, TRUE};
    STARTUPINFOEXW si = {0};
    PROCESS_INFORMATION pi = {0};
    si.StartupInfo.cb = sizeof(si);
    si.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
    HANDLE in = INVALID_HANDLE_VALUE, out_read = NULL, out_write = NULL;
    HANDLE err_read = NULL, err_write = NULL;
    HANDLE handles[3];
    SIZE_T size = 0;
    BOOL attributes_ready = FALSE;
    unsigned int error = 0;

    in = CreateFileW(input, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        &security, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    if (in == INVALID_HANDLE_VALUE) goto failure;
    if (!CreatePipe(&out_read, &out_write, &security, 0)) goto failure;
    if (!CreatePipe(&err_read, &err_write, &security, 0)) goto failure;
    if (!SetHandleInformation(out_read, HANDLE_FLAG_INHERIT, 0) ||
        !SetHandleInformation(err_read, HANDLE_FLAG_INHERIT, 0)) goto failure;
    si.StartupInfo.hStdInput = handles[0] = in;
    si.StartupInfo.hStdOutput = handles[1] = out_write;
    si.StartupInfo.hStdError = handles[2] = err_write;
    InitializeProcThreadAttributeList(NULL, 1, 0, &size);
    si.lpAttributeList = HeapAlloc(GetProcessHeap(), 0, size);
    if (!si.lpAttributeList) {
        error = ERROR_OUTOFMEMORY;
        goto done;
    }
    if (!InitializeProcThreadAttributeList(si.lpAttributeList, 1, 0, &size)) goto failure;
    attributes_ready = TRUE;
    if (!UpdateProcThreadAttribute(si.lpAttributeList, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST,
            handles, sizeof(handles), NULL, NULL)) goto failure;
    if (!CreateProcessW(exe, command, NULL, NULL, TRUE,
            EXTENDED_STARTUPINFO_PRESENT | CREATE_NO_WINDOW | CREATE_UNICODE_ENVIRONMENT,
            environment, cwd, &si.StartupInfo, &pi)) goto failure;
    CloseHandle(pi.hThread);
    result->process = pi.hProcess;
    result->out = out_read;
    result->err = err_read;
    *pid = pi.dwProcessId;
    goto done;

failure:
    error = GetLastError();
    if (!error) error = ERROR_INVALID_FUNCTION;
done:
    if (attributes_ready) DeleteProcThreadAttributeList(si.lpAttributeList);
    if (si.lpAttributeList) HeapFree(GetProcessHeap(), 0, si.lpAttributeList);
    if (in != INVALID_HANDLE_VALUE) CloseHandle(in);
    if (out_write) CloseHandle(out_write);
    if (err_write) CloseHandle(err_write);
    if (error && out_read) CloseHandle(out_read);
    if (error && err_read) CloseHandle(err_read);
    return error;
}

static int openidea_git_read_pipe(const OpenideaGitProcess *process, int is_err, unsigned char *data, int cap) {
    HANDLE pipe = is_err ? process->err : process->out;
    DWORD available, read = 0;
    if (!PeekNamedPipe(pipe, NULL, 0, NULL, &available, NULL))
        return GetLastError() == ERROR_BROKEN_PIPE ? -1 : -2;
    if (!available) return 0;
    if (!ReadFile(pipe, data, available < (DWORD)cap ? available : (DWORD)cap, &read, NULL))
        return GetLastError() == ERROR_BROKEN_PIPE ? -1 : -2;
    return read ? (int)read : -1;
}

static int openidea_git_running(const OpenideaGitProcess *process) {
    return WaitForSingleObject(process->process, 0) == WAIT_TIMEOUT;
}

static int openidea_git_wait(const OpenideaGitProcess *process, int *status) {
    DWORD exit_code;
    if (WaitForSingleObject(process->process, INFINITE) != WAIT_OBJECT_0 ||
        !GetExitCodeProcess(process->process, &exit_code)) return 0;
    *status = (int32_t)exit_code;
    return 1;
}

static void openidea_git_terminate(const OpenideaGitProcess *process) {
    TerminateProcess(process->process, 1);
    WaitForSingleObject(process->process, INFINITE);
}

static void openidea_git_close(OpenideaGitProcess *process) {
    if (process->out) CloseHandle(process->out);
    if (process->err) CloseHandle(process->err);
    if (process->process) CloseHandle(process->process);
    memset(process, 0, sizeof(*process));
}

static unsigned int openidea_git_cmd_path(wchar_t *path, unsigned int cap) {
    UINT length = GetSystemDirectoryW(path, cap);
    const wchar_t suffix[] = L"\\cmd.exe";
    size_t count = sizeof(suffix) / sizeof(*suffix);
    if (!length || length >= cap || count > cap - length) return 0;
    memcpy(path + length, suffix, sizeof(suffix));
    return length + (unsigned int)count - 1;
}
#endif
#endif
