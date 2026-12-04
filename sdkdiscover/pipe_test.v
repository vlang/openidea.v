module sdkdiscover

import time

fn test_completed_query_observes_pipe_eof_before_its_deadline() {
	$if windows {
		return
	}
	mut watch := time.new_stopwatch()
	text := query('/bin/sh'.to_owned(), ['-c', 'printf "completed"'], 5 * time.second) or { panic('query failed') }
	assert text == 'completed'
	assert watch.elapsed() < 2 * time.second
}

fn test_empty_success_stderr_and_buffered_tail_finish_promptly() {
	$if windows {
		return
	}
	mut watch := time.new_stopwatch()
	assert query('/bin/sh'.to_owned(), ['-c', 'exit 0'], 5 * time.second) or { panic('empty query failed') } == ''
	assert query('/bin/sh'.to_owned(), ['-c', 'printf "stderr" >&2'], 5 * time.second) or { panic('stderr query failed') } == 'stderr'
	// Several read blocks remain buffered after the writer exits. EOF must not
	// discard that tail merely because poll reports POLLHUP at the same time.
	tail := query('/bin/sh'.to_owned(), ['-c',
		'i=0; while [ "$i" -lt 2000 ]; do printf "0123456789"; i=$((i + 1)); done'], 5 * time.second) or { panic('buffered query failed') }
	assert tail == '0123456789'.repeat(2000)
	assert watch.elapsed() < 2 * time.second
}

fn test_closed_stdout_keeps_reading_live_stderr_and_inherited_pipe_writers() {
	$if windows {
		return
	}
	assert query('/bin/sh'.to_owned(), ['-c', 'exec 1>&-; sleep 0.04; printf "later" >&2'], 2 * time.second) or { '' } == 'later'
	// A descendant still owns stdout after the direct child exits. The query
	// must distinguish temporary emptiness from EOF and retain its later write.
	assert query('/bin/sh'.to_owned(), ['-c', '(sleep 0.04; printf "descendant") & exit 0'], 2 * time.second) or { '' } == 'descendant'
}
