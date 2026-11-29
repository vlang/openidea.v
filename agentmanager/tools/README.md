# Native wire codec generator

`generate_codecs.py` generates `../codecs_d_ownership.v` as concrete V functions. It does not
execute Rust at runtime or add a translation runtime to the application.

The checked-in `agent_model_shapes.json` contains the native typed DTO shape;
`agent_wire_metadata.json` records serde required/default/rename/skip rules from
OpenIDEA commit `37e2e250e935cbf0f8db9d00535bae027d5045f3`.

To reproduce the checked-in codecs with no upstream checkout:

```sh
python3 agentmanager/tools/generate_codecs.py
```

To refresh the field metadata from that pinned checkout before regeneration:

```sh
python3 agentmanager/tools/generate_codecs.py --upstream ../openidea-upstream
```

Use `--output /path/to/codecs_d_ownership.v` to compare a regenerated file without modifying
the checked-in file. Regeneration was verified byte-for-byte against the current
file. The custom typed 128-bit timestamp writer/reader is maintained separately
in `history_wire_d_ownership.v`, because Rust's direct typed persistence supports `u128` while
its dynamic `serde_json::Value` task-header path supports `u64` integers.

The generator handles JSON field rules and wire shapes only. Ownership, shared
state, control flow, locks, asynchronous workers, Arc/Weak lifetimes, streaming,
permission paths and persistence orchestration are native handwritten V.
