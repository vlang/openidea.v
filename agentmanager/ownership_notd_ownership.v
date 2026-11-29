module agentmanager

$if !ownership ? {
	$compile_error('agentmanager requires v -ownership')
}
