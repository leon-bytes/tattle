<p align="center">
  <img src="frontend/assets/tattle-lockup-1024.png" alt="Tattle" width="420">
</p>

# Tattle

**Who is your phone talking to?** Hand someone a phone and let them open an app. A big screen fills with every company that app quietly contacts: live, in plain English, with one click to block any of them.

![The show screen: a phone in the middle, one bubble per company it contacted, sized by its lookups. AppLovin is blocked and greyed out. On the right, counters, a summary in plain words and a live feed of lookups.](docs/show-screen.png)

*A simulated session: a made-up game, real public server names, no real phone. AppLovin was blocked during the session, and the app kept trying.*

Tattle is a laptop that acts as a Wi-Fi hotspot. Nothing gets installed on the phone. It was built in one weekend at Knight Hacks IX (UCF, October 2026) by team Commit and Pray, and tested with a real iPhone on the real hotspot.

## Try it in two minutes

No phone or hotspot needed: a simulated phone plays a made-up free game into Tattle. You need Linux, Python 3.11 or newer, and git.

```sh
git clone https://github.com/leon-bytes/tattle.git
cd tattle
bash tools/demo.sh
```

Open <http://127.0.0.1:8000/> in a browser. Bubbles appear within a few seconds. Then try this:

1. **Click a bubble.** A panel says who the company is and lists every server name the phone asked for, with how often and when.
2. **Block the company** with the button at the top of that panel. The bubble turns grey and counts "blocked ×N" as the app keeps trying. The same button unblocks it.
3. **Press `S`**, type an app name and press Enter. That starts a session for that app, with a timer and a summary in plain words. `S` again stops it.
4. **Press `H`** for how it works, and **`W` twice** to wipe everything.

**What the script does:** the first run creates a private Python environment in `backend/.venv` and installs the packages into it. It needs internet that one time, and it installs nothing system-wide. Then it starts Tattle on this computer only and replays the simulated phone over and over. `Ctrl+C` stops everything.

| If the script says | Do this |
| --- | --- |
| "This needs Python 3.11 or newer" | Install a newer Python, then point the script at it: `PYTHON=python3.12 bash tools/demo.sh` |
| "Could not create backend/.venv" | On Debian or Ubuntu, install the venv package first: `sudo apt install python3-venv` |
| "The backend did not start" | Port 8000 is probably in use. Pick another: `PORT=8001 bash tools/demo.sh`, then open that port |

To start completely fresh, delete `backend/.venv` and run the script again.

## How it works

1. **The phone joins Tattle's Wi-Fi.** Tattle is a password-protected hotspot running on the laptop.
2. **Every app has to ask for an address first.** Before an app can connect to `ads.example.com`, the phone asks "where is `ads.example.com`?" That question is a DNS lookup. On Tattle's Wi-Fi, the laptop's firewall sends every DNS lookup to Tattle's sensor.
3. **The sensor answers and reports.** It gets the real answer from a public resolver (Quad9) and tells the backend which name was asked for. What the app sends afterwards goes straight to the server: Tattle never reads it.
4. **The backend names the company.** It looks the name up in an open tracker list (about 4,500 domains from Disconnect, plus a short hand-made list) and files it under a category: advertising, analytics, social, fingerprinting, content delivery, or the app's own servers. The screen gets each lookup the moment it happens.
5. **Blocking is a lie that works.** For a blocked company, the sensor answers "that name does not exist". The app can't reach those servers, and usually keeps working without them. Answers expire after 10 seconds, so a block takes effect at the app's next connection.

```
phone --Wi-Fi--> laptop
                 |- hotspot (NetworkManager), password-protected
                 |- firewall: every DNS lookup from the hotspot --> sensor
                 |- sensor (sensor/): answers the phone through a public resolver,
                 |     says "does not exist" for blocked names, reports each name
                 |- backend (backend/): name --> company and category, kept in memory,
                 |     sent live to the screen
                 '- show screen (frontend/): plain HTML, CSS and JavaScript
```

The [full diagram](docs/tattle-architecture.png) shows the set-up as it ran at the hackathon. The data passed between the parts is specified in [docs/TEAM.md](docs/TEAM.md).

## Run it with a real phone

You need a Linux laptop with NetworkManager, `iw` and `iptables`, `sudo` rights, and a Wi-Fi card that can run a hotspot. The script adds a second, virtual Wi-Fi interface for it, so the laptop can stay on its normal Wi-Fi, and the phones get their internet through the laptop.

- `box/box-up.sh` starts the hotspot (`Tattle-Demo` unless you choose another name, always with a password) and sends its DNS lookups to the sensor. `box/box-down.sh` takes it down again.
- The sensor runs on the laptop. We ran the backend in a virtual machine on the same laptop, so the laptop itself only needed `box/` and `sensor/`.
- [box/README.md](box/README.md) has the exact commands, in order, and lists what has not been tested on hardware yet.

Only an iPhone has been tested so far.

