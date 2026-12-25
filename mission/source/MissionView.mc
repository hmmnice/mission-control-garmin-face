import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.Weather;
import Toybox.WatchUi;

// Big stacked retro-LCD time over a seconds ring, HUD bar, moon and mission stripes.
// Laid out for 416 px and scaled to the screen (fonts come per resolution from resources-round-*).
// Palettes: [lit digits, accent (ghost / halo / decor), star]; index = Colour setting (2 = Auto)
const PALETTES = [
    [0xFF5C46, 0xBE241A, 0xC8281E],     // 0 red
    [0xECF2FF, 0x4096FF, 0xAAC8FF],     // 1 blue / white
    null,                               // 2 auto: blue by day, red at bedtime
    [0xFFC870, 0xD2821E, 0xE6A050],     // 3 amber
    [0xB4FFC8, 0x22B45A, 0x78DC96],     // 4 green phosphor
    [0xEADCFF, 0x9A6BFF, 0xC4AAFF],     // 5 violet
    [0xD8FAFF, 0x14AFC8, 0x8CE6F0],     // 6 cyan
    [0xF2F2F2, 0x8C8C8C, 0xBEBEBE]      // 7 mono
];
const THEME_AUTO = 2;
const THEME_DISCO = 8;

class MissionView extends WatchUi.WatchFace {

    private var _big, _glow, _tiny;
    private var _sunHour as Number = -1;
    private var _sunrise as Number = 7 * 3600, _sunset as Number = 19 * 3600;
    private var _tab as Number = 0;          // 0 = time, 1 = life support (touch and hold to switch)
    private var _vitals as Vitals = new Vitals();
    private var _c as Number = 208;          // screen centre
    private var _k as Float = 1.0;           // screen width / 416
    private var _sleeping as Boolean = false;
    private var _sec as Number = 0;
    private var _ox as Number = 0;
    private var _oy as Number = 0;
    private var _starX as Array = [], _starY as Array = [], _starB as Array = [];

    function initialize() {
        WatchFace.initialize();
        var w = System.getDeviceSettings().screenWidth;
        _c = w / 2;
        _k = w / 416.0;
        // fixed starfield on the LCD grid (LCG so it never changes between updates)
        var seed = 21;
        for (var i = 0; i < 140; i++) {
            seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
            var x = (seed % 100 + 4) * 4;
            seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
            var y = (seed % 100 + 4) * 4;
            seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
            var b = (seed % 1000) / 1000.0;
            b = b * b * b;
            var dx = x - 208, dy = y - 208;
            if (dx * dx + dy * dy < 200 * 200) {
                _starX.add((_c + dx * _k).toNumber());
                _starY.add((_c + dy * _k).toNumber());
                _starB.add(b);
            }
        }
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _big = WatchUi.loadResource(Rez.Fonts.Big);
        _glow = WatchUi.loadResource(Rez.Fonts.BigGlow);
        _tiny = WatchUi.loadResource(Rez.Fonts.Tiny);
        _vitals.load();
    }

