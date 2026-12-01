module dbmanager

import os

pub fn (m &DbManager) trust_ssh_host(id &string) ! {
	d := m.deps()
	key := m.host_key(id)
	d.ssh_trust(&d.context, &key) or {
		sources := m.sources()!
		for i in 0 .. sources.len {
			if sources[i].id != *id { continue }
			if ssh := sources[i].ssh {
				if ssh.config.trim_space() != '' { return d.ssh_trust(&d.context, &ssh.config) }
			}
		}
		return failure(.not_found, 'no host key to trust')
	}
}

fn (m &DbManager) host_key(id &string) string { return 'db:${m.cell.get().root}:${*id}' }

fn (m &DbManager) ssh_label(ssh &DbSsh) string {
	d := m.deps()
	config := ssh.config.trim_space()
	if config != '' {
		if value := d.ssh_config(&d.context, &config) { return value.label.clone() }
	}
	return ssh.host.clone()
}

fn (m &DbManager) ssh_session(source &DataSource, ssh &DbSsh, supplied ?string) !SshSession {
	d := m.deps()
	config := ssh.config.trim_space()
	if config == '' {
		secret := if value := supplied {
			?string(value.clone())
		} else {
			m.secret(source, ssh_key(&source.id), ssh.save_secret)
		}
		key := m.host_key(&source.id)
		return d.ssh_connect(&d.context, &key, ssh, secret)
	}
	if secret := supplied {
		settings := d.ssh_config(&d.context, &config)!
		d.ssh_set_secret(&d.context, &config, secret.clone(), settings.save_secret) or {}
	}
	return d.ssh_session(&d.context, &config)
}

pub fn (m &DbManager) test_tunnel(source &DataSource, ssh_secret ?string) !string {
	d := m.deps()
	resolved := d.resolve_source(&d.context, source)!
	ssh := resolved.ssh or { return failure(.invalid_input, 'This data source does not use an SSH tunnel') }
	if !ssh.enabled || !tunneled(resolved.driver) {
		return failure(.invalid_input, 'This data source does not use an SSH tunnel')
	}
	session := m.ssh_session(&resolved, &ssh, ssh_secret)!
	defer { d.ssh_release(&d.context, session.handle) }
	host, port := tunnel_target(&resolved)
	d.tunnel_test(&d.context, session.handle, &host, port)!
	return '${session.label} reaches ${host}:${port}'
}

pub fn (m &DbManager) test(source &DataSource, password ?string, ssh_secret ?string) !string {
	if source.external_tunnel != none {
		return failure(.invalid_input, 'Review the external tunnel in the local Test Connection dialog')
	}
	return m.test_connection(source, password, ssh_secret, .test)
}

pub fn (m &DbManager) test_external_tunnel(source &DataSource, password ?string) !string {
	d := m.deps()
	d.external_config(&d.context, source, m.local_external_tunnels())!
	return m.test_connection(source, password, none, .reviewed_external_test)
}

fn (m &DbManager) test_connection(input &DataSource, supplied ?string, ssh_secret ?string, purpose RouteUse) !string {
	d := m.deps()
	source := d.resolve_source(&d.context, input)!
	if source.duck_lake != none {
		reject_duck_lake_password(optional_text(supplied))!
		reject_duck_lake_password(optional_text(ssh_secret))!
	}
	password := if value := supplied { ?string(value.clone()) } else { m.password(&source) }
	endpoint := d.endpoint(&d.context, &source, ssh_secret, purpose)!
	defer { d.endpoint_release(&d.context, endpoint.route) }
	m.restore_sso(&source)
	spec := d.open_pool(&d.context, &endpoint.target, password, true) or {
		m.keep_sso(&source)
		original := DbError{ kind: error_kind(err), message: err.msg() }
		return d.connection_error(&d.context, &original, &source)
	}
	m.keep_sso(&source)
	mut pool := make_pool(spec, m.cell.get().services.clone())
	defer { pool.drop() }
	if pool.driver() == .jdbc {
		version := pool.spec().version.clone()
		pool.close()
		return version
	}
	query := match source.driver {
		.sqlite { "SELECT 'SQLite ' || sqlite_version()" }
		.postgres, .clickhouse { 'SELECT version()' }
		.mysql { "SELECT CONCAT(@@version_comment, ' ', VERSION())" }
		.sql_server { 'SELECT @@VERSION' }
		.oracle { "SELECT banner FROM v\$version WHERE banner LIKE 'Oracle%' AND ROWNUM = 1" }
		.snowflake { "SELECT 'Snowflake ' || CURRENT_VERSION()" }
		.jdbc { '' }
	}
	strict := pool.spec().transaction_read_only || source.external_tunnel != none || source.driver in [
		.clickhouse,
		.snowflake,
	]
	mut rows := [][]Cell{}
	if pool.driver() == .snowflake {
		mut cancel := new_cancellation_token()
		defer { cancel.drop() }
		result := pool.query(&QueryRequest{ kind: .snowflake_session, statement: query.clone(), max_rows: 1 }, &cancel) or {
			pool.close()
			if strict { return err }
			return 'Connected'
		}
		rows = result.rows.clone()
	} else {
		rows = pool.rows(&query, 1) or {
			pool.close()
			if strict { return err }
			return 'Connected'
		}
	}
	pool.close()
	mut message := first_value(&rows, 0) or { 'Connected' }
	if pool.spec().transaction_read_only {
		message += '\nRead-only queries use BEGIN READ ONLY because this endpoint rejected the startup setting.'
	}
	return message.clone()
}

pub fn (m &DbManager) run_tool(id &string, executable &string, job &DbToolJob, cancel &CancellationToken, sink &OutputSink) !ToolExit {
	basename := os.base(*executable).to_lower_ascii()
	expected := job.program.to_lower_ascii()
	if basename != expected && basename != expected + '.exe' {
		return failure(.invalid_input, '${*executable} is not ${job.program}')
	}
	source := m.source(id)!
	if source.driver != job.driver {
		return failure(.invalid_input, '${job.program} cannot connect to ${source.name}')
	}
	mut pool := m.pool(id)!
	defer { pool.drop() }
	d := m.deps()
	target := &pool.spec().target
	password := m.password(&source)
	mut prepared := d.tool_prepare(&d.context, job, executable, target, password)!
	if source.external_tunnel != none {
		prepared.env << DbProperty{ name: 'PGHOSTADDR', value: target.host.clone() }
	}
	return d.tool_run(&d.context, executable, &prepared, cancel, sink)
}

pub fn (m &DbManager) tool_preview(id &string, executable &string, job &DbToolJob) !string {
	source := m.source(id)!
	d := m.deps()
	no_password := ?string(none)
	prepared := d.tool_prepare(&d.context, job, executable, &source, no_password)!
	return d.tool_command_line(&d.context, executable, &prepared, job)
}
