#!/bin/bash
set -e

echo "=== Explicit Index Cache Bug Test Case ==="
echo ""

# Clean environment
echo "1. Cleaning environment..."
rm -rf test_cache test_venv install.log
mkdir -p test_cache

echo ""
echo "2. First install (will download torch)..."
UV_CACHE_DIR=test_cache cargo run --quiet -- venv test_venv --python 3.12
echo "   Installing with cache: test_cache"
UV_CACHE_DIR=test_cache cargo run --quiet -- pip install --python test_venv/bin/python ".[torch]"

echo ""
echo "3. Checking cache contents..."
echo "   Torch cache entries:"
find test_cache/wheels-v6 -name "*torch*.http" -o -name "*torch*.msgpack" | head -5

echo ""
echo "4. Removing venv (keeping cache)..."
rm -rf test_venv

echo ""
echo "5. Second install with debug logging..."
UV_CACHE_DIR=test_cache cargo run --quiet -- venv test_venv --python 3.12
echo "   Running with RUST_LOG to show cache lookup..."
UV_CACHE_DIR=test_cache \
RUST_LOG=uv_distribution::index::registry_wheel_index=debug,uv_installer=debug \
cargo run --quiet -- pip install --python test_venv/bin/python ".[torch]" 2>&1 | tee install.log

echo ""
echo "=== Analysis ==="
echo ""
echo "Looking for cache lookup of torch:"
grep "Indexing package: torch" install.log -A10 || echo "No debug output found"

echo ""
echo "Expected: Should scan pytorch-cu128 index and find cached torch"
echo "Actual:   Check if it only scans https://pypi.org/simple"
echo ""
echo "If the bug is present, you'll see:"
echo "  - 'Scanning index: https://pypi.org/simple' only"
echo "  - 'Found 0 cache entries for torch' (even though cache has it)"
echo "  - 'Identified uncached distribution: torch==2.8.0+cu128' (re-download)"