    function nextTab() as Void {
        _tab = (_tab + 1) % 2;
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        _tab = 0;                            // wrist down: back to the time
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(0x000000, 0x000000);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var clock = System.getClockTime();
        var pal = palette(clock);

        // AMOLED: dim always-on mode. MIP (always-lit screens): full design always, ring frozen while asleep.
        var ds = System.getDeviceSettings();
        var amoled = ds has :requiresBurnInProtection && ds.requiresBurnInProtection;
        var lowPower = amoled && _sleeping;
        if (amoled && System has :getDisplayMode) {
            lowPower = System.getDisplayMode() == System.DISPLAY_MODE_LOW_POWER;
        }
        var sec = (!amoled && _sleeping) ? -1 : clock.sec;
        _sec = sec;
        if (lowPower) {
            var step = clock.min % 4;                       // burn-in nudge each minute
            _ox = [0, 2, 0, -2][step];
            _oy = [-2, 0, 2, 0][step];
        } else {
            _ox = 0;
            _oy = 0;
            drawStars(dc, pal[2]);
            var c = _c, k = _k;
            if (_tab == 1) {
                _vitals.draw(dc, pal, clock, c, k, amoled);
            }
            var ringMode = opt(12);                         // 0 seconds ring, 1 hour ticks only, 2 off
            for (var s = 0; ringMode < 2 && s < 60; s++) {  // seconds ring: lit up to now, bright head
                var rad = s * Math.PI / 30.0;
                if (ringMode == 1) {
                    if (s % 5 == 0) {
                        dc.setColor(scale(pal[1], 0.6), 0x000000);
                        dc.fillCircle(c + (c - 6) * Math.sin(rad), c - (c - 6) * Math.cos(rad), 2);
                    }
                    continue;
                }
                var x = c + (c - 6) * Math.sin(rad), y = c - (c - 6) * Math.cos(rad);
                if (s == sec) {
                    dc.setColor(pal[0], 0x000000);
                    dc.fillCircle(x, y, 3);
                } else {
                    dc.setColor(s < sec ? scale(pal[1], 0.8) : scale(pal[1], 0.22), 0x000000);
                    dc.fillCircle(x, y, s % 5 == 0 ? 2 : 1);
                }
            }
            if (_tab == 1) {
                return;                                     // life support tab: no big time
            }
            // HUD bar between hours and minutes (setting: steps / battery / Body Battery / time of day)
            var frac = barFraction(clock);
            var lit = (frac * 24 + 0.5).toNumber();
            dc.setColor(scale(pal[1], 0.5), 0x000000);       // end caps
            var step = 12 * k, x0 = c - 12 * step;
            dc.fillRectangle(x0 - 6 * k, c - 5 * k, 1, 11 * k);
            dc.fillRectangle(x0 + 24 * step + 3 * k, c - 5 * k, 1, 11 * k);
            for (var i = 0; i < 24; i++) {
                dc.setColor(i < lit ? pal[1] : scale(pal[1], 0.18), 0x000000);
                dc.fillRectangle(x0 + i * step, c - 2 * k, 9 * k, 4 * k);
            }

            drawTop(dc, pal, clock, c, k);
            drawBottom(dc, pal, c, k);
            gauge(dc, pal, opt(4), -1, c, k);
            gauge(dc, pal, opt(5), 1, c, k);
        }

        var hour = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        var h = dc.getFontHeight(_big), gap = (10 * _k).toNumber();
        drawRow(dc, hour.format("%02d"), _c - gap - h, pal, !lowPower, amoled);
        drawRow(dc, clock.min.format("%02d"), _c + gap, pal, !lowPower, amoled);
    }

    // one row of two digits: dithered halo, unlit '88' ghost, lit digits (all tinted fonts)
    private function drawRow(dc as Graphics.Dc, s as String, y as Number, pal as Array, full as Boolean, halo as Boolean) as Void {
        var x = _c - (dc.getTextWidthInPixels("88", _big) - (16 * _k).toNumber()) / 2 + _ox;
        var yy = y + _oy;
        if (full) {
            if (halo) {                                     // MIP: no halo, the 64-colour screen makes it heavy
                dc.setColor(scale(pal[1], 0.24), Graphics.COLOR_TRANSPARENT);
                dc.drawText(x, yy, _glow, s, Graphics.TEXT_JUSTIFY_LEFT);
            }
            dc.setColor(scale(pal[1], 0.25), Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, yy, _big, "88", Graphics.TEXT_JUSTIFY_LEFT);
            dc.setColor(pal[0], Graphics.COLOR_TRANSPARENT);
        } else {
            dc.setColor(scale(pal[0], 0.45), Graphics.COLOR_TRANSPARENT);     // always-on: dim, no halo or ghost
        }
        dc.drawText(x, yy, _big, s, Graphics.TEXT_JUSTIFY_LEFT);
    }

    // ------------------------------------------------------------------ slots and gauges

