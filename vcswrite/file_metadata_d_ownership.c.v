module vcswrite

#flag -I @VMODROOT/vcswrite
#include "file_metadata.h"

fn C.openidea_copy_index_metadata(&char, &char) int

fn copy_index_metadata(source &string, target &string) ! {
	if C.openidea_copy_index_metadata(source.str, target.str) != 0 {
		return error('could not preserve Git index permissions and timestamp')
	}
}
