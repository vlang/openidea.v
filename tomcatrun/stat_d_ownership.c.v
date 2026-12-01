module tomcatrun

#flag -I @VMODROOT/tomcatrun
#include "native_stat.h"

fn C.openidea_tomcat_mtime_ns(path &char) i64

fn modified_ns(path &string) i64 { return C.openidea_tomcat_mtime_ns(path.str) }

#include <errno.h>

fn is_not_found(err IError) bool { return err.code() == int(C.ENOENT) }
