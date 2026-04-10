# Test Case: Explicit Index Cache Lookup Failure

## Bug Description

When using an explicit index (`explicit = true`) in `pyproject.toml`, packages downloaded from that
index are not found during cache lookups on subsequent installs, causing them to be re-downloaded
every time.

## Reproduction Steps

### 1. Clean Environment

```bash
# From the uv repository root
cd debug-docs/testcase

# Create fresh cache and venv
rm -rf test_cache test_venv
mkdir test_cache
```

### 2. First Install (Downloads torch)

```bash
UV_CACHE_DIR=test_cache uv venv test_venv --python 3.12
UV_CACHE_DIR=test_cache uv pip install --python test_venv/bin/python ".[torch]" -v
```

**Expected**: Downloads torch-2.8.0+cu128 from pytorch-cu128 index **Result**: ✅ Downloads and
caches successfully

### 3. Second Install (Should use cache)

```bash
# Remove venv but keep cache
rm -rf test_venv
UV_CACHE_DIR=test_cache uv venv test_venv --python 3.12

# Run with debug logging
UV_CACHE_DIR=test_cache \
RUST_LOG=uv_distribution::index::registry_wheel_index=debug,uv_installer=debug \
uv pip install --python test_venv/bin/python ".[torch]" -v 2>&1 | tee install.log

# Check for the bug
grep "Indexing package: torch" install.log -A5
```

**Expected**: Should find torch in cache and use it **Actual Bug**: ❌ Cache lookup only scans PyPI,
not pytorch-cu128 index

## Debug Output Showing the Bug

Look for this pattern in the logs:

```
DEBUG Indexing package: torch
DEBUG   Scanning index: https://pypi.org/simple
DEBUG   Found 0 cache entries for torch          ← BUG: Doesn't scan pytorch index!
DEBUG   No cache entries found for torch
DEBUG Identified uncached distribution: torch==2.8.0+cu128
```

**But the cache actually contains** torch in `test_cache/wheels-v6/index/<hash>/torch/`!

## Expected Behavior

The cache lookup should scan **both**:

1. `https://pypi.org/simple` (default index)
2. `https://download.pytorch.org/whl/cu128` (explicit pytorch-cu128 index)

And should output:

```
DEBUG Indexing package: torch
DEBUG   Scanning index: https://pypi.org/simple
DEBUG   Scanning index: https://download.pytorch.org/whl/cu128  ← Should scan this!
DEBUG   Found 1 cache entries for torch
    - torch-2.8.0+cu128-cp312-cp312-manylinux_2_28_x86_64.whl from https://download.pytorch.org/whl/cu128
DEBUG   Cache entry #1: torch-2.8.0+cu128-cp312-cp312-manylinux_2_28_x86_64.whl from index: https://download.pytorch.org/whl/cu128
DEBUG   -> Match found!
DEBUG Registry requirement already cached: torch==2.8.0+cu128
```

## Root Cause

In `crates/uv-installer/src/plan.rs`, the `RegistryWheelIndex` is created with `index_locations`
that only includes the default PyPI index, not the explicit indexes from the project configuration.

The explicit indexes are available during resolution but are not propagated to the planner's
`index_locations.allowed_indexes()`.

## Impact

- Packages from explicit indexes are re-downloaded on every install
- Cache bloat: Multiple copies of the same package accumulate (e.g., 8 copies of torch-2.8.0+cu128 @
  1.7GB each = 13.6GB wasted)
- Slower installs due to unnecessary network downloads

## Workaround

None currently known. Setting `explicit = false` is not a valid workaround as it affects resolution
behavior.

## Environment

- uv version: main branch (as of 2026-04-10)
- Python: 3.12
- OS: Linux
- Package: torch-2.8.0+cu128 from PyTorch index
