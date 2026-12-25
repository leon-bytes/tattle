#!/usr/bin/env bash
# The no-hardware demo in one command. Sets up the backend's Python environment if it is missing,
# starts the backend on this machine only, and plays a simulated phone session into it, over and over.
# Ctrl+C stops both.
#
# Usage, from anywhere:  bash tools/demo.sh          On another port:  PORT=8001 bash tools/demo.sh
# Nothing is installed system-wide: the packages go into backend/.venv. The first run needs internet.

set -euo pipefail                                   # stop at the first failing command or unset variable
cd "$(dirname "$0")/.."                             # the repo root, wherever this was called from

PORT="${PORT:-8000}"
PYTHON="${PYTHON:-python3}"                         # the Python that creates the environment
VENV=backend/.venv
REQS=backend/requirements-dev.txt                   # the backend's packages plus its test tools (README, "Tests")
URL="http://127.0.0.1:$PORT"

if [ ! -x "$VENV/bin/python" ]; then
  if ! "$PYTHON" -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null; then
    echo "This needs Python 3.11 or newer as '$PYTHON'. Point PYTHON at one: PYTHON=python3.12 bash tools/demo.sh" >&2
    exit 1
  fi
  echo "Creating $VENV (first run only) ..."
  if ! "$PYTHON" -m venv "$VENV"; then
    rm -rf "$VENV"                                  # a half-made environment would be taken as ready next time
    echo "Could not create $VENV. On Debian or Ubuntu, install the python3-venv package first." >&2
    exit 1
  fi
fi

# Install when the environment is new or a requirements file changed since the last install.
stamp="$VENV/.demo-installed"
if ! cat backend/requirements.txt "$REQS" | cmp -s - "$stamp"; then
  echo "Installing the backend's packages into $VENV ..."
  "$VENV/bin/python" -m pip install --quiet --disable-pip-version-check -r "$REQS"
  cat backend/requirements.txt "$REQS" > "$stamp"
fi

backend="" sensor=""
stop() {
  trap - EXIT INT TERM
  for pid in $sensor $backend; do kill "$pid" 2>/dev/null || true; done   # TERM: the backend shuts down cleanly
  wait 2>/dev/null || true
  echo "Stopped."
}
trap stop EXIT
trap 'exit 130' INT TERM                            # Ctrl+C: exit, which runs stop

# --host 127.0.0.1: this machine only, as the backend has no login. --no-access-log: no line per request.
"$VENV/bin/python" -m uvicorn app.main:app --app-dir backend --host 127.0.0.1 --port "$PORT" --no-access-log &
backend=$!

ready=""
for _ in $(seq 80); do                              # up to 20 s for the backend to answer
  kill -0 "$backend" 2>/dev/null || break           # it exited, for example because the port is taken
  if "$VENV/bin/python" -c 'import sys, urllib.request; urllib.request.urlopen(sys.argv[1], timeout=1)' \
       "$URL/api/health" 2>/dev/null; then
    ready=1; break
  fi
  sleep 0.25
done
if [ -z "$ready" ]; then
  echo "The backend did not start. If port $PORT is taken, use another one: PORT=8001 bash tools/demo.sh" >&2
  exit 1
fi

# The simulated phone: made-up traffic with real public server names, at its original timing.
"$VENV/bin/python" tools/fake_sensor.py data/replays/demo-synthetic.jsonl --backend "$URL" --loop &
sensor=$!

echo
echo "Tattle is running. Open $URL/ in a browser."
echo "  Bubbles appear within a few seconds. Click one for its details and the Block button."
echo "  To start a session: press S, type an app name (the simulated app is a game, say Puzzle Garden), Enter."
echo "  A plain operator page: $URL/debug"
echo "Press Ctrl+C to stop."
echo

while kill -0 "$backend" 2>/dev/null && kill -0 "$sensor" 2>/dev/null; do
  sleep 1
done
echo "The backend or the simulated phone stopped on its own." >&2
exit 1
