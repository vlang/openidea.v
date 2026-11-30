module maven

// Borrowing accessors preserve Option<String> owners while cloning payloads.

fn (value &MavenModel) copy_sync_error() ?string {
	if s := value.sync_error { return s.clone() }
	return none
}

fn (value &MavenProject) copy_project_root() ?string {
	if s := value.project_root { return s.clone() }
	return none
}

fn (value &MavenProject) copy_parent() ?string {
	if s := value.parent { return s.clone() }
	return none
}

fn (value &MavenPlugin) copy_version() ?string {
	if s := value.version { return s.clone() }
	return none
}

fn (value &MavenDependency) copy_version() ?string {
	if s := value.version { return s.clone() }
	return none
}

fn (value &MavenDependency) copy_classifier() ?string {
	if s := value.classifier { return s.clone() }
	return none
}

fn (value &MavenDependency) copy_conflict_with() ?string {
	if s := value.conflict_with { return s.clone() }
	return none
}

fn (value &MavenDependency) copy_managed_from() ?string {
	if s := value.managed_from { return s.clone() }
	return none
}

fn (value &MavenProfile) copy_project_root() ?string {
	if s := value.project_root { return s.clone() }
	return none
}

fn (value &ParentRef) copy_relative_path() ?string {
	if s := value.relative_path { return s.clone() }
	return none
}

fn (value &RawDep) copy_version() ?string {
	if s := value.version { return s.clone() }
	return none
}

fn (value &RawDep) copy_kind() ?string {
	if s := value.kind { return s.clone() }
	return none
}

fn (value &RawDep) copy_classifier() ?string {
	if s := value.classifier { return s.clone() }
	return none
}

fn (value &RawDep) copy_scope() ?string {
	if s := value.scope { return s.clone() }
	return none
}

fn (value &RawPlugin) copy_version() ?string {
	if s := value.version { return s.clone() }
	return none
}

fn (value &RawProfile) copy_activation_jdk() ?string {
	if s := value.activation_jdk { return s.clone() }
	return none
}

fn (value &RawPom) copy_group_id() ?string {
	if s := value.group_id { return s.clone() }
	return none
}

fn (value &RawPom) copy_version() ?string {
	if s := value.version { return s.clone() }
	return none
}

fn (value &RawPom) copy_packaging() ?string {
	if s := value.packaging { return s.clone() }
	return none
}

fn (value &RawPom) copy_name() ?string {
	if s := value.name { return s.clone() }
	return none
}

fn (value &RawPom) copy_compiler_release() ?string {
	if s := value.compiler_release { return s.clone() }
	return none
}

fn (value &Inherited) copy_group_id() ?string {
	if s := value.group_id { return s.clone() }
	return none
}

fn (value &Inherited) copy_version() ?string {
	if s := value.version { return s.clone() }
	return none
}

fn (value &Inherited) copy_compiler_release() ?string {
	if s := value.compiler_release { return s.clone() }
	return none
}

fn (value &Resolver) copy_local_repo() ?string {
	if s := value.local_repo { return s.clone() }
	return none
}

fn (value &PomManagedDeclaration) copy_version() ?string {
	if s := value.version { return s.clone() }
	return none
}

fn (value &PomNavigationOptions) copy_local_repo() ?string {
	if s := value.local_repo { return s.clone() }
	return none
}

fn (value &ManagedDeclaration) copy_version() ?string {
	if s := value.version { return s.clone() }
	return none
}
