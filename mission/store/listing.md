# Mission Control: Connect IQ store listing

Upload file: `mission/bin/MissionControl.iq`
Screenshots: `mission/store/v2/07…12` (new) and `mission/store/01-blue.png` … `06-lifesupport-red.png` (416 × 416, from the Forerunner 265 simulator)

---

## App name
Mission Control

## Type / category
Watch face

## Price
Free

## Short description (one line)
Giant retro-LCD time with a sci-fi mission-console look. Turns red at bedtime.

## Description

Mission Control turns your watch into a retro spacecraft console. The time fills the screen in big dot-matrix LCD digits, with the unlit segments glowing faintly behind them like a real instrument panel.

THE FACE
1. Huge stacked hours and minutes you can read at a glance
2. Seconds ring that fills around the edge
3. HUD bar between hours and minutes (choose what it tracks)
4. Sun by day, moon at night, and sunrise and sunset icons in between, above the hours. Or show battery stripes there instead
5. Battery stripes under the minutes: each stripe is 20% of your watch battery and fades out as it drains, with empty ones glowing faintly like the unlit LCD digits
6. Optional side gauges on the left and right edges, each showing the metric you pick
7. Under the minutes, show the date, heart rate or steps instead of the stripes if you prefer
8. Seconds ring, hour ticks only, or no ring at all

LIFE SUPPORT (touchscreen watches)
Touch and hold the face to flip to Life Support: three rows of vitals, each with a big readout and a 4 hour graph. Choose what each row shows (heart rate with a live heartbeat trace, Body Battery, stress, blood oxygen, elevation, pressure, temperature or 7 days of steps) and how it is drawn (columns, waveform or line). Hold again, or lower your wrist, to return to the time.

COLOURS
Red, Blue/White, Amber, Green, Violet, Cyan, Mono, Auto (blue by day, switching to red at your bedtime and back at your wake time), or Disco (a new colour every minute).

HUD BAR OPTIONS
Steps toward your goal, watch battery, Body Battery, or time of day.

ALWAYS-ON
On AMOLED watches the always-on screen shows only the dimmed time, with a small shift every minute to protect the display.

SIDE GAUGE OPTIONS
Watch battery, steps, Body Battery, stress, heart rate, weekly active minutes, floors or seconds.

SETTINGS
Change the colour, HUD bar, top and bottom slots, side gauges, seconds ring and Life Support rows in the Connect IQ app on your phone, or on the watch: hold UP, choose Watch Face, select Mission Control, then Customize.

Tip: to keep Mission Control on overnight, open Sleep Mode in the watch settings and set its Watch Face to your current face.

## Permissions (shown to users before install)
- **User profile:** reads your bedtime and wake time, so Auto colour turns red at bedtime.
- **Sensor history:** reads Body Battery and stress history for the HUD bar and the Life Support tab.

No data leaves the watch.

## What's new (version 3.0)
1. Battery stripes: the stripes under the minutes now show your watch battery and fade out as it drains
2. Sun by day, moon at night, with sunrise and sunset icons around them, or battery stripes above the hours
3. Under the minutes: battery stripes, the date, heart rate or steps
4. Side gauges: battery, steps, Body Battery, stress, heart rate, active minutes, floors or seconds
5. Seconds ring can be switched to hour ticks only or turned off
6. Disco colour mode: a new colour every minute
7. Life Support: pick any metric for each row, and choose columns, waveform or line graphs
8. Heart rate above 99 and other long values now fit without overlapping the graph

## What's new (first release)
First release: big LCD time, seconds ring, HUD bar, 8 colour profiles with automatic bedtime red, and the Life Support tab on touchscreen watches.

---

## Upload steps
1. Back up `~/.Garmin/ConnectIQ/developer_key.der` somewhere safe (cloud drive, USB stick). Every future update must be signed with this exact key.
2. Go to the Connect IQ developer portal (apps.garmin.com/developer) and sign in.
3. Choose **Upload an App**, and upload `MissionControl.iq` as a **new app**. Don't use the old spacetime / Sparkle listing.
4. Fill in the name, description, category (Watch Face) and price (Free) from above.
5. Add the six screenshots.
6. Submit. Garmin reviews new apps before they go live, usually within a few days, and emails you the result.

---

## Store form answers

| Field | Answer |
|---|---|
| Hero image (1440 × 720) | `hero-1440x720.png` (365 KB) |
| Category / Subcategory | Watch Faces; pick the closest digital or sci-fi subcategory offered |
| Does your app collect user data? | No (it reads health data on the watch only; nothing is sent anywhere) |
| ANT+ profiles? | No |
| Regional limits? | No |
| Cover image (500 × 500) | `cover-500x500.png` (168 KB) |
| Device icons (128 × 128)? | No |
| Screen images | `01-blue.png` … `06-lifesupport-red.png` (all under 21 KB) |
| Preview video | Leave blank |
| Public contact email | A separate address for the app, not your personal one |
| Source code URL | https://github.com/hmmnice/mission-control |
| Review notification | Yes |
| App migration (auto-add new devices) | No. New watches can have screen sizes the face has no fonts for, so add them yourself after testing |
| Monetization | No |
| Companion app / hardware URLs | Leave blank |
