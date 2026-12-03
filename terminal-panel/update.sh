#!/bin/bash
set -e

if [[ $EUID -ne 0 ]]; then
   echo "Error: This script must be run as root."
   exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Mise à jour de NOVA X Tunnel (panel terminal)..."
cp "$SCRIPT_DIR/menu.sh" /usr/local/bin/menu
chmod +x /usr/local/bin/menu

# Apply runtime component updates shipped with this version (e.g. a new limiter /
# bandwidth counter) right away instead of waiting for the next time someone opens
# `menu`. Non-disruptive: active SSH sessions and tunnels are not touched.
echo "Applying runtime component updates (limiter)..."
bash /usr/local/bin/menu --sync-runtime || echo "⚠️ Runtime sync failed — open 'menu' once to apply it."


echo "✅ Command menu updated. You can now run 'menu' from any terminal to access the NOVA X Tunnel panel."

