import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.UserProfile;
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

class MissionView extends WatchUi.WatchFace {

    private var _big, _glow;
    private var _tab as Number = 0;          // 0 = time, 1 = life support (touch and hold to switch)
    private var _vitals as Vitals = new Vitals();
    private var _c as Number = 208;          // screen centre
    private var _k as Float = 1.0;           // screen width / 416
    private var _sleeping as Boolean = false;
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
            for (var s = 0; s < 60; s++) {                  // seconds ring: lit up to now, bright head
                var rad = s * Math.PI / 30.0;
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

            dc.setColor(pal[1], 0x000000);                  // crescent moon over the hours
            dc.fillCircle(c, c - 177 * k, 9 * k);
            dc.setColor(0x000000, 0x000000);
            dc.fillCircle(c + 4 * k, c - 180 * k, 9 * k);

            var stripes = [pal[1], scale(pal[1], 0.75), scale(pal[1], 0.55), scale(pal[1], 0.38), scale(pal[1], 0.24)];
            for (var i = 0; i < 5; i++) {                   // mission patch stripes under the minutes
                dc.setColor(stripes[i], 0x000000);
                dc.fillRectangle(c - 19 * k + i * 8 * k, c + 174 * k, 5 * k, 14 * k);
            }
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
        var theme = prop("Colour", THEME_AUTO);
        if (theme < 0 || theme >= PALETTES.size()) {
            theme = THEME_AUTO;
        }
        if (theme == THEME_AUTO) {
            return PALETTES[isNight(clock) ? 0 : 1];
        }
        return PALETTES[theme];
    }

    private function barFraction(clock as System.ClockTime) as Float {
        var mode = prop("Bar", 0);
        if (mode == 1) {
            return System.getSystemStats().battery / 100.0;
        }
        if (mode == 2) {
            if (Toybox has :SensorHistory && SensorHistory has :getBodyBatteryHistory) {
                var s = SensorHistory.getBodyBatteryHistory({:period => 1}).next();
                if (s != null && s.data != null) {
                    return s.data / 100.0;
                }
            }
            return 0.0;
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
