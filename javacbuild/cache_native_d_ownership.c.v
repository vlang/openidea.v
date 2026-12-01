module javacbuild

import os

$if windows {
	#include <windows.h>

	fn C.MoveFileExW(&u16, &u16, u32) int
	fn C.GetLastError() u32
}

fn replace_path(source &string, destination &string) ! {
	$if windows {
		src := source.to_wide()
		dst := destination.to_wide()
		defer {
			unsafe {
				free(src)
				free(dst)
			}
		}
		if C.MoveFileExW(src, dst, C.MOVEFILE_REPLACE_EXISTING) == 0 {
			return error_with_code('cannot rename ${*source} to ${*destination}', int(C.GetLastError()))
		}
	} $else {
		os.rename(*source, *destination)!
	}
}
