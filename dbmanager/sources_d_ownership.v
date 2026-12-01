module dbmanager

pub fn (m &DbManager) sources() ![]DataSource {
	d := m.deps()
	scope := m.project_scope()
	mut all := d.load_sources(&d.context, &scope)!
	global := m.global_sources()
	for i in 0 .. global.len {
		mut present := false
		for j in 0 .. all.len {
			if all[j].id == global[i].id {
				present = true
				break
			}
		}
		if !present { all << global[i].clone() }
	}
	return all.clone()
}

fn (m &DbManager) global_sources() []DataSource {
	scope := m.global_scope() or { return []DataSource{} }
	d := m.deps()
	return d.load_sources(&d.context, &scope) or { []DataSource{} }
}

fn (m &DbManager) saved_for(id &string) StoreScope {
	if global := m.global_scope() {
		sources := m.sources() or { return m.project_scope() }
		for i in 0 .. sources.len {
			if sources[i].id == *id && sources[i].global { return global.clone() }
		}
	}
	return m.project_scope()
}

fn (m &DbManager) store_of(source &DataSource) StoreScope {
	if source.global {
		if scope := m.global_scope() { return scope.clone() }
	}
	return m.project_scope()
}

fn (m &DbManager) non_password_snowflake(source &DataSource) ?DbSnowflake {
	mut settings := DbSnowflake{}
	if source.driver == .snowflake {
		d := m.deps()
		if resolved := d.resolve_source(&d.context, source) {
			if value := resolved.snowflake { settings = value.clone() }
		}
	} else if source.driver == .jdbc {
		value := source.snowflake or { return none }
		settings = value.clone()
	} else {
		return none
	}
	if settings.auth == .password { return none }
	return settings.clone()
}

fn (m &DbManager) jdbc_password_isolated(source &DataSource) bool {
	if source.driver != .jdbc { return false }
	if _ := m.non_password_snowflake(source) { return true }
	saved := m.sources() or { return false }
	for i in 0 .. saved.len {
		if saved[i].id == source.id {
			if _ := m.non_password_snowflake(saved[i].clone()) { return true }
		}
	}
	return false
}

fn jdbc_key(id &string) string { return '${*id}#jdbc' }

fn ssh_key(id &string) string { return '${*id}#ssh' }

fn (m &DbManager) password_key(source &DataSource) string {
	if m.jdbc_password_isolated(source) { return jdbc_key(&source.id) }
	return source.id.clone()
}

pub fn (m &DbManager) source(target &string) !DataSource {
	id, database := split_target(target)
	all := m.sources()!
	d := m.deps()
	for i in 0 .. all.len {
		if all[i].id != id { continue }
		mut source := d.resolve_source(&d.context, all[i].clone())!
		if db := database {
			if source.driver == .snowflake && source.database.to_lower_ascii() != db.to_lower_ascii() {
				source.options.default_schema = ''
			}
			source.database = db.clone()
		}
		return source.clone()
	}
	return failure(.not_found, 'no data source ${id}')
}

fn same_except_visibility(a &DataSource, b &DataSource) bool {
	if *a == *b { return true }
	mut next := b.clone()
	next.introspection.all_databases = a.introspection.all_databases
	next.introspection.databases = a.introspection.databases.clone()
	next.introspection.all_schemas = a.introspection.all_schemas
	next.introspection.schemas = a.introspection.schemas.clone()
	next.introspection.schemas_by_database = a.introspection.schemas_by_database.clone()
	next.introspection.object_filter = a.introspection.object_filter.clone()
	return *a == next
}

