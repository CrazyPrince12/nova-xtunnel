#!/bin/bash
# NOVA XTUNNEL - Node.js version helper (sourced by install.sh, update.sh and novaxpanel).
#
# The panel depends on better-sqlite3, a native module. Its prebuilt binaries only
# exist for some Node.js versions; on any other version npm falls back to compiling
# it from source, which fails on recent Node releases (e.g. Node 26:
# "gyp ERR! build error ... better_sqlite3.o Error 1").
#
# So we don't just check that Node is *present*: we check its *major version* and,
# if it isn't Node 20 (the version used by the tutorial), (re)install Node 20 from NodeSource.
# The systemd unit runs /usr/bin/node, which is where the NodeSource package installs it.

NODE_RECOMMENDED_MAJOR=20
NODE_SUPPORTED_MAJORS="20"

# Prints the major version of /usr/bin/node (or of `node` on PATH), empty if none.
node_major_version() {
  local bin=""
  if [[ -x /usr/bin/node ]]; then
    bin=/usr/bin/node
  elif command -v node >/dev/null 2>&1; then
    bin="$(command -v node)"
  fi
  [[ -z "$bin" ]] && return 0
  "$bin" -p 'process.versions.node.split(".")[0]' 2>/dev/null || true
}

node_is_supported() {
  local major="$1" m
  for m in $NODE_SUPPORTED_MAJORS; do
    [[ "$major" == "$m" ]] && return 0
  done
  return 1
}

# Another Node (nvm, /usr/local/bin, snap...) may shadow /usr/bin/node in this shell.
# npm must build native modules with the same Node as the systemd service (/usr/bin/node).
prefer_system_node() {
  local path_node
  path_node="$(command -v node 2>/dev/null || true)"
  if [[ -x /usr/bin/node && -n "$path_node" && "$path_node" != "/usr/bin/node" ]]; then
    echo "⚠️  Another Node.js is first in PATH: $path_node ($("$path_node" -v 2>/dev/null))."
    echo "    Using /usr/bin/node for the rest of this script (that's the one the panel service runs)."
    export PATH="/usr/bin:$PATH"
    hash -r
  fi
}

ensure_supported_node() {
  local major
  major="$(node_major_version)"

  if [[ -n "$major" ]] && node_is_supported "$major"; then
    echo "✅ Node.js already installed ($(/usr/bin/node -v 2>/dev/null || node -v)) — supported version."
    prefer_system_node
    return 0
  fi

  if [[ -z "$major" ]]; then
    echo "📦 Node.js not found → installing Node.js ${NODE_RECOMMENDED_MAJOR} (same version as the tutorial)..."
  else
    echo "⚠️  Node.js v${major} detected: the panel must run on Node.js ${NODE_RECOMMENDED_MAJOR} (better-sqlite3 fails to build on recent versions such as 24/26)."
    echo "    Supported version: ${NODE_SUPPORTED_MAJORS// /, }. Replacing it with Node.js ${NODE_RECOMMENDED_MAJOR} (same version as the tutorial)..."
    # apt refuses to downgrade on its own (e.g. 26 -> 20), so remove the current package first.
    apt-get remove -y nodejs || true
  fi

  # NodeSource's setup script removes any previous nodesource repo (node_26.x, ...) and
  # configures node_${NODE_RECOMMENDED_MAJOR}.x instead.
  curl -fsSL "https://deb.nodesource.com/setup_${NODE_RECOMMENDED_MAJOR}.x" | bash -
  apt-get install -y nodejs

  major="$(node_major_version)"
  if ! node_is_supported "$major"; then
    echo "❌ Node.js installation failed: /usr/bin/node is still v${major:-none}."
    echo "   Fix it manually, then rerun this script:"
    echo "     apt-get remove -y nodejs"
    echo "     curl -fsSL https://deb.nodesource.com/setup_${NODE_RECOMMENDED_MAJOR}.x | bash -"
    echo "     apt-get install -y nodejs"
    return 1
  fi
  echo "✅ Node.js $(/usr/bin/node -v 2>/dev/null || node -v) installed."

  prefer_system_node

  # Old node_modules compiled (or half-compiled) for the previous Node are useless now.
  if [[ -n "${PROJECT_DIR:-}" && -d "$PROJECT_DIR/node_modules" ]]; then
    echo "🧹 Removing node_modules built for the previous Node.js version..."
    rm -rf "$PROJECT_DIR/node_modules"
  fi
}
