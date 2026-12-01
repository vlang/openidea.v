#ifndef OPENIDEA_TOMCAT_ZIP_NATIVE_H
#define OPENIDEA_TOMCAT_ZIP_NATIVE_H
/* The pinned V distribution carries kuba--/zip (MIT), backed by miniz.
 * Only bounded central-directory bytes cross this codec boundary; filename
 * decoding, Unicode Path selection and duplicate-name policy remain native V. */
#include "zip.c"
static const mz_uint8 *openidea_tomcat_zip_central_header(struct zip_t *zip) {
    if (!zip || zip->entry.index < 0) return NULL;
    mz_zip_archive *archive = &zip->archive;
    return &MZ_ZIP_ARRAY_ELEMENT(
        &archive->m_pState->m_central_dir, mz_uint8,
        MZ_ZIP_ARRAY_ELEMENT(&archive->m_pState->m_central_dir_offsets,
            mz_uint32, zip->entry.index));
}
static size_t openidea_tomcat_zip_name_length(struct zip_t *zip) {
    const mz_uint8 *header = openidea_tomcat_zip_central_header(zip);
    return header ? (size_t)MZ_READ_LE16(header + MZ_ZIP_CDH_FILENAME_LEN_OFS) : 0;
}
static size_t openidea_tomcat_zip_extra_length(struct zip_t *zip) {
    const mz_uint8 *header = openidea_tomcat_zip_central_header(zip);
    return header ? (size_t)MZ_READ_LE16(header + MZ_ZIP_CDH_EXTRA_LEN_OFS) : 0;
}
static const mz_uint8 *openidea_tomcat_zip_extra(struct zip_t *zip) {
    const mz_uint8 *header = openidea_tomcat_zip_central_header(zip);
    return header ? header + MZ_ZIP_CENTRAL_DIR_HEADER_SIZE +
        MZ_READ_LE16(header + MZ_ZIP_CDH_FILENAME_LEN_OFS) : NULL;
}
#endif
