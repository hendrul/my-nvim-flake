#!/usr/bin/env bash
# Run from a checkout. These fixtures do not download or execute any plugins.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
root=$(cd "$root" && pwd -P)
export XDG_DATA_HOME="$root/data" XDG_STATE_HOME="$root/state"
export TEST_OUT="$root/observed"
mkdir "$root/a" "$root/b" "$root/c" "$root/unlocked"
cat > "$root/a/init.lua" <<'LUA'
local dir = vim.fn.stdpath("config")
local lock = dir .. "/lazy-lock.json"
local first = vim.fn.filereadable(lock) == 0
if first then vim.fn.writefile({ "{}" }, lock) end
vim.fn.writefile({
  vim.env.NVIM_APPNAME,
  dir,
  vim.fn.stdpath("data"),
  tostring(first),
  vim.fn.argv(0),
  tostring(vim.fn.filewritable(lock)),
}, vim.env.TEST_OUT)
LUA
for name in b c unlocked; do cp "$root/a/init.lua" "$root/$name/"; done
echo '-- change unrelated to plugins' >> "$root/b/init.lua"
echo '{}' > "$root/a/lazy-lock.json"
cp "$root/a/lazy-lock.json" "$root/b/"
echo '{"example":{"branch":"main","commit":"abcdef"}}' > "$root/c/lazy-lock.json"

run() {
  rm -f "$TEST_OUT"
  nix run --override-input nvimConfig "path:$root/$1" . -- --headless -i NONE '+qa!' 'a file.txt'
  test ! -e "$(sed -n '2p' "$TEST_OUT")"
  test "$(sed -n '5p' "$TEST_OUT")" = 'a file.txt'
  test "$(sed -n '6p' "$TEST_OUT")" = 1
  profile=$(sed -n '1p' "$TEST_OUT")
  test -n "$profile"
}

run a
a=$profile
test "$a" = "nvim-$(nix hash file --type sha256 --base16 "$root/a/lazy-lock.json")"
run b
test "$profile" = "$a"
test "$(sed -n '3p' "$TEST_OUT")" = "$XDG_DATA_HOME/$a"
run c
test "$profile" != "$a"
run unlocked
u=$profile
[[ $u = nvim-src-* ]]
test "$(sed -n '4p' "$TEST_OUT")" = true
run unlocked
test "$profile" = "$u"
test "$(sed -n '4p' "$TEST_OUT")" = false
test ! -e "$root/unlocked/lazy-lock.json"
echo "Profile selection, writable copy, arguments, cleanup and fallback lock passed."
