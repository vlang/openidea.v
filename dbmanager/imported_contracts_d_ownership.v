module dbmanager

// These approval implementations live in jdbc.rs/tunnel_approval.rs upstream.
// The source's embedded tests exercise the policy through these explicit
// imported contracts; this module never approves an external program itself.
pub fn (m &DbManager) approve_external_tunnel(source &DataSource) ! {
	d := m.deps()
	d.external_config(&d.context, source, m.local_external_tunnels())!
	scope := m.store_of(source)
	d.external_approval(&d.context, &scope, source, true)!
}

pub fn (m &DbManager) check_external_approval(source &DataSource) ! {
	d := m.deps()
	d.external_config(&d.context, source, m.local_external_tunnels())!
	scope := m.store_of(source)
	d.external_approval(&d.context, &scope, source, false)!
}

pub fn (m &DbManager) approve_jdbc_source(source &DataSource) ! {
	d := m.deps()
	scope := m.store_of(source)
	d.jdbc_approval(&d.context, &scope, source, true)!
}
