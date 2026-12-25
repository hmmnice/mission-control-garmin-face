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

// metric ids (setting Ls1..Ls3, order = LS_NAMES)
enum { M_HR, M_BODY, M_STRESS, M_HR4, M_SPO2, M_ELEV, M_PRESS, M_TEMP, M_STEPS, M_OFF }
// graph styles (setting Ls1Style.., order = STYLE_NAMES); G_ECG is only picked by Auto for live heart rate
enum { G_AUTO, G_COLUMNS, G_WAVE, G_LINE, G_ECG }

const LS_LABELS = ["HR", "BODY", "STRESS", "HR 4H", "SPO2", "ELEV M", "PRESS", "TEMP C", "STEPS"];

// LIFE SUPPORT tab: three rows, each showing a chosen metric as a number plus a graph.
// Laid out in 416 px units, scaled by k. History is re-read once a minute, not every second.
class Vitals {

    private var _small, _mid, _px;
    private var _beat as Array = [];     // one PQRST beat, 64 samples, 0..1
    private var _hr = null;
    private var _val as Array = [null, null, null];
    private var _hist as Array = [[], [], []];
    private var _lbl as Array = ["", "", ""];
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
        _mid = WatchUi.loadResource(Rez.Fonts.Mid);
        _px = WatchUi.loadResource(Rez.Fonts.Px);
    }

    private function g(t as Float, mu as Float, s as Float) as Float {
        var z = (t - mu) / s;
        return Math.pow(Math.E, -z * z).toFloat();
    }

    // ------------------------------------------------------------------ data

    private function metric(row as Number) as Number {
        return opt(6 + row * 2);                 // SETTINGS rows: Ls1 = 6, Ls2 = 8, Ls3 = 10
    }

    private function style(row as Number) as Number {
        var st = opt(7 + row * 2), m = metric(row);
        if (st != G_AUTO) {
            return st;
        }
        if (m == M_HR) {
            return G_ECG;
        }
        if (m == M_STRESS) {
            return G_WAVE;
        }
        return (m == M_BODY || m == M_SPO2 || m == M_STEPS) ? G_COLUMNS : G_LINE;
    }

    private function refresh(clock as System.ClockTime) as Void {
        _hr = liveHr();
        if (clock.min == _cachedMin) {
            return;
        }
        _cachedMin = clock.min;
        for (var r = 0; r < 3; r++) {
            load3(r, metric(r));
        }
    }

    // fill _val/_hist/_lbl for one row; history is normalised to 0..100
    private function load3(r as Number, m as Number) as Void {
        _val[r] = null;
        _hist[r] = new [HIST_COLS];
        if (m == M_OFF) {
            return;
        }
        _lbl[r] = LS_LABELS[m];
        if (m == M_STEPS) {
            steps7(r);
            return;
        }
        var raw = new [HIST_COLS];
        var it = null, sh = Toybox has :SensorHistory;
        var p = {:period => new Time.Duration(4 * 3600)};
        if (sh && (m == M_HR || m == M_HR4) && SensorHistory has :getHeartRateHistory) {
            it = SensorHistory.getHeartRateHistory(p);
        } else if (sh && m == M_BODY && SensorHistory has :getBodyBatteryHistory) {
            it = SensorHistory.getBodyBatteryHistory(p);
        } else if (sh && m == M_STRESS && SensorHistory has :getStressHistory) {
            it = SensorHistory.getStressHistory(p);
        } else if (sh && m == M_SPO2 && SensorHistory has :getOxygenSaturationHistory) {
            it = SensorHistory.getOxygenSaturationHistory(p);
        } else if (sh && m == M_ELEV && SensorHistory has :getElevationHistory) {
            it = SensorHistory.getElevationHistory(p);
        } else if (sh && m == M_PRESS && SensorHistory has :getPressureHistory) {
            it = SensorHistory.getPressureHistory(p);
        } else if (sh && m == M_TEMP && SensorHistory has :getTemperatureHistory) {
            it = SensorHistory.getTemperatureHistory(p);
        }
        var newest = bin(it, raw);
        if (m == M_PRESS && newest != null) {
            newest = newest / 100.0;                     // Pa -> hPa
        }
        _val[r] = newest == null ? null : newest.toNumber();
        if (m == M_BODY || m == M_STRESS) {
            _hist[r] = raw;
        } else if (m == M_SPO2) {
            for (var i = 1; i < HIST_COLS; i++) {        // sparse samples: hold each reading until the next
                if (raw[i] == null) {
                    raw[i] = raw[i - 1];
                }
            }
            norm(raw, _hist[r], 80.0, 100.0);
        } else {
            norm(raw, _hist[r], null, null);
        }
    }

    // daily steps for the last 6 days + today, oldest first
    private function steps7(r as Number) as Void {
        var days = [];
        if (ActivityMonitor has :getHistory) {
            var h = ActivityMonitor.getHistory();
            for (var i = (h.size() < 6 ? h.size() : 6) - 1; i >= 0; i--) {
                days.add(h[i].steps);
            }
        }
        var today = ActivityMonitor.getInfo().steps;
        days.add(today);
        _val[r] = today;
        _hist[r] = new [days.size()];
        norm(days, _hist[r], 0.0, null);
    }

    // scale values into 10..95 (fixed range if lo/hi given, else the data's own min/max)
    private function norm(src as Array, out as Array, lo, hi) as Void {
        var a = lo, b = hi;
        for (var i = 0; i < src.size(); i++) {
            var v = src[i];
            if (v != null) {
                if (lo == null && (a == null || v < a)) { a = v; }
                if (hi == null && (b == null || v > b)) { b = v; }
            }
        }
        if (a == null || b == null) {
            return;
        }
        var span = (b - a).toFloat();
        if (span < 1.0) {
            span = 1.0;
            if (lo == null) {
                a = a - 0.5;                             // flat data: draw it mid-height
            }
        }
        for (var i = 0; i < src.size(); i++) {
            var v = src[i];
            if (v != null && !(lo != null && v <= lo && lo == 0.0)) {
                var f = (v - a) / span;
                out[i] = 10 + 85 * (f < 0 ? 0 : (f > 1 ? 1 : f));
            }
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
        return newest;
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

        // heart rate rows in red-pink, the rest in the face colour; the red night palette stays all red
        var red = pal[1] == PALETTES[0][1];
        for (var i = 0; i < 3; i++) {
            var m = metric(i);
            if (m == M_OFF) {
                continue;
            }
            var heart = (m == M_HR || m == M_HR4) && !red;
            var ra = heart ? 0xFF4F6A : acc;
            var rh = heart ? mixWhite(ra, 0.45) : hi;
            var y = top + (70 + i * 98) * k;
            brackets(dc, x0 + 56 * k, y, x0 + 360 * k, y + 90 * k, 8 * k, dimc(ra, 0.55));

            // value: two digits in the big LCD font, longer values (or negative) in the medium one
            var v = m == M_HR ? _hr : _val[i];
            var lbl = _lbl[i];
            if (v != null && v >= 10000) {
                v = v / 1000;
                lbl = lbl + " K";
            }
            var s = v == null ? "--" : (v < 10 && v >= 0 ? v.format("%02d") : v.format("%d"));
            var nx = x0 + 64 * k;
            var font = (s.length() > 2 || (v != null && v < 0)) ? _mid : _small;
            var ghost = s.length() > 3 ? "8888" : (s.length() > 2 ? "888" : "88");
            var ny = font == _small ? y + 8 * k : y + 26 * k;
            dc.setColor(dimc(ra, 0.10), Graphics.COLOR_TRANSPARENT);
            dc.drawText(nx, ny, font, ghost, Graphics.TEXT_JUSTIFY_LEFT);
            if (v != null) {
                dc.setColor(rh, Graphics.COLOR_TRANSPARENT);
                dc.drawText(nx, ny, font, s, Graphics.TEXT_JUSTIFY_LEFT);
            }

            // graph to the right of the value
            var gx = x0 + 176 * k;
            var after = nx + dc.getTextWidthInPixels(ghost, font) + 8 * k;
            if (after > gx) {
                gx = after;
            }
            var gy = y + 26 * k, gw = x0 + 350 * k - gx, gh = 56 * k;
            dc.setColor(dimc(ra, 0.75), Graphics.COLOR_TRANSPARENT);     // label sits over the graph
            dc.drawText(gx, y + 13 * k, _px, lbl, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            var st = style(i);
            if (st == G_ECG) {
                ecg(dc, gx, gy, gw, gh, _hr == null ? 60 : _hr, clock.sec / 59.0, rh, ra);
            } else if (st == G_COLUMNS) {
                columns(dc, gx, gy, gw, gh - 4 * k, _hist[i], rh, ra, k);
                if (m == M_BODY) {
                    dc.setColor(dimc(ra, 0.3), 0x000000);               // threshold line
                    dc.drawLine(gx, gy + gh * 0.25, gx + gw, gy + gh * 0.25);
                }
            } else if (st == G_WAVE) {
                mirror(dc, gx, gy, gw, gh, _hist[i], rh, ra, k);
            } else {
                line(dc, gx, gy, gw, gh, _hist[i], rh, ra);
            }
        }
    }

    private function liveHr() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        var s = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (s != null && s.heartRate != null && s.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return s.heartRate;
        }
        return null;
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

    private function grid(dc as Graphics.Dc, x0, y0, w, h, acc as Number) as Void {
        dc.setColor(dimc(acc, 0.22), 0x000000);
        for (var gx = 0; gx < w; gx += 8) {
            for (var gy = 0; gy < h; gy += 8) {
                dc.fillRectangle(x0 + gx, y0 + gy, 1, 1);
            }
        }
    }

    // heartbeat trace on a dotted oscilloscope grid; it scrolls with the seconds, beat spacing follows the heart rate
    private function ecg(dc as Graphics.Dc, x0, y0, w, h, bpm as Number, phase as Float, hi as Number, acc as Number) as Void {
        grid(dc, x0, y0, w, h, acc);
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

    // history line (0..100) on the oscilloscope grid, brightening towards now
    private function line(dc as Graphics.Dc, x0, y0, w, h, data as Array, hi as Number, acc as Number) as Void {
        grid(dc, x0, y0, w, h, acc);
        var n = data.size(), px = 0, py = 0, any = false;
        dc.setPenWidth(2);
        for (var i = 0; i < n; i++) {
            var v = data[i];
            if (v == null) {
                continue;
            }
            var x = x0 + (n == 1 ? w : w * i / (n - 1.0)), y = y0 + h - h * v / 100.0;
            if (any) {
                dc.setColor(_fade ? dimc(acc, 0.25 + 0.75 * i / n) : acc, 0x000000);
                dc.drawLine(px, py, x, y);
            }
            px = x;
            py = y;
            any = true;
        }
        dc.setPenWidth(1);
        if (any) {
            dc.setColor(hi, 0x000000);
            dc.fillCircle(px, py, 3);
        }
    }

    // LCD column graph (0..100): faint dot field, lit columns, then black gaps cut the dots
    private function columns(dc as Graphics.Dc, x0, y0, w, h, data as Array, hi as Number, acc as Number, k as Float) as Void {
        var n = data.size(), cw = w / n, q = w / HIST_COLS;
        dc.setColor(dimc(acc, 0.12), 0x000000);
        dc.fillRectangle(x0, y0, w, h);
        for (var i = 0; i < n; i++) {
            var v = data[i];
            if (v != null && v > 0) {
                var bh = h * v / 100.0;
                dc.setColor(i == n - 1 ? hi : acc, 0x000000);
                dc.fillRectangle(x0 + i * cw, y0 + h - bh, cw, bh);
            }
        }
        dc.setColor(0x000000, 0x000000);
        for (var i = 1; i <= HIST_COLS; i++) {
            dc.fillRectangle(x0 + i * q - 2 * k, y0, 2 * k, h);
        }
        for (var i = 1; n < HIST_COLS && i < n; i++) {           // few wide columns (days): wider gaps between them
            dc.fillRectangle(x0 + i * cw - q, y0, q, h);
        }
        for (var y = y0 + h; y > y0; y -= q) {
            dc.fillRectangle(x0, y - 2 * k, w, 2 * k);
        }
    }

    // audio-waveform style bars mirrored round a centre line (0..100)
    private function mirror(dc as Graphics.Dc, x0, y0, w, h, data as Array, hi as Number, acc as Number, k as Float) as Void {
        var n = data.size(), p = w / n, mid = y0 + h / 2;
        dc.setColor(dimc(acc, 0.25), 0x000000);
        dc.drawLine(x0, mid, x0 + w, mid);
        for (var i = 0; i < n; i++) {
            var v = data[i];
            if (v == null) {
                continue;
            }
            var a = v / 100.0;
            var half = a * h / 2 < 1 ? 1 : a * h / 2;
            dc.setColor(i == n - 1 ? hi : (_fade ? dimc(acc, 0.45 + 0.55 * a) : acc), 0x000000);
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