## Optional extras

None of these is needed, and the screen never waits for any of them.

- **A language model.** It guesses the servers no list knows, explains a company in a short paragraph, and writes the session summary. Its answers are marked as AI's. Any OpenAI-compatible server works, for example Ollama; we used Qwen2.5 14B Instruct. Start the demo with the server's address and a model name it lists:

  ```sh
  AI_BASE_URL=http://127.0.0.1:11434/v1 AI_MODEL=<model-name> bash tools/demo.sh
  ```

  The chip at the top right says "AI: on" once the first answer has arrived. "AI: no model" means the server answers but does not list that model name: check `<AI_BASE_URL>/models`. What the model is sent is listed under [Privacy](#privacy). More settings are in [backend/README.md](backend/README.md).
- **A database (Postgres)** keeps the history of phones you mark as your own lab phones, and nothing from anyone else's. Set `DATABASE_URL`; see "Database" in [backend/README.md](backend/README.md).
- **A privacy-label check** puts an app's App Store privacy label next to what the app actually contacted. Add the label as a small file in `data/labels/` (format in [docs/TEAM.md](docs/TEAM.md)), named after the app in lowercase with dashes: `puzzle-garden.json` for "Puzzle Garden". It shows up when a session runs under that app name. No labels ship with the repo yet.

## Privacy

- Tattle reads server names only, never content.
- What it captures stays in memory. A wipe or a restart clears it. Nothing is written to disk unless you set up the database and mark a phone as one of your own, or record a session with the sensor's `--record`.
- Phones show as "Device 1", "Device 2". A phone's own name is read only if the sensor is started with `--names`.
- We only let our own test phones join, plus people who explicitly opted in. The hotspot always had a password and an honest name.
- If the optional AI is on, the language model's server gets the server names the phone looked up, lookup counts per kind of company and for the five companies it contacted most, how long the session ran, and the app name typed for the session. It never gets the phone's name or address. During the hackathon that server was AMD's, not ours.

## What it can't see

- "Contacted" never means "sent your data". We see who was looked up, not what was said.
- We see a phone, not an app. Lookups are counted for the app someone was using at the time, and the phone's own background traffic can mix in.
- An app that brings its own encrypted DNS, connects straight to an IP address, or reuses an answer it already had gets past us.
- A block stops new connections, not ones that are already open.
- The backend has no login. Run it only on a computer and a network you control.

## What's in this repository

| Folder | What it is |
| --- | --- |
| [`sensor/`](sensor/README.md) | The DNS sensor: one Python file with one dependency. It answers the phone, blocks, and reports names |
| [`box/`](box/README.md) | Scripts that start and stop the hotspot and its firewall rules, plus the hardware checklist |
| [`backend/`](backend/README.md) | The server (Python, FastAPI): names to companies, sessions, blocking, the live feed, the pages |
| [`frontend/`](frontend/README.md) | The show screen: plain HTML, CSS and JavaScript, with no build step and nothing loaded from the internet |
| `tools/` | `demo.sh` (the two-minute demo), `fake_sensor.py` (the simulated phone), `selfcheck.py` (a full check without Wi-Fi), `build_kb.py` (rebuilds the tracker list), `try_ai.py` (tries the AI module) |
| `data/` | The tracker list (`kb.json`), our hand-made corrections (`kb_overrides.json`), the simulated session (`replays/`) and privacy labels (`labels/`) |
| `docs/` | [TEAM.md](docs/TEAM.md) (how the parts talk to each other) and [CHALLENGES.md](docs/CHALLENGES.md) (what went wrong along the way, and the AI tools we used) |

## Tests

After `tools/demo.sh` has run once, it has installed the test tools too:

```sh
backend/.venv/bin/python -m pytest backend/tests
```

The sensor's tests and the full end-to-end check (a real sensor and backend on this computer, no Wi-Fi) need the sensor's own environment, made once:

```sh
python3 -m venv sensor/.venv && sensor/.venv/bin/pip install -r sensor/requirements-dev.txt
sensor/.venv/bin/python -m pytest sensor/tests
backend/.venv/bin/python tools/selfcheck.py
```

## Credits and licences

- **Team Commit and Pray:** [leon-bytes](https://github.com/leon-bytes), [MariaSerpa479](https://github.com/MariaSerpa479) and [Dubscr](https://github.com/Dubscr), at Knight Hacks IX.
- **Our code:** MIT License, see [LICENSE](LICENSE).
- **`data/kb.json` is not covered by the MIT License.** It is derived from the [Disconnect tracking protection list](https://github.com/disconnectme/disconnect-tracking-protection) (built by `tools/build_kb.py`) and is shared under that list's licence, [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/): with credit to Disconnect, for non-commercial use only, and with changes shared under the same licence.
- Typeface: Inter, under the SIL Open Font License ([frontend/assets/fonts/LICENSE-Inter.txt](frontend/assets/fonts/LICENSE-Inter.txt)).