    // above the hours: sun / moon (auto by daylight, with sunrise and sunset icons around them), moon, sun, battery stripes, off
    private function drawTop(dc as Graphics.Dc, pal as Array, clock as System.ClockTime, c as Number, k as Float) as Void {
        var mode = opt(2), y = c - 177 * k;
        if (mode == 0) {
            mode = skyPhase(clock);
        }
        var acc = pal[1], cy = Math.round(y).toNumber(), r = Math.round(4 * k).toNumber();
        if (mode == 1) {                                    // crescent moon
            dc.setColor(acc, 0x000000);
            dc.fillCircle(c, y, 9 * k);
            dc.setColor(0x000000, 0x000000);
            dc.fillCircle(c + 4 * k, y - 3 * k, 9 * k);
        } else if (mode == 2) {                             // sun: small disc, 8 sharp rays (long on the axes)
            dc.setColor(acc, 0x000000);
            dc.fillCircle(c, cy, r);
            for (var i = 0; i < 8; i++) {
                ray(dc, c, cy, i * Math.PI / 4, 6.5 * k, (i % 2 == 0 ? 11 : 10) * k);
            }
        } else if (mode == 7 || mode == 8) {                // sunrise / sunset: half sun on the horizon + arrow
            var hy = Math.round(y + 3 * k).toNumber();
            dc.setColor(acc, 0x000000);
            dc.fillCircle(c, hy, r);
            for (var i = 0; i < 5; i++) {
                ray(dc, c, hy, Math.PI + i * Math.PI / 4, 6.5 * k, 11 * k);
            }
            dc.setColor(0x000000, 0x000000);                // cut everything below the horizon
            dc.fillRectangle(c - 14 * k, hy + 1, 28 * k, 8 * k);
            dc.setColor(acc, 0x000000);
            dc.fillRectangle(c - 12 * k, hy, 24 * k + 1, k > 0.7 ? 2 : 1);
            var t = hy + 4 * k, b = hy + 7 * k;             // chevron: up for sunrise, down for sunset
            var tip = mode == 7 ? t : b, base = mode == 7 ? b : t;
            dc.fillPolygon([[c, tip], [c + 3 * k, base], [c - 3 * k, base]]);
        } else if (mode == 3) {
            stripes(dc, pal, true, c, y - 7 * k, k);
        }
    }

    // 5 stripes (top edge at y). Battery: each stripe is 20%; full ones are lit, empty ones are ghosts, and the
    // stripe being used fades from lit towards ghost as its 20% drains. Otherwise the decorative mission fade.
    private function stripes(dc as Graphics.Dc, pal as Array, battery as Boolean, c as Number, y, k as Float) as Void {
        var b = System.getSystemStats().battery;
        var fade = [1.0, 0.75, 0.55, 0.38, 0.24];
        for (var i = 0; i < 5; i++) {
            var f = (b - 20 * i) / 20.0;
            f = f < 0 ? 0.0 : (f > 1 ? 1.0 : f);
            dc.setColor(scale(pal[1], battery ? 0.25 + 0.75 * f : fade[i]), 0x000000);
            dc.fillRectangle(c - 19 * k + i * 8 * k, y, 5 * k, 14 * k);
        }
    }

    // one sharp triangular ray pointing out from (cx, cy); vertices snapped to whole pixels so the sun stays symmetric
    private function ray(dc as Graphics.Dc, cx as Number, cy as Number, a as Float, r0 as Float, r1 as Float) as Void {
        var w = 0.26;
        dc.fillPolygon([
            [cx + Math.round(r0 * Math.cos(a - w)).toNumber(), cy + Math.round(r0 * Math.sin(a - w)).toNumber()],
            [cx + Math.round(r1 * Math.cos(a)).toNumber(), cy + Math.round(r1 * Math.sin(a)).toNumber()],
            [cx + Math.round(r0 * Math.cos(a + w)).toNumber(), cy + Math.round(r0 * Math.sin(a + w)).toNumber()]]);
    }

    // under the minutes: battery stripes, mission stripes, date, heart rate, steps, off
    private function drawBottom(dc as Graphics.Dc, pal as Array, c as Number, k as Float) as Void {
        var mode = opt(3);
        if (mode <= 1) {
            stripes(dc, pal, mode == 0, c, c + 174 * k, k);
        } else if (mode == 2) {
            slot(dc, pal, Gregorian.info(Time.now(), Time.FORMAT_SHORT).day, 0, c + 181 * k);
        } else if (mode == 3) {
            slot(dc, pal, heartRate(), 1, c + 181 * k);
        } else if (mode == 4) {
            slot(dc, pal, ActivityMonitor.getInfo().steps, 0, c + 181 * k);
        }
    }

