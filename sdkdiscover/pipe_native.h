#ifndef OPENIDEA_SDK_DISCOVERY_PIPE_NATIVE_H
#define OPENIDEA_SDK_DISCOVERY_PIPE_NATIVE_H
/* os.Process.is_pending answers whether data is available, not whether a pipe
 * has reached EOF. Keep the distinction at this narrow OS resource boundary. */
#ifdef _WIN32
#include <windows.h>
static int openidea_sdk_pipe_closed_handle(void *handle) {
    if (!handle || handle == INVALID_HANDLE_VALUE) return 1;
    DWORD available = 0;
    if (PeekNamedPipe(handle, NULL, 0, NULL, &available, NULL)) return 0;
    DWORD error = GetLastError();
    return error == ERROR_BROKEN_PIPE || error == ERROR_PIPE_NOT_CONNECTED || error == ERROR_INVALID_HANDLE;
}
#else
#include <poll.h>
#include <sys/ioctl.h>
static int openidea_sdk_pipe_closed_fd(int fd) {
    if (fd < 0) return 1;
    struct pollfd state = {fd, POLLIN, 0};
    if (poll(&state, 1, 0) <= 0) return 0;
    if (state.revents & POLLNVAL) return 1;
    if (!(state.revents & (POLLHUP | POLLERR))) return 0;
    /* Check bytes after observing hangup, so a final write between the V
     * readiness check and this call is drained before closing the stream. */
    int available = 0;
    return ioctl(fd, FIONREAD, &available) == 0 && available == 0;
}
#endif
#endif
