import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class RallyTallyApp extends Application.AppBase {
    // The match in progress (null on the setup screen).
    var controller as MatchController? = null;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    // If the app is closed mid-match (low battery, system exit), keep the recording.
    function onStop(state as Dictionary?) as Void {
        var c = controller;
        if (c != null) {
            c.saveIfRecording();
            c.stopGps();
        }
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var v = new SetupView();
        return [v, new SetupDelegate(v)];
    }
}

function getApp() as RallyTallyApp {
    return Application.getApp() as RallyTallyApp;
}
