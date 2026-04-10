#!/bin/bash
# Quick verification script to check if cache exists but is not being used

set -e

if [ ! -d "test_cache" ]; then
    echo "Error: test_cache directory not found. Run ./test.sh first."
    exit 1
fi

echo "=== Cache Bug Verification ==="
echo ""

echo "1. Cache structure for torch:"
find test_cache/wheels-v6 -type d -name "torch" -exec sh -c 'echo "Directory: $1"; ls -lh "$1"' _ {} \;

echo ""
echo "2. Checking install.log for cache behavior:"
if [ -f "install.log" ]; then
    echo ""
    echo "   What indexes were scanned:"
    grep "Scanning index:" install.log | grep -A1 "torch" || echo "   (no torch index scan found)"

    echo ""
    echo "   Cache entries found:"
    grep "Found .* cache entries for torch" install.log || echo "   (no cache entries line found)"

    echo ""
    echo "   Was torch re-downloaded?"
    if grep -q "Identified uncached distribution: torch" install.log; then
        echo "   ❌ YES - torch was treated as uncached (BUG!)"
    else
        echo "   ✅ NO - torch was found in cache"
    fi
else
    echo "   Error: install.log not found. Run ./test.sh first."
    exit 1
fi

echo ""
echo "=== Verdict ==="
if grep -q "Scanning index: https://download.pytorch.org/whl/cu128" install.log; then
    echo "✅ pytorch-cu128 index IS being scanned - bug may be fixed!"
else
    echo "❌ pytorch-cu128 index NOT being scanned - BUG CONFIRMED"
    echo ""
    echo "Only PyPI is being scanned, even though:"
    echo "  1. pyproject.toml specifies pytorch-cu128 as the source for torch"
    echo "  2. torch was successfully downloaded from that index"
    echo "  3. Cache entries exist for torch from that index"
fi
