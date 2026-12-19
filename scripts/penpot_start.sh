#!/usr/bin/env bash
# Start the Colima engine (if needed) and the Penpot containers.
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

PENPOT_DIR="${PENPOT_DIR:-$HOME/penpot}"
COMPOSE_FILE="docker-compose.yaml"

if [ ! -f "$PENPOT_DIR/$COMPOSE_FILE" ]; then
  echo "Can't find $PENPOT_DIR/$COMPOSE_FILE" >&2
  echo "Set PENPOT_DIR to the folder that contains it, or move the script's target." >&2
  exit 1
fi

if colima status >/dev/null 2>&1; then
  echo "Colima is already running."
else
  echo "Starting Colima..."
  colima start --cpu 4 --memory 6
fi

cd "$PENPOT_DIR"
echo "Starting Penpot..."
docker compose -p penpot -f "$COMPOSE_FILE" up -d

echo
echo "Penpot is starting. Open http://localhost:9001 (give it a minute on first boot)."