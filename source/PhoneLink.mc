import Toybox.Attention;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// Line calls from the LineCall phone app (0.5.0).
//
// LineCall (Android) sends each decisive call through Garmin Connect as a small
// dictionary (all keys are strings):
//   t  "call"                                  message type (anything else is ignored)
//   c  "OUT" | "FAULT" | "DOUBLE_FAULT" | "CLOSE" | "IN"
//   s  serve number: 1 or 2, 0 for a rally ball
//   m  margin in whole cm beyond the line (negative = inside; CLOSE: the margin it measured)
//   n  sequence number (per phone session)
//   w  phone clock, epoch seconds (calls older than STALE_S are dropped: queued while the app was closed)
//   x  1 for the "Send test call" button
//
// The watch buzzes (OUT/FAULT long and strong, DOUBLE FAULT two long, CLOSE two
// short, IN one short) and the open screen shows the call full-screen for
// SHOW_MS. Scoring taps and BACK still work while it shows: they dismiss it.
module Call {
    const IN = 0;
    const OUT = 1;
    const FAULT = 2;
    const DOUBLE_FAULT = 3;
    const CLOSE = 4;

    const SHOW_MS = 2500;
    const STALE_S = 20;

    // Background colours: red for OUT/FAULT, amber for CLOSE, green for IN.
    const RED_BG = 0xC8102E;
    const AMBER_BG = 0xFFB000;
    const GREEN_BG = 0x0B7A3B;

    function kindOf(s as Object?) as Number {
        if (s == null || !(s instanceof String)) {
            return -1;
        }
        if (s.equals("OUT")) {
            return OUT;
        } else if (s.equals("FAULT")) {
            return FAULT;
        } else if (s.equals("DOUBLE_FAULT")) {
            return DOUBLE_FAULT;
        } else if (s.equals("CLOSE")) {
            return CLOSE;
        } else if (s.equals("IN")) {
            return IN;
        }
        return -1;
    }

    function num(v as Object?, dflt as Number) as Number {
        if (v instanceof Number) {
            return v;
        } else if (v instanceof Long || v instanceof Float || v instanceof Double) {
            return v.toNumber();
        }
        return dflt;
    }

    // A phone message -> [kind, serve, marginCm, seq, phoneEpochS, test(0/1)],
    // or null when it is not a call this app understands.
    function parse(data as Object?) as Array<Number>? {
        if (data == null || !(data instanceof Dictionary)) {
            return null;
        }
        var d = data as Dictionary;
        var t = (d.get("t") as Object?);
        if (t == null || !(t instanceof String) || !t.equals("call")) {
            return null;
        }
        var k = kindOf((d.get("c") as Object?));
        if (k < 0) {
            return null;
        }
        var s = num((d.get("s") as Object?), 0);
        if (s < 0 || s > 2) {
            s = 0;
        }
        return [k, s, num((d.get("m") as Object?), 0), num((d.get("n") as Object?), -1), num((d.get("w") as Object?), 0), num((d.get("x") as Object?), 0) != 0 ? 1 : 0];
    }

    // True when a call stamped phoneS (epoch s) is too old to show at nowS.
    // 0 = no stamp (always shown). A phone clock a little ahead is fine.
    function isStale(phoneS as Number, nowS as Number) as Boolean {
        return phoneS > 0 && nowS - phoneS > STALE_S;
    }

    function word(k as Number) as String {
        if (k == OUT) {
            return "OUT";
        } else if (k == FAULT) {
            return "FAULT";
        } else if (k == DOUBLE_FAULT) {
            return "DOUBLE FAULT";
        } else if (k == CLOSE) {
            return "CLOSE";
        }
        return "IN";
    }

    // The line under the word: how far out/in, or why it is CLOSE.
    function detail(k as Number, cm as Number) as String {
        if (k == CLOSE) {
            return "too close to call";
        }
        var a = cm < 0 ? -cm : cm;
        if (k == IN) {
            return a + " cm in";
        }
        return a + " cm out";
    }

    function serveLabel(s as Number) as String? {
        if (s == 1) {
            return "1st serve";
        } else if (s == 2) {
            return "2nd serve";
        }
        return null;
    }

    function bg(k as Number) as Number {
        if (k == CLOSE) {
            return AMBER_BG;
        } else if (k == IN) {
            return GREEN_BG;
        }
        return RED_BG;
    }

    function fg(k as Number) as Number {
        return k == CLOSE ? 0x000000 : 0xFFFFFF;
    }

    function vibe(k as Number) as Array<Attention.VibeProfile> {
        if (k == OUT || k == FAULT) {
            return [new Attention.VibeProfile(100, 700)] as Array<Attention.VibeProfile>;
        } else if (k == DOUBLE_FAULT) {
            return [new Attention.VibeProfile(100, 500), new Attention.VibeProfile(0, 150),
                    new Attention.VibeProfile(100, 500)] as Array<Attention.VibeProfile>;
        } else if (k == CLOSE) {
            return [new Attention.VibeProfile(100, 120), new Attention.VibeProfile(0, 120),
                    new Attention.VibeProfile(100, 120)] as Array<Attention.VibeProfile>;
        }
        return [new Attention.VibeProfile(60, 100)] as Array<Attention.VibeProfile>;
    }
}

