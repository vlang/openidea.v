module maven

// A borrowed native stat call retains the subsecond timestamps used by Rust
// SystemTime, including same-size edits made inside one second.
#flag -I @VMODROOT/maven
#include "native_stat.h"

fn C.openidea_maven_mtime_ns(path &char) i64

fn modified_ns(path &string) i64 {
	return C.openidea_maven_mtime_ns(path.str)
}
