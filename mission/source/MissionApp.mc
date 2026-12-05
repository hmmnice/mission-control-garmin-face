import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

const COLOUR_NAMES = ["Red", "Blue / White", "Auto (red at bedtime)", "Amber", "Green", "Violet", "Cyan", "Mono"];
const BAR_NAMES = ["Steps to goal", "Watch battery", "Body Battery", "Time of day"];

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
        menu.addItem(new WatchUi.MenuItem("Colour", COLOUR_NAMES[prop("Colour", 2)], :Colour, null));
        menu.addItem(new WatchUi.MenuItem("HUD bar", BAR_NAMES[prop("Bar", 0)], :Bar, null));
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

// tapping an item cycles to the next option
class SettingsDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var key = item.getId() == :Colour ? "Colour" : "Bar";
        var names = key.equals("Colour") ? COLOUR_NAMES : BAR_NAMES;
        var v = (prop(key, 0) + 1) % names.size();
        Application.Properties.setValue(key, v);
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
