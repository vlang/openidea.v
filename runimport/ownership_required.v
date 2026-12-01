module runimport

$if !ownership ? {
	$compile_error('runimport requires v -ownership')
}
