#!/bin/bash
set -e

echo "=== Testing uv sync with explicit index ==="
echo ""

# Clean environment
echo "1. Cleaning environment..."
rm -rf test_cache_sync test_venv install-sync.log
mkdir -p test_cache_sync

echo ""
echo "2. First sync (will download torch)..."
UV_CACHE_DIR=test_cache_sync cargo run --quiet -- venv test_venv --python 3.12
UV_CACHE_DIR=test_cache_sync cargo run --quiet -- sync --python test_venv/bin/python --extra torch

echo ""
echo "3. Checking cache contents..."
echo "   Torch cache entries:"
find test_cache_sync/wheels-v6 -name "*torch*.http" -o -name "*torch*.msgpack" | head -5

echo ""
echo "4. Removing venv (keeping cache)..."
rm -rf test_venv

echo ""
echo "5. Second sync with debug logging..."
UV_CACHE_DIR=test_cache_sync cargo run --quiet -- venv test_venv --python 3.12
UV_CACHE_DIR=test_cache_sync \
RUST_LOG=uv_distribution::index::registry_wheel_index=debug,uv_installer=debug \
cargo run --quiet -- sync --python test_venv/bin/python --extra torch 2>&1 | tee install-sync.log

echo ""
echo "=== Analysis ==="
echo ""
echo "Looking for cache lookup of torch:"
grep "Indexing package: torch" install-sync.log -A10 || echo "No debug output found"
