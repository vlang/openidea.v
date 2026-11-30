module main

import maven

fn main() {
	text := '<project><groupId>example</groupId><artifactId>demo</artifactId><dependencies><dependency><groupId>x</groupId><artifactId>y</artifactId><version>1</version></dependency></dependencies></project>'.to_owned()
	projects := maven.parse_effective_pom(&text)
	assert projects.len == 1
	assert projects[0].key == 'example:demo'
	assert projects[0].dependencies[0].resolved()
	props := {
		'version': '21'.to_owned()
	}
	value := '$' + '{version}'
	assert maven.interpolate(&value, &props) == '21'
	println('maven ownership parsing passed')
}
