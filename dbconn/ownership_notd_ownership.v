module dbconn

$if !ownership ? {
	$compile_error('dbconn requires v -ownership')
}
