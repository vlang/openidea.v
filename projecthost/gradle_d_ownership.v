module projecthost

import gradlemodel

fn gradle_links(settings &GradleSettings) ?[]string {
	if settings.explicit_links {
		return settings.linked_projects.clone()
	}
	return none
}

fn native_gradle_projects(root &string, settings &GradleSettings) []string {
	return gradlemodel.linked_dirs(root, gradle_links(settings))
}

fn forget_gradle_discovery(root &string) {
	gradlemodel.forget_build_dirs(root)
}

fn native_gradle_roots(root &string, cache &string, settings &GradleSettings) []ReportedRoot {
	mut projects := []gradlemodel.ReportedProject{}
	for build in gradlemodel.linked_dirs_cached(root, gradle_links(settings)) {
		path := gradlemodel.cache_dir(cache, &build)
		projects << gradlemodel.read_reported_cache(&path)
	}
	mut out := []ReportedRoot{}
	for folder in gradlemodel.reported_source_roots(&projects) {
		kind := match folder.kind {
			.source { RootKind.source }
			.test { RootKind.test }
			.resources { RootKind.resources }
			.test_resources { RootKind.test_resources }
			.excluded { RootKind.excluded }
		}
		out << ReportedRoot{ directory: folder.dir.clone(), kind: kind, project: folder.project.clone() }
	}
	return out
}

fn native_gradle_external(root &string, cache &string, settings &GradleSettings) []string {
	mut dirs := []string{}
	for build in gradlemodel.linked_dirs_cached(root, gradle_links(settings)) {
		dirs << resolve(root, &build)
		path := gradlemodel.cache_dir(cache, &build)
		for project in gradlemodel.read_reported_cache(&path) {
			dirs << project.dir.clone()
		}
	}
	return gradlemodel.external_roots(root, &dirs)
}
