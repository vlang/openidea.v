module agenthost

$if !ownership ? {
	$compile_error('agenthost requires v -ownership')
}