pub fn (m &DbManager) save_sources(sources []DataSource) ! {
	mut incoming := sources
	d := m.deps()
	for i in 0 .. incoming.len {
		d.validate_source(&d.context, incoming[i].clone())!
		if incoming[i].global && incoming[i].plugin_owner != none {
			return failure(.invalid_input, 'plugin-owned data sources must stay project-scoped')
		}
	}
	previous := m.write_sources(mut incoming)!
	for i in 0 .. previous.len {
		old := previous[i].clone()
		mut found := -1
		for j in 0 .. incoming.len {
			if incoming[j].id == old.id {
				found = j
				break
			}
		}
		if found >= 0 && same_except_visibility(old, incoming[found].clone()) { continue }
		keys := [old.id.clone(), jdbc_key(&old.id), ssh_key(&old.id), sso_credential(&old.id)]
		old_store := m.store_of(old)
		if found < 0 {
			d.catalog_forget(&d.context, m.catalog_scope(), &old.id)
			for key in keys {
				mut st := <-m.cell.get().state
				st.session_passwords.delete(key.clone())
				m.cell.get().state <- st
				d.secret_delete(&d.context, &old_store, key)
			}
		} else if incoming[found].global != old.global && incoming[found].duck_lake == none && old.duck_lake == none {
			new_store := m.store_of(incoming[found].clone())
			for key in keys {
				if secret := d.secret_get(&d.context, &old_store, key) {
					d.secret_set(&d.context, &new_store, key, &secret)!
					d.secret_delete(&d.context, &old_store, key)
				}
			}
		}
		m.disconnect(&old.id, true)
	}
	snapshot := m.sources() or { incoming.clone() }
	mut st := <-m.cell.get().state
	if st.watching { st.on_disk = snapshot.clone() }
	m.cell.get().state <- st
}

fn (m &DbManager) write_sources(mut sources []DataSource) ![]DataSource {
	_ := <-source_edit_gate
	defer { source_edit_gate <- true }
	d := m.deps()
	old := m.sources() or { []DataSource{} }
	for i in 0 .. sources.len {
		if sources[i].driver != .jdbc || sources[i].duck_lake != none { continue }
		for j in 0 .. old.len {
			if old[j].id == sources[i].id {
				if settings := m.non_password_snowflake(old[j].clone()) {
					sources[i].snowflake = settings.clone()
				}
				break
			}
		}
	}
	mut global := []DataSource{}
	mut project := []DataSource{}
	mut previous_global := []DataSource{}
	for i in 0 .. sources.len {
		if sources[i].global { global << sources[i].clone() } else { project << sources[i].clone() }
	}
	for i in 0 .. old.len { if old[i].global { previous_global << old[i].clone() } }
	if scope := m.global_scope() {
		if global != previous_global { d.save_sources(&d.context, &scope, &global)! }
	} else if global.len != 0 {
		return failure(.invalid_input, 'global data sources are not available here')
	}
	project_scope := m.project_scope()
	d.save_sources(&d.context, &project_scope, &project)!
	if folders := d.load_folders(&d.context, &m.cell.get().root) {
		mut cleaned := folders.clone()
		mut changed := false
		for i in 0 .. cleaned.len {
			mut retained := []string{}
			for id in cleaned[i].sources {
				for j in 0 .. sources.len {
					if sources[j].id == id {
						retained << id.clone()
						break
					}
				}
			}
			changed = changed || retained.len != cleaned[i].sources.len
			cleaned[i].sources = retained
		}
		if changed { d.save_folders(&d.context, &m.cell.get().root, &cleaned)! }
	}
	return old.clone()
}

pub fn (m &DbManager) save_source_visibility(id &string, available &[]string, change &DbVisibilityChange) ! {
	_ := <-source_edit_gate
	defer { source_edit_gate <- true }
	d := m.deps()
	mut scope := m.project_scope()
	mut sources := d.load_sources(&d.context, &scope)!
	mut found := -1
	for i in 0 .. sources.len {
		if sources[i].id == *id {
			found = i
			break
		}
	}
	if found < 0 {
		if global := m.global_scope() {
			scope = global.clone()
			sources = d.load_sources(&d.context, &scope)!
			for i in 0 .. sources.len {
				if sources[i].id == *id {
					found = i
					break
				}
			}
		}
	}
	if found < 0 { return failure(.not_found, 'no data source ${*id}') }
	changed := d.visibility(&d.context, &sources[found].introspection, available, change)!
	if changed == sources[found].introspection { return }
	sources[found].introspection = changed
	d.save_sources(&d.context, &scope, &sources)!
}

pub fn (m &DbManager) watch_sources(sink ChangeSink) !SourcesWatch {
	snapshot := m.sources() or { []DataSource{} }
	mut st := <-m.cell.get().state
	st.watching = true
	st.on_disk = snapshot
	m.cell.get().state <- st
	d := m.deps()
	project := m.project_scope()
	global := m.global_scope() or { StoreScope{} }
	handle := d.watch_start(&d.context, &project, &global, sink)!
	return SourcesWatch{ services: m.cell.get().services.clone(), handle: handle }
}

