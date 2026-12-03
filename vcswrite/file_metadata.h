#ifndef OPENIDEA_VCSWRITE_METADATA_H
#define OPENIDEA_VCSWRITE_METADATA_H
#include <errno.h>
#ifdef _WIN32
#include <windows.h>
static int openidea_copy_index_metadata(const char *src, const char *dst) {
    int ns=MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,src,-1,0,0);
    int nd=MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,dst,-1,0,0);
    if (!ns||!nd) return -1;
    wchar_t *s=malloc(ns*sizeof(wchar_t)),*d=malloc(nd*sizeof(wchar_t));
    if (!s||!d) { free(s);free(d);return -1; }
    MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,src,-1,s,ns);
    MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,dst,-1,d,nd);
    HANDLE a=CreateFileW(s,FILE_READ_ATTRIBUTES,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,0,OPEN_EXISTING,0,0);
    HANDLE b=CreateFileW(d,FILE_WRITE_ATTRIBUTES,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,0,OPEN_EXISTING,0,0);
    FILETIME create,access,modified;
    int ok=a!=INVALID_HANDLE_VALUE&&b!=INVALID_HANDLE_VALUE&&GetFileTime(a,&create,&access,&modified)&&SetFileTime(b,0,&access,&modified);
    if(a!=INVALID_HANDLE_VALUE)CloseHandle(a);if(b!=INVALID_HANDLE_VALUE)CloseHandle(b);free(s);free(d);
    return ok?0:-1;
}
#else
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
static int openidea_copy_index_metadata(const char *src, const char *dst) {
    struct stat st; if(stat(src,&st))return -1;
    if(chmod(dst,st.st_mode&07777))return -1;
    struct timespec times[2];
#ifdef __APPLE__
    times[0]=st.st_atimespec;times[1]=st.st_mtimespec;
#else
    times[0]=st.st_atim;times[1]=st.st_mtim;
#endif
    return utimensat(AT_FDCWD,dst,times,0);
}
#endif
#endif
