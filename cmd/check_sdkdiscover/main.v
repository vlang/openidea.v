module main

import sdkdiscover

fn main() {
	assert sdkdiscover.is_python_name('python3.14'.to_owned())
	assert !sdkdiscover.is_python_name('python-config'.to_owned())
	assert sdkdiscover.pipenv_env_name('/home/me/My Shop (2)'.to_owned()) == 'My_Shop__2_-6rNTtAUD'
	assert sdkdiscover.hatch_project_id(.mac, '/Users/me/Straße/shop'.to_owned()) == 'uZq42xD1'
	sdks := sdkdiscover.dotnet_sdks('8.0.404 [/opt/dotnet/sdk]\n10.0.100 [/opt/dotnet/sdk]\n'.to_owned())
	assert sdks.len == 2 && sdks[0].name == '.NET 10.0'
	println('sdkdiscover: native discovery policy smoke passed')
}
