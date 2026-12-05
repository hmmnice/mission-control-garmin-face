import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

const HIST_COLS = 47;                    // graph columns = 4 h of history

// LIFE SUPPORT tab: heart rate (heartbeat trace), Body Battery (4 h column graph), stress (4 h waveform).
// Laid out in 416 px units, scaled by k. History is re-read once a minute, not every second.
class Vitals {

    private var _small, _px;
    private var _beat as Array = [];     // one PQRST beat, 64 samples, 0..1
    private var _bb as Array = [], _st as Array = [];
    private var _hr = null, _bbNow = null, _stNow = null;
    private var _cachedMin as Number = -1;

    function initialize() {
        for (var i = 0; i < 64; i++) {
            var t = i / 64.0;
            _beat.add(0.12 * g(t, 0.15, 0.03) - 0.15 * g(t, 0.30, 0.012) + 1.0 * g(t, 0.34, 0.014)
                      - 0.25 * g(t, 0.38, 0.014) + 0.22 * g(t, 0.60, 0.05));
        }
    }

    function load() as Void {
        _small = WatchUi.loadResource(Rez.Fonts.Small);
        _px = WatchUi.loadResource(Rez.Fonts.Px);
    }

    private function g(t as Float, mu as Float, s as Float) as Float {
        var z = (t - mu) / s;
        return Math.pow(Math.E, -z * z).toFloat();
    }

    // ------------------------------------------------------------------ data

