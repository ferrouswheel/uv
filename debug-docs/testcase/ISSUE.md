# Bug Report: Explicit Index Cache Lookup Failure

## Summary

Packages downloaded from explicit indexes (`explicit = true` in `[[tool.uv.index]]`) are not found
during cache lookups on subsequent installs, causing them to be re-downloaded every time despite
being cached.

## Reproduction

See [README.md](README.md) for detailed reproduction steps.

**Quick reproduction:**

```bash
cd debug-docs/testcase
./test.sh
./verify-bug.sh
```

## Expected Behavior

When a package is:

1. Downloaded from an explicit index (e.g., `pytorch-cu128`)
2. Cached successfully
3. Requested again in a subsequent install

The cache lookup should:

- Scan all relevant indexes including explicit ones
- Find the cached entry
- Use it instead of re-downloading

## Actual Behavior

The cache lookup only scans the default PyPI index, not the explicit indexes from the project
configuration. This causes:

- Cache miss for packages from explicit indexes
- Re-download on every install
- Cache bloat from duplicate copies

## Root Cause

In `crates/uv-installer/src/plan.rs`, when the `RegistryWheelIndex` is created (line 68), it
receives `index_locations` that doesn't include explicit indexes in `allowed_indexes()`.

The flow:

1. **Resolver**: Has access to all indexes (including explicit ones) → resolution succeeds
2. **Planner**: Receives resolution but `index_locations` only includes default index
3. **Cache lookup** (`RegistryWheelIndex::index()`): Only scans indexes from
   `index_locations.allowed_indexes()` → misses explicit index entries

From debug logs:

```
DEBUG Indexing package: torch
DEBUG   Scanning index: https://pypi.org/simple
DEBUG   Found 0 cache entries for torch
```

But cache actually contains: `wheels-v6/index/<hash>/torch/torch-2.8.0+cu128...whl`

## Impact

**Severity: High** for users with explicit indexes (PyTorch, other ML frameworks)

- Unnecessary re-downloads (wastes bandwidth and time)
- Cache bloat: Multiple copies of large packages (e.g., 8 × 1.7GB torch = 13.6GB)
- Slower installs

## Environment

- uv version: main branch
- Python: 3.12
- OS: Linux
- Minimal reproduction: Uses PyTorch index (common use case)

## Suggested Fix

The `index_locations` passed to the planner should include all indexes that were used during
resolution, not just the default index.

Possible fix locations:

1. `crates/uv/src/commands/pip/install.rs` or `sync.rs` - where planner is invoked
2. Ensure `index_locations` passed to `Planner::build()` includes explicit indexes
3. Or `RegistryWheelIndex` should receive full index configuration from the project

## Related Code

- `crates/uv-installer/src/plan.rs:68` - RegistryWheelIndex creation
- `crates/uv-distribution/src/index/registry_wheel_index.rs:111` - Index scanning loop
- `crates/uv-distribution-types/src/index_locations.rs` - IndexLocations implementation
