# Sourced as the body of a Nix writeShellApplication (Bash with strict mode).
case "${1:-}" in
  --version|-v|--help|-h|--clean) exec "$editor" "$@" ;;
esac

if [[ ! -f "$config/init.lua" && ! -f "$config/init.vim" ]]; then
  echo "nvimConfig must contain init.lua or init.vim at its root." >&2
  exit 1
fi

tmp=$(mktemp -d)
stage=
cleanup() {
  rm -rf -- "$tmp"
  if [[ -n "$stage" ]]; then rm -rf -- "$stage"; fi
}
trap cleanup EXIT
export XDG_CONFIG_HOME="$tmp"
work="$tmp/$NVIM_APPNAME"
cp -R -- "$config" "$work"
chmod -R u+rwX -- "$work"

# A missing upstream lock gets its own local copy, scoped to this snapshot.
state="${XDG_STATE_HOME:-$HOME/.local/state}/$NVIM_APPNAME"
lock="$work/lazy-lock.json"
if [[ ! -f "$config/lazy-lock.json" && -f "$state/lazy-lock.json" ]]; then
  cp -- "$state/lazy-lock.json" "$lock"
fi

# Lazy needs the LazyVim specs before its first install. Otherwise the first
# install pass can rewrite the lock before discovering the rest of the plugins.
plugins="${XDG_DATA_HOME:-$HOME/.local/share}/$NVIM_APPNAME/lazy"
bootstrap() {
  local repo=$1 name=${1##*/} rev
  [[ ! -e "$plugins/$name" ]] || return 0
  rev=$(jq -r --arg name "$name" '.[$name].commit // empty' "$lock")
  [[ -n "$rev" ]] || return 0
  if [[ ! "$rev" =~ ^[a-fA-F0-9]{40}$ ]]; then
    echo "Invalid commit for $name in lazy-lock.json" >&2
    exit 1
  fi
  mkdir -p -- "$plugins"
  # Stage on the same filesystem so another launch never sees half a checkout.
  if [[ -z "$stage" ]]; then stage=$(mktemp -d "$plugins/../.bootstrap.XXXXXXXX"); fi
  git clone --quiet --filter=blob:none --no-checkout "https://github.com/$repo.git" "$stage/$name"
  git -C "$stage/$name" checkout --quiet --detach "$rev"
  mv -T -- "$stage/$name" "$plugins/$name" || [[ -d "$plugins/$name/.git" ]]
}

if [[ -f "$lock" ]] && jq -e 'has("LazyVim")' "$lock" >/dev/null; then
  bootstrap folke/lazy.nvim
  bootstrap LazyVim/LazyVim
fi

status=0
"$editor" "$@" || status=$?

# Keep a changed lock out of the immutable source and out of the next locked run.
if [[ -f "$lock" ]] && ! cmp -s "$config/lazy-lock.json" "$lock"; then
  mkdir -p -- "$state"
  pending=$(mktemp "$state/.lazy-lock.XXXXXXXX")
  cp -- "$lock" "$pending"
  mv -f -- "$pending" "$state/lazy-lock.json"
  if [[ -f "$config/lazy-lock.json" ]]; then
    echo "Lazy changed the lock. Saved a copy at $state/lazy-lock.json" >&2
    echo "To reset the installed plugins to the original pins, run :Lazy restore on next launch." >&2
  fi
fi
exit "$status"
