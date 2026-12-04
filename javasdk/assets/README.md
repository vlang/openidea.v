# Embedded Java archives

These six application-owned JARs are copied byte-for-byte from
[`l0ng-ai/openidea@37e2e250e935cbf0f8db9d00535bae027d5045f3`](https://github.com/l0ng-ai/openidea/tree/37e2e250e935cbf0f8db9d00535bae027d5045f3/java).
They are the exact assets included by the selected
[`crates/ide-sdk/src/java.rs`](https://github.com/l0ng-ai/openidea/blob/37e2e250e935cbf0f8db9d00535bae027d5045f3/crates/ide-sdk/src/java.rs).
Their source/build trees are identified by `upstream_path` in
[`provenance.json`](provenance.json). The upstream Apache-2.0 license and notices
are retained in the repository's [LICENSE](../../LICENSE),
[NOTICE](../../NOTICE) and [THIRD_PARTY_LICENSES.md](../../THIRD_PARTY_LICENSES.md).

The port embeds the original archives rather than rebuilding them. Archive
entry order, compression and metadata participate in the source's exact-byte
installation checks and Java build version. The pinned Java build archive's
FNV-1a version is `92cc5db683b0c231`.

`provenance.json` records each original Git blob identity, SHA-256, byte count
and archive entry count. Verify every payload from the repository root with:

```sh
python3 javasdk/assets/verify_assets.py
```

This check also reads every archive entry and verifies its CRC. Native runtime
regressions exercise the embedded bytes through the translated installation
functions. No network download or Java compilation is needed at build time.
