#!/usr/bin/env bash
set -eu

cd "$(dirname "$0")/.."

# INVENTORY: flake.6.1
grep -q 'unit = pkgs.callPackage ./nix/checks.nix' flake.nix
grep -q 'make test' nix/checks.nix

# INVENTORY: flake.6.2
grep -q './$(TEST_ANIM)' Makefile
grep -q 'test_rotation' tests/test_anim.c

# INVENTORY: flake.7.2
grep -q 'self.checks.${pkgs.stdenv.hostPlatform.system}.unit' flake.nix

# INVENTORY: flake.7.3
grep -q 'touch $out' flake.nix

# INVENTORY: ci.2.1
grep -q -- '--offline --no-progress README.md docs' .github/workflows/docs.yml

# INVENTORY: ci.2.2
grep -q 'lycheeverse/lychee-action' .github/workflows/docs.yml

# INVENTORY: ci.2.3
grep -q -- '--offline' .github/workflows/docs.yml

# INVENTORY: ci.3.1
for placeholder in 'your-org' 'github:you/' 'TODO' 'TBD' 'coming soon' 'see defaults/schema'; do
  grep -q -- "$placeholder" .github/workflows/docs.yml
done

# INVENTORY: ci.3.2
grep -qF "printf '%s\\n' \"\$matches\"" .github/workflows/docs.yml
grep -q 'exit 1' .github/workflows/docs.yml

# INVENTORY: ci.3.6
paths="README.md"
if [ -d docs ]; then
  paths="$paths docs"
fi
matches=$(grep -RInE --exclude-dir=notes \
  'your-org|github:you/|TODO|TBD|coming soon|see defaults/schema' $paths || true)
test -z "$matches"

echo "invariant tests passed"
