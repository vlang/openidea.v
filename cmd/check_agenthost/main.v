module main

import agenthost

fn main() {
	request := agenthost.InstallRemoteSkillRequest{ owner: 'owner', repo: 'repo', tree_sha: 'reviewed' }
	copy := request.clone()
	assert request.tree_sha == copy.tree_sha
}
