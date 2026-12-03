#!/bin/bash
# NOVA XTUNNEL - bootstrap script
#
# Installation (première fois) OU mise à jour (fois suivantes) — même commande :
#
#   curl -fsSL https://raw.githubusercontent.com/CrazyPrince12/nova-xtunnel/main/bootstrap.sh | sudo bash
#
# Another repository can be used without editing this file:
#   NOVA_REPO_URL=https://github.com/<user>/<repo>.git bash bootstrap.sh
#
set -e

DEFAULT_REPO_URL="https://github.com/CrazyPrince12/nova-xtunnel.git"
REPO_URL="${NOVA_REPO_URL:-$DEFAULT_REPO_URL}"
# Installs made before the switch to this repository still track the original upstream.
LEGACY_REPO_PATTERN="NOSTRA-DevOps/nova-xtunnel"
INSTALL_DIR="/opt/nova-x-tunnel"

if [[ $EUID -ne 0 ]]; then
  echo "Error: This script must be run as root (sudo)."
  exit 1
fi

echo "=================================================="
echo " NOVA XTUNNEL - bootstrap"
echo "=================================================="

# ---------- 1. Clone (première fois) ou pull (mise à jour) ----------
if ! command -v git >/dev/null 2>&1; then
  echo "📦 Installation de git..."
  apt-get update -y
  apt-get install -y git
fi

if [ -d "$INSTALL_DIR/.git" ]; then
  echo "🔄 Repository already present in $INSTALL_DIR — updating (git pull)..."

  # Point an older install (cloned from the original upstream) at this repository, so it
  # receives the updates published here. An explicit NOVA_REPO_URL always wins.
  CURRENT_URL="$(git -C "$INSTALL_DIR" remote get-url origin 2>/dev/null || true)"
  if [[ "$CURRENT_URL" != "$REPO_URL" ]] && { [[ "$CURRENT_URL" == *"$LEGACY_REPO_PATTERN"* ]] || [[ -n "${NOVA_REPO_URL:-}" ]]; }; then
    echo "🔁 Switching update source: ${CURRENT_URL:-none} → $REPO_URL"
    git -C "$INSTALL_DIR" remote set-url origin "$REPO_URL" 2>/dev/null \
      || git -C "$INSTALL_DIR" remote add origin "$REPO_URL"
  fi

  # npm rewrites this file during installs; restore it so it can't block the pull.
  git -C "$INSTALL_DIR" checkout -- web-panel/package-lock.json 2>/dev/null || true

  if ! git -C "$INSTALL_DIR" pull --ff-only origin main; then
    echo "❌ git pull failed (local changes or diverging history in $INSTALL_DIR)."
    echo "   Inspect with: cd $INSTALL_DIR && git status"
    exit 1
  fi
  MODE="update"
else
  echo "📥 Cloning repository into $INSTALL_DIR..."
  git clone "$REPO_URL" "$INSTALL_DIR"
  MODE="install"
fi

cd "$INSTALL_DIR"

# ---------- 2. Panel terminal ----------
if [ -x /usr/local/bin/menu ]; then
  echo "🔄 Terminal panel already installed → minor update (menu.sh only)."
  bash terminal-panel/update.sh
else
  echo "📥 Terminal panel missing → complete installation."
  bash terminal-panel/install.sh
fi

# ---------- 3. Panel web (optionnel) ----------
if [ -r /dev/tty ]; then
  read -r -p "👉 Install/update the web panel too? (y/n): " DO_WEB < /dev/tty
else
  echo "⚠️  No interactive terminal detected (non-interactive execution) — web panel skipped."
  echo "    Rerun with 'bash web-panel/deploy/install.sh --domain <your-domain>' to install it."
  DO_WEB="n"
fi

if [[ "$DO_WEB" =~ ^[oOyY] ]]; then
  if systemctl list-unit-files 2>/dev/null | grep -q "^novaxpanel.service"; then
    echo "🔄 Web panel already installed → update (code + restart)."
    bash web-panel/update.sh
  else
    
    if [ -r /dev/tty ]; then
      read -r -p "👉 Domain name for the web panel (e.g., panel.yourdomain.com), or leave empty for auto-detection: " DOMAIN < /dev/tty
    else
      DOMAIN=""
    fi

    bash web-panel/deploy/install.sh --domain "$DOMAIN"
  fi
fi

bash terminal-panel/nostra.sh

echo "=================================================="
echo " ✅ Completed (mode: $MODE)."
echo "    Terminal panel : type 'menu'"
if [ -x /usr/local/bin/novaxpanel ]; then
  echo "    Web panel (maintenance) : type 'novaxpanel'"
fi
echo "    Local repository    : $INSTALL_DIR"
echo "=================================================="