pub fn (m &DbManager) reconcile_sources() bool {
	now := m.sources() or { return true }
	mut st := <-m.cell.get().state
	before := st.on_disk.clone()
	st.on_disk = now.clone()
	st.watching = true
	m.cell.get().state <- st
	if before == now { return false }
	for i in 0 .. before.len {
		mut same := false
		for j in 0 .. now.len {
			if now[j].id == before[i].id {
				same = same_except_visibility(before[i].clone(), now[j].clone())
				break
			}
		}
		if !same { m.disconnect(&before[i].id, true) }
	}
	return true
}

pub fn (m &DbManager) set_password(id &string, password ?string, save bool) ! {
	sources := m.sources()!
	for i in 0 .. sources.len {
		if sources[i].id == *id {
			if sources[i].duck_lake != none { return reject_duck_lake_password(password) }
			scope := m.store_of(sources[i].clone())
			return m.remember(&scope, m.password_key(sources[i].clone()), password, save)
		}
	}
	scope := m.project_scope()
	m.remember(&scope, id.clone(), password, save)!
}

pub fn (m &DbManager) set_ssh_secret(id &string, secret ?string, save bool) ! {
	sources := m.sources()!
	d := m.deps()
	for i in 0 .. sources.len {
		if sources[i].id != *id { continue }
		if sources[i].duck_lake != none { return reject_duck_lake_password(secret) }
		if ssh := sources[i].ssh {
			if ssh.config.trim_space() != '' {
				config := d.ssh_config(&d.context, &ssh.config) or { SshConfig{ save_secret: save } }
				return d.ssh_set_secret(&d.context, &ssh.config, secret, config.save_secret)
			}
		}
	}
	scope := m.saved_for(id)
	m.remember(&scope, ssh_key(id), secret, save)!
}

fn (m &DbManager) remember(scope &StoreScope, key string, secret ?string, save bool) ! {
	mut st := <-m.cell.get().state
	if value := secret {
		st.session_passwords[key.clone()] = value.clone()
	} else {
		st.session_passwords.delete(key.clone())
	}
	m.cell.get().state <- st
	d := m.deps()
	if value := secret {
		if save {
			d.secret_set(&d.context, scope, &key, &value) or {}
			return
		}
	}
	d.secret_delete(&d.context, scope, &key)
}

fn (m &DbManager) secret(source &DataSource, key string, saved bool) ?string {
	mut st := <-m.cell.get().state
	if key in st.session_passwords {
		value := st.session_passwords[key].clone()
		m.cell.get().state <- st
		return value
	}
	m.cell.get().state <- st
	if !saved { return none }
	d := m.deps()
	scope := m.store_of(source)
	return d.secret_get(&d.context, &scope, &key)
}

fn (m &DbManager) password(source &DataSource) ?string {
	if source.duck_lake != none { return none }
	if value := m.secret(source, m.password_key(source), source.driver != .sqlite && source.save_password) {
		return value.clone()
	}
	d := m.deps()
	return d.url_password(&d.context, source)
}

fn sso_credential(id &string) string { return '${*id}#sso' }

fn (m &DbManager) restore_sso(source &DataSource) {
	d := m.deps()
	key := d.sso_key(&d.context, source) or { return }
	if _ := d.sso_token(&d.context, &key) { return }
	store := m.store_of(source)
	credential := sso_credential(&source.id)
	if saved := d.secret_get(&d.context, &store, &credential) {
		d.sso_seed(&d.context, &key, &saved)
	}
}

fn (m &DbManager) keep_sso(source &DataSource) {
	d := m.deps()
	key := d.sso_key(&d.context, source) or { return }
	if source.id == '' { return }
	credential := sso_credential(&source.id)
	store := m.store_of(source)
	now := d.sso_token(&d.context, &key)
	saved := d.secret_get(&d.context, &store, &credential)
	if now == saved { return }
	if token := now {
		d.secret_set(&d.context, &store, &credential, &token) or {}
	} else {
		d.secret_delete(&d.context, &store, &credential)
	}
}
