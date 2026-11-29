module main
import agentmanager
fn main() {
 p := agentmanager.AgentPrompt{text: "hello"}
 q := p.clone()
 assert p.text == q.text
 e := agentmanager.AgentEntry(agentmanager.AgentEntryAgent{text: "text"})
 f := e.clone()
 assert f is agentmanager.AgentEntryAgent
}
