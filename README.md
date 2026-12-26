# Mission Control

A retro-LCD, sci-fi mission-console watch face for Garmin watches (Connect IQ).

**[Get it on the Connect IQ Store](https://apps.garmin.com/apps/a659e8f6-6144-4d80-b925-2d50656788cd)**

![Mission Control](mission/store/hero-1440x720.png)

- Giant stacked dot-matrix LCD time with faint unlit "88" segments
- Seconds ring (or hour ticks only, or off) and a HUD bar (steps / battery / Body Battery / time of day)
- Top slot: sun by day, moon at night, sunrise and sunset icons, or battery stripes
- Battery stripes under the minutes: each stripe is 20% and fades as the battery drains; or show the date, heart rate or steps
- Side gauges: battery, steps, Body Battery, stress, heart rate, weekly active minutes, floors or seconds
- 9 colour profiles, including **Auto** (blue by day, red from bedtime to wake time) and **Disco** (a new colour every minute)
- **Life Support** tab on touchscreen watches: touch and hold the face for three rows of vitals over the last 4 hours. Each row can show heart rate, Body Battery, stress, blood oxygen, elevation, pressure, temperature or 7 days of steps, drawn as columns, a waveform or a line
- AMOLED always-on mode: dimmed time only, with a burn-in shift every minute
- 117 watches: round AMOLED (360–466 px) and round MIP (218–280 px)

## Version 3.0

| | | | |
|---|---|---|---|
| ![](mission/store/v2/07-v2-sun-battery-blue.png) | ![](mission/store/v2/09-v2-moon-red.png) | ![](mission/store/v2/10-v2-sunset-gauges-cyan.png) | ![](mission/store/v2/11-v2-lifesupport-blue.png) |

![](mission/store/v2/12-v2-lifesupport-violet.png)

## Layout

| Path | What |
|---|---|
| `mission/source/` | Monkey C: `MissionView.mc` (face), `Vitals.mc` (Life Support tab), `MissionApp.mc` (settings menu, hold gesture) |
| `mission/resources*/` | Strings, settings and BMFont digit fonts; `resources-round-WxW/` holds the fonts for each screen size |
| `mission/store/` | Store listing text, screenshots, hero and cover images |
| `design/export_mission.py` | Generates the LCD digit fonts for every screen size |
| `design/render_store_art.py` | Builds the hero and cover images from the screenshots |
| `tools/ciq-gui/` | Docker image for the Connect IQ simulator and SDK Manager on Linux distros without webkit2gtk-4.0 |

## Build

Needs the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and a developer key.

```bash
cd mission
monkeyc -d fr265 -f monkey.jungle -o bin/Mission.prg -y /path/to/developer_key.der -w
```

Store package for every supported watch:

```bash
monkeyc -e -r -f monkey.jungle -o bin/MissionControl.iq -y /path/to/developer_key.der
```

Run in the simulator (on Linux, via the container): `CIQ_DETACH=1 tools/ciq-gui/run.sh simulator`, then `monkeydo bin/Mission.prg fr265`.

## Regenerating fonts

```bash
pip install pillow numpy
python3 design/export_mission.py
```

The label font is generated from [Cozette](https://github.com/slavfox/Cozette) (MIT), expected at `~/.local/share/fonts/CozetteVector.ttf`. The slot numbers use Tektur (OFL, Google Fonts) from `design/fonts/`. `render_store_art.py` uses Chakra Petch and Share Tech Mono (both OFL, Google Fonts) from `design/fonts/`.

## Licence

MIT
