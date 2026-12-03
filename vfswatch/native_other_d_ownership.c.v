module vfswatch

$if !linux {
	#include "@VMODROOT/vfswatch/native_stat.h"
	fn C.openidea_vfs_mtime_ns(&char) i64
	fn native_mtime_ns(path &string) i64 { return C.openidea_vfs_mtime_ns(&char(path.str)) }
	fn open_native_backend() !Backend {
		return WatchError{ kind: .other, message: 'native file notifications are unavailable on this platform; polling remains available' }
	}
}
