Claude
Claude Desktop (macOS), Connected
Colima is a free, open-source tool that runs Docker containers on macOS (and Linux) without Docker Desktop. The name comes from “Container on Lima.”

Why it’s needed on a Mac: Docker containers are a Linux feature, and macOS can’t run them natively. Something has to run a small hidden Linux virtual machine, and the Docker engine runs inside it. Docker Desktop does this with a GUI app. Colima does the same job from the command line, using a VM tool called Lima underneath.

What it does for you:

colima start boots the Linux VM and runs the Docker engine in it.
Your docker CLI (the one Homebrew installed) then talks to that engine automatically.
colima stop shuts it down and frees the RAM. colima status shows whether it’s running.
Why I suggested it:

It installs entirely through Homebrew, which fits your setup.
It’s lightweight and has no GUI.
It has no licensing restrictions. Docker Desktop requires a paid subscription for larger companies, though that likely doesn’t apply to you.
Trade-offs:

It’s a community project, not an official Docker product, so support is thinner.
You have to remember to colima start after a reboot, since it doesn’t launch automatically. You can set that up with brew services start colima.
The --cpu 4 --memory 6 flags are the VM’s resource allocation. That memory is reserved for the VM while it runs.
If you’d rather have a GUI app that handles the engine and starts on login, OrbStack (brew install --cask orbstack) or Docker Desktop are the alternatives I mentioned earlier. Either works with Penpot’s compose file the same way.

how do i restart penpot server after reboot or stop it when i need?

Checking which services restart after reboot
After a reboot, start the engine first, then Penpot:

bash
colima start --cpu 4 --memory 6    # later runs reuse your saved settings, so plain `colima start` also works
cd ~/penpot
docker compose -p penpot -f docker-compose.yaml up -d
The compose file uses restart: always on its services (visible in the admin-console example in the docs), so the containers will probably come back on their own once Colima is running. Running up -d anyway is harmless and makes sure everything is up. Then open http://localhost:9001.

To stop Penpot:

bash
cd ~/penpot
docker compose -p penpot -f docker-compose.yaml down
This removes the containers but keeps your data. Designs and uploads live in Docker volumes and survive down.

If you also want to free the RAM held by the VM:

bash
colima stop
Things to avoid and alternatives:

Don’t add -v to down. docker compose ... down -v deletes the volumes, which means all your Penpot data.
Pause instead of removing: docker compose -p penpot -f docker-compose.yaml stop stops the containers without removing them. Resume with start in place of up -d.
Check status: docker compose -p penpot ps shows which Penpot containers are running. colima status shows whether the engine is up.
Optional: start Colima automatically at login

bash
brew services start colima
With that, Colima starts at login and the Penpot containers should follow via restart: always, so Penpot would be available after every reboot without any commands. The downside is that the VM’s RAM stays reserved all the time. To undo it, run brew services stop colima.

i'd like to have these start and stop commands as shell scipts

Created 2 files, shared 2 files
I’ve made two scripts for you, penpot-start.sh and penpot-stop.sh. I haven’t run them, since they need your Mac’s Terminal.

Setup (one time). Put both files in ~/penpot (or anywhere else) and make them executable:

bash
cd ~/penpot
chmod +x penpot-start.sh penpot-stop.sh
Usage

./penpot-start.sh starts Colima if it isn’t running, then brings up Penpot. Open http://localhost:9001 afterwards.
./penpot-stop.sh stops the Penpot containers. Your data is kept.
./penpot-stop.sh --all also stops Colima, which frees the VM’s RAM.
Details

Both scripts look for docker-compose.yaml in ~/penpot by default. If you keep it elsewhere, run them as PENPOT_DIR=/some/path ./penpot-start.sh.
They add Homebrew’s folders to PATH, so they also work when launched from outside a normal shell session.
The Colima settings (--cpu 4 --memory 6) are the same as before. They only apply when the VM is created from scratch or restarted.
The stop script never deletes volumes.
To run the scripts from anywhere, you can add aliases to ~/.zshrc, for example alias penpot-start='~/penpot/penpot-start.sh'.

Penpot start
SH
Penpot stop
SH



Claude is AI and can make mistakes.
Penpot stop · SH
#!/usr/bin/env bash
# Stop the Penpot containers. Your data is kept (volumes are NOT deleted).
# Usage:
#   ./penpot-stop.sh          stop Penpot only
#   ./penpot-stop.sh --all    stop Penpot and the Colima engine (frees the VM's RAM)
set -euo pipefail
 
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
 
PENPOT_DIR="${PENPOT_DIR:-$HOME/penpot}"
COMPOSE_FILE="docker-compose.yaml"
 
if colima status >/dev/null 2>&1; then
  if [ -f "$PENPOT_DIR/$COMPOSE_FILE" ]; then
    cd "$PENPOT_DIR"
    echo "Stopping Penpot..."
    docker compose -p penpot -f "$COMPOSE_FILE" down
  else
    echo "Can't find $PENPOT_DIR/$COMPOSE_FILE, skipping compose down." >&2
  fi
else
  echo "Colima isn't running, so Penpot isn't either."
fi
 
if [ "${1:-}" = "--all" ]; then
  echo "Stopping Colima..."
  colima stop
fi
 
echo "Done."
 
Claude finished the response
