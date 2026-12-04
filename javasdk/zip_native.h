#ifndef OPENIDEA_JAVASDK_ZIP_NATIVE_H
#define OPENIDEA_JAVASDK_ZIP_NATIVE_H
/* The pinned V distribution's miniz codec. Only archive resources, bounded
 * byte reads and OS metadata cross this boundary. Effective names, duplicate selection, manifest
 * policy and UTF-8 checks are implemented in ownership-checked V. */
#include "miniz.h"
#include <errno.h>
#include <stdint.h>
#include <sys/stat.h>

typedef struct OpenideaJavasdkZip {
    mz_zip_archive archive;
    FILE *file;
} OpenideaJavasdkZip;

static FILE *openidea_javasdk_fopen(const char *path, const wchar_t *wide_mode, const char *mode) {
#ifdef _WIN32
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, NULL, 0);
    if (!count) { errno = EINVAL; return NULL; }
    wchar_t *wide = (wchar_t *)malloc((size_t)count * sizeof(wchar_t));
    if (!wide) { errno = ENOMEM; return NULL; }
    if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1, wide, count)) {
        free(wide); errno = EINVAL; return NULL;
    }
    FILE *file = _wfopen(wide, wide_mode);
    free(wide);
    return file;
#else
    (void)wide_mode;
    return fopen(path, mode);
#endif
}

static OpenideaJavasdkZip *openidea_javasdk_zip_open(const char *path, int *io_error) {
    *io_error = 0;
    FILE *file = openidea_javasdk_fopen(path, L"rb", "rb");
    if (!file) { *io_error = errno; return NULL; }
    OpenideaJavasdkZip *zip = (OpenideaJavasdkZip *)calloc(1, sizeof(*zip));
    if (!zip) { fclose(file); *io_error = ENOMEM; return NULL; }
    zip->file = file;
    if (!mz_zip_reader_init_cfile(&zip->archive, file, 0, 0)) {
        fclose(file); free(zip); return NULL;
    }
    return zip;
}

static void openidea_javasdk_zip_close(OpenideaJavasdkZip *zip) {
    if (!zip) return;
    mz_zip_reader_end(&zip->archive);
    fclose(zip->file);
    free(zip);
}

static uint64_t openidea_javasdk_zip_total(OpenideaJavasdkZip *zip) {
    return mz_zip_reader_get_num_files(&zip->archive);
}

static uint64_t openidea_javasdk_zip_entry_size(OpenideaJavasdkZip *zip, uint32_t index) {
    mz_zip_archive_file_stat info;
    return mz_zip_reader_file_stat(&zip->archive, index, &info) ? info.m_uncomp_size : UINT64_MAX;
}

static const mz_uint8 *openidea_javasdk_zip_header(OpenideaJavasdkZip *zip, uint32_t index) {
    return mz_zip_get_cdh(&zip->archive, index);
}

static uint64_t openidea_javasdk_zip_name_length(OpenideaJavasdkZip *zip, uint32_t index) {
    const mz_uint8 *header = openidea_javasdk_zip_header(zip, index);
    return header ? MZ_READ_LE16(header + MZ_ZIP_CDH_FILENAME_LEN_OFS) : 0;
}

static const mz_uint8 *openidea_javasdk_zip_name(OpenideaJavasdkZip *zip, uint32_t index) {
    const mz_uint8 *header = openidea_javasdk_zip_header(zip, index);
    return header ? header + MZ_ZIP_CENTRAL_DIR_HEADER_SIZE : NULL;
}

static uint64_t openidea_javasdk_zip_extra_length(OpenideaJavasdkZip *zip, uint32_t index) {
    const mz_uint8 *header = openidea_javasdk_zip_header(zip, index);
    return header ? MZ_READ_LE16(header + MZ_ZIP_CDH_EXTRA_LEN_OFS) : 0;
}

static const mz_uint8 *openidea_javasdk_zip_extra(OpenideaJavasdkZip *zip, uint32_t index) {
    const mz_uint8 *header = openidea_javasdk_zip_header(zip, index);
    return header ? header + MZ_ZIP_CENTRAL_DIR_HEADER_SIZE +
        MZ_READ_LE16(header + MZ_ZIP_CDH_FILENAME_LEN_OFS) : NULL;
}

static int64_t openidea_javasdk_zip_read_all(OpenideaJavasdkZip *zip, uint32_t index,
                                              void *output, uint64_t capacity) {
    mz_zip_archive_file_stat info;
    if (!mz_zip_reader_file_stat(&zip->archive, index, &info) || info.m_uncomp_size != capacity)
        return -1;
    if (!mz_zip_reader_extract_to_mem(&zip->archive, index, output, (size_t)capacity, 0))
        return -1;
    return (int64_t)capacity;
}
#endif
