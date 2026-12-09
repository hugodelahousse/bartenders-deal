Reference images for `scripts/test --strict-snapshots` (see `renderSnapshot` in
`SnapshotConfig.swift`). Empty on purpose: by default snapshot tests render to
`artifacts/snapshots/` and don't compare pixels. Kept so `Package.swift`'s `exclude` stays valid.
