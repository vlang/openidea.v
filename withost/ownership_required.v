module withost

$if !ownership ? {
	$compile_error('withost requires v -ownership')
}
