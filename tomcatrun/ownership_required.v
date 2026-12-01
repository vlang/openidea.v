module tomcatrun

$if !ownership ? {
	$compile_error('tomcatrun requires v -ownership')
}
