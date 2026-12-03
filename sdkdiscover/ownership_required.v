module sdkdiscover

$if !ownership ? {
	$compile_error('sdkdiscover requires v -ownership')
}
