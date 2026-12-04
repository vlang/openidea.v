#ifndef OPENIDEA_WORKSPACE_NATIVE_H
#define OPENIDEA_WORKSPACE_NATIVE_H
/* Reuse the already reviewed miniz resource adapter; policy stays in V. */
#include "../javasdk/zip_native.h"
#include <fcntl.h>

static int openidea_workspace_temp_write(const char *path, const void *data, size_t length,
                                        int mode, int synchronize, int *created) {
    *created = 0;
#ifdef _WIN32
    FILE *file = openidea_javasdk_fopen(path, L"wbx", "wbx");
#else
    int fd = open(path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, (mode_t)mode);
    if (fd < 0) return errno;
    *created = 1;
    FILE *file = fdopen(fd, "wb");
    if (!file) { int e = errno; close(fd); return e; }
#endif
    if (!file) return errno;
    *created = 1;
    if (length && fwrite(data, 1, length, file) != length) {
        int error = errno ? errno : EIO;
        fclose(file); return error;
    }
    if (synchronize) {
        if (fflush(file) != 0) { int e = errno; fclose(file); return e; }
#ifdef _WIN32
        int synced = _commit(_fileno(file));
#else
        int synced = fsync(fileno(file));
#endif
        if (synced != 0 && errno != EINVAL
#ifndef _WIN32
            && errno != ENOTTY
#endif
        ) { int e = errno; fclose(file); return e; }
    }
    return fclose(file) == 0 ? 0 : errno;
}

static int openidea_workspace_publish(const char *source, const char *target, int no_clobber) {
#ifdef _WIN32
    int source_count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, source, -1, NULL, 0);
    int target_count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, target, -1, NULL, 0);
    if (!source_count || !target_count) return -EINVAL;
    wchar_t *ws = (wchar_t *)malloc(source_count * sizeof(wchar_t));
    wchar_t *wt = (wchar_t *)malloc(target_count * sizeof(wchar_t));
    if (!ws || !wt) { free(ws); free(wt); return -ENOMEM; }
    MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, source, -1, ws, source_count);
    MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, target, -1, wt, target_count);
    int success = no_clobber ? CreateHardLinkW(wt, ws, NULL) : MoveFileExW(ws, wt, MOVEFILE_REPLACE_EXISTING);
    DWORD error = GetLastError(); free(ws); free(wt);
    if (success) return 0;
    if (no_clobber && (error == ERROR_ALREADY_EXISTS || error == ERROR_FILE_EXISTS)) return 1;
    return -(int)error;
#else
    int status = no_clobber ? link(source, target) : rename(source, target);
    if (status == 0) return 0;
    if (no_clobber && errno == EEXIST) return 1;
    return -errno;
#endif
}

static int openidea_workspace_exists(const char *path) {
#ifdef _WIN32
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) return -EINVAL;
    wchar_t *wide = (wchar_t *)malloc(count * sizeof(wchar_t));
    if (!wide) return -ENOMEM;
    MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count);
    DWORD attrs = GetFileAttributesW(wide);
    DWORD error = GetLastError(); free(wide);
    if (attrs != INVALID_FILE_ATTRIBUTES) return 1;
    return error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND ? 0 : -EACCES;
#else
    struct stat info;
    if (lstat(path, &info) == 0) return 1;
    return errno == ENOENT ? 0 : -errno;
#endif
}

static int64_t openidea_workspace_zip_prefix(OpenideaJavasdkZip *zip, uint32_t index,
                                              void *output, uint64_t capacity, int require_eof) {
    mz_zip_archive_file_stat info;
    if (!mz_zip_reader_file_stat(&zip->archive, index, &info)) return -1;
    mz_zip_reader_extract_iter_state *reader = mz_zip_reader_extract_iter_new(&zip->archive, index, 0);
    if (!reader) return -1;
    size_t done = 0;
    while (done < capacity) {
        size_t read = mz_zip_reader_extract_iter_read(reader, (char *)output + done, (size_t)capacity - done);
        if (read == 0) break;
        done += read;
    }
    /* A limited Rust Take reader deliberately does not read/validate bytes
       beyond its bound. Full reads still require successful EOF/CRC. */
    if (require_eof) {
        unsigned char sentinel;
        (void)mz_zip_reader_extract_iter_read(reader, &sentinel, 1);
    }
    int ok = mz_zip_reader_extract_iter_free(reader);
    if (require_eof && !ok) return -1;
    if (done != (info.m_uncomp_size < capacity ? info.m_uncomp_size : capacity)) return -1;
    return (int64_t)done;
}
#endif