    private function refresh(clock as System.ClockTime) as Void {
        _hr = null;
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            _hr = info.currentHeartRate;
        } else {
            var s = ActivityMonitor.getHeartRateHistory(1, true).next();
            if (s != null && s.heartRate != null && s.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                _hr = s.heartRate;
            }
        }
        if (clock.min == _cachedMin) {
            return;
        }
        _cachedMin = clock.min;
        _bbNow = null;
        _stNow = null;
        _bb = new [HIST_COLS];
        _st = new [HIST_COLS];
        if (!(Toybox has :SensorHistory)) {
            return;
        }
        if (SensorHistory has :getBodyBatteryHistory) {
            _bbNow = bin(SensorHistory.getBodyBatteryHistory({:period => new Time.Duration(4 * 3600)}), _bb);
        }
        if (SensorHistory has :getStressHistory) {
            _stNow = bin(SensorHistory.getStressHistory({:period => new Time.Duration(4 * 3600)}), _st);
        }
    }

    // spread samples (newest first) into columns by age; returns the newest value
    private function bin(it, out as Array) {
        var now = Time.now().value(), newest = null;
        if (it == null) {
            return null;
        }
        var s = it.next();
        while (s != null) {
            if (s.data != null && s.when != null) {
                if (newest == null) {
                    newest = s.data;
                }
                var col = HIST_COLS - 1 - ((now - s.when.value()) * HIST_COLS / (4 * 3600));
                if (col >= 0 && col < HIST_COLS && out[col] == null) {
                    out[col] = s.data;
                }
            }
            s = it.next();
        }
        return newest == null ? null : newest.toNumber();
    }

    // ------------------------------------------------------------------ drawing

    private var _fade as Boolean = true;     // colour fades (AMOLED); MIP's 64 colours turn them muddy

    function draw(dc as Graphics.Dc, pal as Array, clock as System.ClockTime, c as Number, k as Float, amoled as Boolean) as Void {
        _fade = amoled;
        refresh(clock);
        var hi = pal[0], acc = pal[1];
        var x0 = c - 208 * k;                       // left edge of the 416 layout box
        var top = c - 208 * k;

        // header: ── LIFE SUPPORT ──
        dc.setColor(dimc(acc, 0.6), Graphics.COLOR_TRANSPARENT);
        dc.drawText(c, top + 50 * k, _px, "LIFE SUPPORT", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var tw = dc.getTextWidthInPixels("LIFE SUPPORT", _px) / 2 + 6;
        dc.setColor(dimc(acc, 0.35), 0x000000);
        dc.drawLine(c - tw - 26 * k, top + 50 * k, c - tw, top + 50 * k);
        dc.drawLine(c + tw, top + 50 * k, c + tw + 26 * k, top + 50 * k);

        var names = ["HR", "BODY", "STRESS"];
        var vals = [_hr, _bbNow, _stNow];
        // heart rate in red-pink, the rest in the face colour; the red night palette stays all red
        var red = pal[1] == PALETTES[0][1];
        for (var i = 0; i < 3; i++) {
            var ra = (i == 0 && !red) ? 0xFF4F6A : acc;
            var rh = (i == 0 && !red) ? mixWhite(ra, 0.45) : hi;
            var y = top + (70 + i * 98) * k;
            brackets(dc, x0 + 56 * k, y, x0 + 360 * k, y + 90 * k, 8 * k, dimc(ra, 0.55));
            var gx = x0 + 176 * k, gy = y + 26 * k, gw = 174 * k, gh = 56 * k;
            dc.setColor(dimc(ra, 0.75), Graphics.COLOR_TRANSPARENT);     // label sits over the graph
            dc.drawText(gx, y + 13 * k, _px, names[i], Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            var v = vals[i];
            var s = v == null ? "--" : (v > 99 ? (v % 1000).format("%d") : v.format("%02d"));
            var nx = x0 + 64 * k, ny = y + 8 * k;
            dc.setColor(dimc(ra, 0.10), Graphics.COLOR_TRANSPARENT);
            dc.drawText(nx, ny, _small, v != null && v > 99 ? "888" : "88", Graphics.TEXT_JUSTIFY_LEFT);
            if (v != null) {
                dc.setColor(rh, Graphics.COLOR_TRANSPARENT);
                dc.drawText(nx, ny, _small, s, Graphics.TEXT_JUSTIFY_LEFT);
            }
            if (i == 0) {
                ecg(dc, gx, gy, gw, gh, _hr == null ? 60 : _hr, clock.sec / 59.0, rh, ra);
            } else if (i == 1) {
                columns(dc, gx, gy, gw, gh - 4 * k, _bb, rh, ra, k);
                dc.setColor(dimc(ra, 0.3), 0x000000);                   // threshold line
                dc.drawLine(gx, gy + gh * 0.25, gx + gw, gy + gh * 0.25);
            } else {
                mirror(dc, gx, gy, gw, gh, _st, rh, ra, k);
            }
        }
    }

    private function brackets(dc as Graphics.Dc, x0, y0, x1, y1, L, col as Number) as Void {
        dc.setColor(col, 0x000000);
        dc.drawLine(x0, y0, x0 + L, y0);
        dc.drawLine(x0, y0, x0, y0 + L);
        dc.drawLine(x1, y0, x1 - L, y0);
        dc.drawLine(x1, y0, x1, y0 + L);
        dc.drawLine(x0, y1, x0 + L, y1);
        dc.drawLine(x0, y1, x0, y1 - L);
        dc.drawLine(x1, y1, x1 - L, y1);
        dc.drawLine(x1, y1, x1, y1 - L);
    }

    // heartbeat trace on a dotted oscilloscope grid; it scrolls with the seconds, beat spacing follows the heart rate
    private function ecg(dc as Graphics.Dc, x0, y0, w, h, bpm as Number, phase as Float, hi as Number, acc as Number) as Void {
        dc.setColor(dimc(acc, 0.22), 0x000000);
        for (var gx = 0; gx < w; gx += 8) {
            for (var gy = 0; gy < h; gy += 8) {
                dc.fillRectangle(x0 + gx, y0 + gy, 1, 1);
            }
        }
        var beats = bpm / 60.0 * 2.2;
        var px = x0, py = y0 + h * 0.72;
        dc.setPenWidth(2);
        for (var i = 0; i <= w; i += 2) {
            var t = i / w * beats + phase;
            t = t - Math.floor(t);
            var y = y0 + h * 0.72 - _beat[(t * 64).toNumber() % 64] * h * 0.62;
            var x = x0 + i;
            if (i > 0) {
                dc.setColor(_fade ? dimc(acc, 0.25 + 0.75 * i / w) : acc, 0x000000);
                dc.drawLine(px, py, x, y);
            }
            px = x;
            py = y;
        }
        dc.setPenWidth(1);
        dc.setColor(hi, 0x000000);
        dc.fillCircle(px, py, 3);
    }

    // LCD column graph (0..100): faint dot field, lit columns, then black gaps cut the dots
    private function columns(dc as Graphics.Dc, x0, y0, w, h, data as Array, hi as Number, acc as Number, k as Float) as Void {
        var p = w / HIST_COLS;
        dc.setColor(dimc(acc, 0.12), 0x000000);
        dc.fillRectangle(x0, y0, w, h);
        for (var i = 0; i < HIST_COLS; i++) {
            var v = data[i];
            if (v != null && v > 0) {
                var bh = h * v / 100.0;
                dc.setColor(i == HIST_COLS - 1 ? hi : acc, 0x000000);
                dc.fillRectangle(x0 + i * p, y0 + h - bh, p, bh);
            }
        }
        dc.setColor(0x000000, 0x000000);
        for (var i = 1; i <= HIST_COLS; i++) {
            dc.fillRectangle(x0 + i * p - 2 * k, y0, 2 * k, h);
        }
        for (var y = y0 + h; y > y0; y -= p) {
            dc.fillRectangle(x0, y - 2 * k, w, 2 * k);
        }
    }

    // audio-waveform style bars mirrored round a centre line (0..100)
    private function mirror(dc as Graphics.Dc, x0, y0, w, h, data as Array, hi as Number, acc as Number, k as Float) as Void {
        var p = w / HIST_COLS, mid = y0 + h / 2;
        dc.setColor(dimc(acc, 0.25), 0x000000);
        dc.drawLine(x0, mid, x0 + w, mid);
        for (var i = 0; i < HIST_COLS; i++) {
            var v = data[i];
            if (v == null) {
                continue;
            }
            var a = v / 100.0;
            var half = a * h / 2 < 1 ? 1 : a * h / 2;
            dc.setColor(i == HIST_COLS - 1 ? hi : (_fade ? dimc(acc, 0.45 + 0.55 * a) : acc), 0x000000);
            dc.fillRectangle(x0 + i * p, mid - half, p - 2 * k, 2 * half);
        }
    }
}

function dimc(c as Number, k as Float) as Number {
    var r = (((c >> 16) & 0xFF) * k).toNumber();
    var g = (((c >> 8) & 0xFF) * k).toNumber();
    var b = ((c & 0xFF) * k).toNumber();
    return (r << 16) | (g << 8) | b;
}

function mixWhite(c as Number, f as Float) as Number {
    var r = (c >> 16) & 0xFF, g = (c >> 8) & 0xFF, b = c & 0xFF;
    return ((r + (255 - r) * f).toNumber() << 16) | ((g + (255 - g) * f).toNumber() << 8) | (b + (255 - b) * f).toNumber();
}