    // slot number in Tektur centred on y, optionally after a heart icon (1)
    private function slot(dc as Graphics.Dc, pal as Array, v, icon as Number, y) as Void {
        var k = _k, s = v == null ? "--" : (v as Number).format("%02d");
        var tw = dc.getTextWidthInPixels(s, _tiny), h = dc.getFontHeight(_tiny);
        var iw = icon == 0 ? 0 : (14 * k).toNumber();
        var x = _c - (tw + iw) / 2, top = (y - h / 2).toNumber();
        dc.setColor(pal[1], 0x000000);
        if (icon == 1) {                                    // heart
            var hx = x + 5 * k, hy = y - 1 * k;
            dc.fillCircle(hx - 2.4 * k, hy - 1.5 * k, 2.6 * k);
            dc.fillCircle(hx + 2.4 * k, hy - 1.5 * k, 2.6 * k);
            dc.fillPolygon([[hx - 5 * k, hy - 0.8 * k], [hx + 5 * k, hy - 0.8 * k], [hx, hy + 5 * k]]);
        }
        dc.setColor(pal[1], Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + iw, top, _tiny, s, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function heartRate() {
        var info = Activity.getActivityInfo();
        var hr = info != null ? info.currentHeartRate : null;
        if (hr == null) {
            var s = ActivityMonitor.getHeartRateHistory(1, true).next();
            if (s != null && s.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                hr = s.heartRate;
            }
        }
        return hr;
    }

    // curved tick gauge on the left (side -1) or right (+1) edge, filling from the bottom; unlit ticks are ghosts
    private function gauge(dc as Graphics.Dc, pal as Array, metric as Number, side as Number, c as Number, k as Float) as Void {
        var f = gaugeFraction(metric);
        if (f == null) {
            return;
        }
        var n = 14, out = opt(12) == 2 ? 11 : 0;            // seconds ring off: gauges move out into its space
        var r0 = (178 + out) * k, r1 = (190 + out) * k;
        dc.setPenWidth((4 * k).toNumber() < 2 ? 2 : (4 * k).toNumber());
        for (var i = 0; i < n; i++) {
            var a = Math.toRadians(-35 + 70.0 * i / (n - 1)), ca = Math.cos(a), sa = Math.sin(a);
            dc.setColor((n - 1 - i) < f * n ? pal[1] : scale(pal[1], 0.25), 0x000000);
            dc.drawLine(c + side * r0 * ca, c + r0 * sa, c + side * r1 * ca, c + r1 * sa);
        }
        dc.setPenWidth(1);
    }

    // 0..1 for a gauge metric (order = GAUGE_NAMES); null = off
    private function gaugeFraction(m as Number) {
        var act = ActivityMonitor.getInfo();
        var f = null;
        if (m == 1) {
            f = System.getSystemStats().battery / 100.0;
        } else if (m == 2 && act.steps != null && act.stepGoal != null && act.stepGoal > 0) {
            f = act.steps.toFloat() / act.stepGoal;
        } else if (m == 3 || m == 4) {
            var v = latest(m == 3 ? :getBodyBatteryHistory : :getStressHistory);
            f = v == null ? 0.0 : v / 100.0;
        } else if (m == 5) {
            var hr = Activity.getActivityInfo().currentHeartRate;
            f = hr == null ? 0.0 : (hr - 40) / 140.0;                // 40..180 bpm
        } else if (m == 6 && act has :activeMinutesWeek && act.activeMinutesWeek != null && act.activeMinutesWeekGoal != null && act.activeMinutesWeekGoal > 0) {
            f = act.activeMinutesWeek.total.toFloat() / act.activeMinutesWeekGoal;
        } else if (m == 7 && act has :floorsClimbed && act.floorsClimbed != null && act.floorsClimbedGoal != null && act.floorsClimbedGoal > 0) {
            f = act.floorsClimbed.toFloat() / act.floorsClimbedGoal;
        } else if (m == 8) {
            f = _sec < 0 ? 0.0 : (_sec + 1) / 60.0;                 // seconds, frozen while a MIP watch sleeps
        } else if (m != 0) {
            f = 0.0;
        }
        return f == null ? null : (f < 0 ? 0.0 : (f > 1 ? 1.0 : f));
    }

    private function latest(fn as Symbol) {
        if (Toybox has :SensorHistory && SensorHistory has fn) {
            var s = new Lang.Method(SensorHistory, fn).invoke({:period => 1}).next();
            if (s != null && s.data != null) {
                return s.data;
            }
        }
        return null;
    }

    // 7 sunrise (+-30 min), 8 sunset (60 min before .. 30 after), 2 sun by day, 1 moon at night
    private function skyPhase(clock as System.ClockTime) as Number {
        var t = clock.hour * 3600 + clock.min * 60;
        isDaylight(clock);
        if (t >= _sunrise - 1800 && t < _sunrise + 1800) {
            return 7;
        }
        if (t >= _sunset - 3600 && t < _sunset + 1800) {
            return 8;
        }
        return t >= _sunrise && t < _sunset ? 2 : 1;
    }

    // sunrise..sunset from the last weather location, refreshed hourly; 07:00-19:00 if unknown
    private function isDaylight(clock as System.ClockTime) as Boolean {
        if (clock.hour != _sunHour) {
            _sunHour = clock.hour;
            if (Toybox has :Weather && Weather has :getSunrise) {
                var cc = Weather.getCurrentConditions();
                if (cc != null && cc.observationLocationPosition != null) {
                    var r = Weather.getSunrise(cc.observationLocationPosition, Time.now());
                    var s = Weather.getSunset(cc.observationLocationPosition, Time.now());
                    if (r != null && s != null) {
                        _sunrise = secOfDay(r);
                        _sunset = secOfDay(s);
                    }
                }
            }
        }
        var t = clock.hour * 3600 + clock.min * 60;
        return t >= _sunrise && t < _sunset;
    }

    private function secOfDay(m as Time.Moment) as Number {
        var g = Gregorian.info(m, Time.FORMAT_SHORT);
        return g.hour * 3600 + g.min * 60;
    }

    private function drawStars(dc as Graphics.Dc, color as Number) as Void {
        for (var i = 0; i < _starX.size(); i++) {
            var b = _starB[i];
            dc.setColor(scale(color, 0.08 + 0.4 * b), 0x000000);
            var s = b > 0.6 ? 2 : 1;
            dc.fillRectangle(_starX[i], _starY[i], s, s);
        }
    }

    // ------------------------------------------------------------------ colour

    private function palette(clock as System.ClockTime) as Array {
        var theme = opt(0);
        if (theme < 0 || theme > THEME_DISCO) {
            theme = THEME_AUTO;
        }
        if (theme == THEME_DISCO) {                         // disco: next colour every minute
            var seq = [1, 5, 0, 3, 4, 6, 7];
            return PALETTES[seq[(clock.hour * 60 + clock.min) % seq.size()]];
        }
        if (theme == THEME_AUTO) {
            return PALETTES[isNight(clock) ? 0 : 1];
        }
        return PALETTES[theme];
    }

    private function barFraction(clock as System.ClockTime) as Float {
        var mode = opt(1);
        if (mode == 1) {
            return System.getSystemStats().battery / 100.0;
        }
        if (mode == 2) {
            var v = latest(:getBodyBatteryHistory);
            return v == null ? 0.0 : v / 100.0;
        }
        if (mode == 3) {
            return (clock.hour * 60 + clock.min) / 1440.0;
        }
        var act = ActivityMonitor.getInfo();
        if (act.steps != null && act.stepGoal != null && act.stepGoal > 0) {
            var f = act.steps.toFloat() / act.stepGoal;
            return f > 1.0 ? 1.0 : f;
        }
        return 0.0;
    }

    // bedtime -> wake time from the watch's sleep schedule; 23:00-07:00 if none is set
    private function isNight(clock as System.ClockTime) as Boolean {
        var sleep = 23 * 3600, wake = 7 * 3600;
        var prof = UserProfile.getProfile();
        if (prof != null) {
            if (prof.sleepTime != null) {
                sleep = prof.sleepTime.value();
            }
            if (prof.wakeTime != null) {
                wake = prof.wakeTime.value();
            }
        }
        var t = clock.hour * 3600 + clock.min * 60;
        return sleep > wake ? (t >= sleep || t < wake) : (t >= sleep && t < wake);
    }

    private function scale(c as Number, k as Float) as Number {
        var r = (((c >> 16) & 0xFF) * k).toNumber();
        var g = (((c >> 8) & 0xFF) * k).toNumber();
        var b = ((c & 0xFF) * k).toNumber();
        return (r << 16) | (g << 8) | b;
    }
}
