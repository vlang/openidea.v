module maven

fn known_goals(artifact_id &string) []string {
	return match *artifact_id {
		'maven-clean-plugin' { ['clean', 'help'] }
		'maven-resources-plugin' { ['copy-resources', 'help', 'resources', 'testResources'] }
		'maven-compiler-plugin' { ['compile', 'help', 'testCompile'] }
		'maven-surefire-plugin' { ['help', 'test'] }
		'maven-failsafe-plugin' { ['help', 'integration-test', 'verify'] }
		'maven-jar-plugin' { ['help', 'jar', 'test-jar'] }
		'maven-war-plugin' { ['exploded', 'help', 'inplace', 'war'] }
		'maven-ear-plugin' { ['ear', 'generate-application-xml', 'help'] }
		'maven-install-plugin' { ['help', 'install', 'install-file'] }
		'maven-deploy-plugin' { ['deploy', 'deploy-file', 'help'] }
		'maven-site-plugin' {
			['attach-descriptor', 'deploy', 'effective-site', 'help', 'jar', 'run', 'site', 'stage',
				'stage-deploy']
		}
		'maven-source-plugin' {
			['aggregate', 'help', 'jar', 'jar-no-fork', 'test-jar', 'test-jar-no-fork']
		}
		'maven-javadoc-plugin' {
			['aggregate', 'aggregate-jar', 'fix', 'help', 'jar', 'javadoc', 'test-jar', 'test-javadoc']
		}
		'maven-dependency-plugin' {
			['analyze', 'analyze-dep-mgt', 'build-classpath', 'copy', 'copy-dependencies', 'get',
				'go-offline', 'help', 'list', 'properties', 'purge-local-repository', 'resolve',
				'resolve-plugins', 'sources', 'tree', 'unpack', 'unpack-dependencies']
		}
		'maven-help-plugin' {
			['active-profiles', 'all-profiles', 'describe', 'effective-pom', 'effective-settings',
				'evaluate', 'help', 'system']
		}
		'maven-enforcer-plugin' { ['display-info', 'enforce', 'help'] }
		'maven-shade-plugin' { ['help', 'shade'] }
		'maven-assembly-plugin' { ['help', 'single'] }
		'maven-antrun-plugin' { ['help', 'run'] }
		'maven-release-plugin' {
			['branch', 'clean', 'help', 'perform', 'prepare', 'rollback', 'stage', 'update-versions']
		}
		'maven-plugin-plugin' {
			['addPluginArtifactMetadata', 'descriptor', 'help', 'helpmojo', 'report']
		}
		'maven-gpg-plugin' { ['help', 'sign', 'sign-and-deploy-file'] }
		'spring-boot-maven-plugin' {
			['build-image', 'build-image-no-fork', 'build-info', 'help', 'process-aot',
				'process-test-aot', 'repackage', 'run', 'start', 'stop', 'test-run']
		}
		'exec-maven-plugin' { ['exec', 'help', 'java'] }
		'jacoco-maven-plugin' {
			['check', 'dump', 'help', 'instrument', 'merge', 'prepare-agent',
				'prepare-agent-integration', 'report', 'restore-instrumented-classes']
		}
		'build-helper-maven-plugin' {
			['add-resource', 'add-source', 'add-test-resource', 'add-test-source', 'attach-artifact',
				'help', 'parse-version', 'regex-property', 'reserve-network-port', 'timestamp-property']
		}
		'versions-maven-plugin' {
			['display-dependency-updates', 'display-plugin-updates', 'display-property-updates',
				'help', 'set', 'update-parent', 'update-properties', 'use-latest-releases']
		}
		'kotlin-maven-plugin' { ['compile', 'help', 'kapt', 'test-compile', 'test-kapt'] }
		'flatten-maven-plugin' { ['clean', 'flatten', 'help'] }
		'native-maven-plugin' {
			['add-reachability-metadata', 'compile', 'compile-no-fork', 'generate-metadata', 'help',
				'test']
		}
		else { []string{} }
	}
}

fn lifecycle_plugins(packaging &string) []string {
	return match *packaging {
		'pom' {
			['maven-clean-plugin', 'maven-install-plugin', 'maven-deploy-plugin', 'maven-site-plugin']
		}
		'war' {
			['maven-clean-plugin', 'maven-resources-plugin', 'maven-compiler-plugin',
				'maven-surefire-plugin', 'maven-war-plugin', 'maven-install-plugin',
				'maven-deploy-plugin', 'maven-site-plugin']
		}
		'maven-plugin' {
			['maven-clean-plugin', 'maven-resources-plugin', 'maven-compiler-plugin',
				'maven-plugin-plugin', 'maven-surefire-plugin', 'maven-jar-plugin',
				'maven-install-plugin', 'maven-deploy-plugin', 'maven-site-plugin']
		}
		else {
			['maven-clean-plugin', 'maven-resources-plugin', 'maven-compiler-plugin',
				'maven-surefire-plugin', 'maven-jar-plugin', 'maven-install-plugin',
				'maven-deploy-plugin', 'maven-site-plugin']
		}
	}
}