// Owns the phone-message registration, the call on screen and its one expiry
// timer (with ScoreView's two timers that is 3, the Connect IQ limit).
class PhoneLink {
    hidden var _call as Array<Number>? = null;
    hidden var _until as Number = 0;
    hidden var _timer as Timer.Timer? = null;
    hidden var _lastSeq as Number = -1;
    hidden var _lastW as Number = -1;
    hidden var _word as Graphics.FontType? = null;
    hidden var _wordH as Number = 0;
    // How many calls arrived (shown nowhere; handy in the simulator log).
    var received as Number = 0;

    function initialize() {
    }

    function start() as Void {
        if (Communications has :registerForPhoneAppMessages) {
            try {
                Communications.registerForPhoneAppMessages(method(:onPhoneMessage));
            } catch (e) {
            }
        }
    }

    function stop() as Void {
        stopTimer();
        if (Communications has :registerForPhoneAppMessages) {
            try {
                Communications.registerForPhoneAppMessages(null);
            } catch (e) {
            }
        }
    }

    function onPhoneMessage(msg as Communications.PhoneAppMessage) as Void {
        handle(msg.data);
    }

    // Also the entry point for the simulator's injected calls (tools/sim).
    function handle(data as Object?) as Void {
        var c = Call.parse(data);
        if (c == null) {
            return;
        }
        if (Call.isStale(c[4], Time.now().value())) {
            return;
        }
        // The same call delivered twice (a retried send) shows once.
        if (c[3] >= 0 && c[3] == _lastSeq && c[4] == _lastW) {
            return;
        }
        _lastSeq = c[3];
        _lastW = c[4];
        received++;
        System.println("PhoneLink call " + Call.word(c[0]) + " m=" + c[2] + " s=" + c[1] + " n=" + c[3] + " t=" + System.getTimer());
        show(c);
        if (Attention has :vibrate) {
            try {
                Attention.vibrate(Call.vibe(c[0]));
            } catch (e) {
            }
        }
    }

    hidden function show(c as Array<Number>) as Void {
        _call = c;
        _until = System.getTimer() + Call.SHOW_MS;
        stopTimer();
        var t = new Timer.Timer();
        try {
            t.start(method(:expire), Call.SHOW_MS, false);
            _timer = t;
        } catch (e) {
            // No timer free: the next redraw after SHOW_MS clears it (see active()).
        }
        WatchUi.requestUpdate();
    }

    function expire() as Void {
        _timer = null;
        _call = null;
        WatchUi.requestUpdate();
    }

    hidden function stopTimer() as Void {
        var t = _timer;
        if (t != null) {
            t.stop();
        }
        _timer = null;
    }

    function active() as Boolean {
        if (_call != null && (_until - System.getTimer()) <= 0) {
            _call = null;
        }
        return _call != null;
    }

    // Hide the call now (a scoring tap or BACK on the score screen).
    function dismiss() as Void {
        if (_call != null) {
            stopTimer();
            _call = null;
            WatchUi.requestUpdate();
        }
    }

    // On screens where a tap would change something unseen (setup, coin, summary):
    // the first tap only hides the call. True when it did.
    function consumeTap() as Boolean {
        if (active()) {
            dismiss();
            return true;
        }
        return false;
    }

    // Draw the call over the whole screen. Call last in a view's onUpdate.
    function draw(dc as Dc) as Void {
        if (!active()) {
            return;
        }
        var c = _call as Array<Number>;
        var k = c[0];
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var ink = Call.fg(k);
        dc.setColor(Call.bg(k), Call.bg(k));
        dc.clear();
        dc.fillRectangle(0, 0, w, h);

        var word = Call.word(k);
        var lines = [word] as Array<String>;
        if (k == Call.DOUBLE_FAULT) {
            lines = ["DOUBLE", "FAULT"] as Array<String>;
        }
        var f = wordFont(dc, h);
        // Largest font in which every line fits across the round screen.
        var fonts = [] as Array<Graphics.FontType>;
        if (f != null) {
            fonts.add(f);
        }
        fonts.add(Graphics.FONT_LARGE);
        fonts.add(Graphics.FONT_MEDIUM);
        var lh = (h * 0.22).toNumber();
        var y0 = cy - (h * 0.05).toNumber() - (lines.size() - 1) * lh / 2;
        dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < lines.size(); i++) {
            var y = y0 + i * lh;
            dc.drawText(cx, y, Ui.fitFont(dc, cx, y, lines[i], fonts), lines[i], Ui.CV);
        }

        var yd = y0 + (lines.size() - 1) * lh + (h * 0.19).toNumber();
        Ui.text(dc, cx, yd, Call.detail(k, c[2]), ink,
                [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);

        var top = Call.serveLabel(c[1]);
        if (c[5] != 0) {
            top = "TEST CALL";
        }
        if (top != null) {
            Ui.text(dc, cx, (h * 0.16).toNumber(), top, ink,
                    [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);
        }
        Ui.text(dc, cx, (h * 0.88).toNumber(), "LINECALL", ink,
                [Graphics.FONT_XTINY] as Array<Graphics.FontType>);
    }

    hidden function wordFont(dc as Dc, h as Number) as Graphics.FontType? {
        if (_word == null || _wordH != h) {
            _wordH = h;
            _word = null;
            if (Graphics has :getVectorFont) {
                _word = Graphics.getVectorFont({
                    :face => ["RobotoCondensedBold", "RobotoBold", "RobotoRegular", "YantramanavRegular"] as Array<String>,
                    :size => (h * 0.24).toNumber()
                });
            }
        }
        return _word;
    }
}

function phoneLink() as PhoneLink {
    return getApp().link;
}
