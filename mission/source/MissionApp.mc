import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

const COLOUR_NAMES = ["Red", "Blue / White", "Auto (red at bedtime)", "Amber", "Green", "Violet", "Cyan", "Mono", "Disco (new colour every minute)"];
const BAR_NAMES = ["Steps to goal", "Watch battery", "Body Battery", "Time of day"];
const TOP_NAMES = ["Sun / moon (auto)", "Moon", "Sun", "Battery stripes", "Off"];
const BOTTOM_NAMES = ["Battery stripes", "Mission stripes", "Date", "Heart rate", "Steps", "Off"];
const GAUGE_NAMES = ["Off", "Watch battery", "Steps", "Body Battery", "Stress", "Heart rate", "Active minutes (week)", "Floors", "Seconds"];
const LS_NAMES = ["Heart rate (live)", "Body Battery", "Stress", "Heart rate (4 h)", "Blood oxygen", "Elevation", "Pressure", "Temperature", "Steps (7 days)", "Off"];
const STYLE_NAMES = ["Auto", "Columns", "Wave", "Line"];
const RING_NAMES = ["Seconds", "Hour ticks only", "Off"];

// on-watch menu: [property key, title, default, option names]
const SETTINGS = [
    ["Colour", "Colour", 2, COLOUR_NAMES], ["Bar", "HUD bar", 0, BAR_NAMES],
    ["Top", "Top slot", 0, TOP_NAMES], ["Bottom", "Bottom slot", 0, BOTTOM_NAMES],
    ["GaugeL", "Left gauge", 0, GAUGE_NAMES], ["GaugeR", "Right gauge", 0, GAUGE_NAMES],
    ["Ls1", "Life Support row 1", 0, LS_NAMES], ["Ls1Style", "Row 1 graph", 0, STYLE_NAMES],
    ["Ls2", "Life Support row 2", 1, LS_NAMES], ["Ls2Style", "Row 2 graph", 0, STYLE_NAMES],
    ["Ls3", "Life Support row 3", 2, LS_NAMES], ["Ls3Style", "Row 3 graph", 0, STYLE_NAMES],
    ["Ring", "Seconds ring", 0, RING_NAMES]
];

class MissionApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var view = new MissionView();
        return [view, new MissionDelegate(view)];
    }

    // on-watch settings (watch face > Customize): sideloaded faces get no phone settings page
    function getSettingsView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] or Null {
        var menu = new WatchUi.Menu2({:title => "Mission Control"});
        for (var i = 0; i < SETTINGS.size(); i++) {
            var st = SETTINGS[i];
            menu.addItem(new WatchUi.MenuItem(st[1], st[3][opt(i)], i, null));
        }
        return [menu, new SettingsDelegate()];
    }

    function onSettingsChanged() as Void {
        WatchUi.requestUpdate();
    }
}

function prop(key as String, def as Number) as Number {
    var v = Application.Properties.getValue(key);
    return v instanceof Number ? v : def;
}

// current option of SETTINGS[i], kept in range
function opt(i as Number) as Number {
    var st = SETTINGS[i];
    var v = prop(st[0], st[2]);
    return v >= 0 && v < st[3].size() ? v : st[2];
}

// tapping an item cycles to the next option
class SettingsDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var i = item.getId() as Number;
        var names = SETTINGS[i][3];
        var v = (opt(i) + 1) % names.size();
        Application.Properties.setValue(SETTINGS[i][0], v);
        item.setSubLabel(names[v]);
        WatchUi.requestUpdate();
    }
}


// touch and hold the watch face to flip between the time and Life Support
class MissionDelegate extends WatchUi.WatchFaceDelegate {

    private var _view as MissionView;

    function initialize(view as MissionView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(clickEvent as WatchUi.ClickEvent) as Boolean {
        _view.nextTab();
        return true;
    }
}
