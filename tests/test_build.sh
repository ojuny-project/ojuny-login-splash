#!/usr/bin/env bash
set -eu

cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

make clean >/dev/null

# INVENTORY: build.1.3
make >/dev/null
test -d build

# INVENTORY: build.1.1
test -x build/ojuny-login-splash

# INVENTORY: build.2.2
nm -g --defined-only build/ojuny-login-splash | grep -q 'zwlr_layer_shell_v1'

# INVENTORY: build.4.5
if make -Bn test | grep -q 'gen-assets.py'; then
  echo "make test must not require generated assets" >&2
  exit 1
fi

# INVENTORY: build.9.6
make -Bn build/test_anim >"$work/anim-link"
grep -q 'tests/test_anim.c src/anim.c src/util.c' "$work/anim-link"

# INVENTORY: build.4.1
make test >"$work/test-output" 2>&1
anim_line=$(grep -n 'anim tests passed' "$work/test-output" | cut -d: -f1)
args_line=$(grep -n 'args tests passed' "$work/test-output" | cut -d: -f1)
test "$anim_line" -lt "$args_line"

# INVENTORY: build.4.3
grep -q 'anim tests passed' "$work/test-output"
grep -q 'args tests passed' "$work/test-output"

# INVENTORY: build.9.5
./build/test_anim | grep -qx 'anim tests passed'

# INVENTORY: build.10.9
./build/test_args | grep -qx 'args tests passed'

# INVENTORY: build.4.4
env -u WAYLAND_DISPLAY ./build/test_anim >/dev/null
env -u WAYLAND_DISPLAY ./build/test_args >/dev/null

# INVENTORY: cli.4.2
set +e
./build/ojuny-login-splash --fade 0 >"$work/fade-out" 2>"$work/fade-err"
status=$?
set -e
test "$status" -eq 2
test ! -s "$work/fade-out"
grep -q 'usage: ojuny-login-splash \[options\]' "$work/fade-err"

# INVENTORY: build.5.2
make -n integration | grep -q 'bash tests/integration.sh build/ojuny-login-splash'

# INVENTORY: build.6.2
env -u FONT make -n assets DEJAVU_FONT=/tmp/DejaVuSans.ttf |
  grep -qF -- '--font "/tmp/DejaVuSans.ttf"'

# INVENTORY: build.6.1
make assets >/dev/null
test -f build/assets/meta

# INVENTORY: build.6.4
find build/assets -maxdepth 1 -type f -printf '%f\n' | sort >"$work/assets"
printf 'logo.rgba\nmeta\ntext.rgba\ntips.meta\n' >"$work/assets-expected"
cmp "$work/assets-expected" "$work/assets"

# INVENTORY: build.7.1
make clean >/dev/null
test ! -e build

# INVENTORY: build.7.2
make clean >/dev/null

echo "build tests passed"
