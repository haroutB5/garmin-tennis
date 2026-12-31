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
//
// 0.6.0, auto scoring (AutoScore.mc): a call may also carry p (the end that
// won the point), r (why) and e (the server's end), and a message with t
// "point" awards a point without a call (a double bounce). With LineCall
// scoring on (match menu) the point is scored on the score screen and shown
// for Auto.SHOW_MS with "BACK = UNDO". Older LineCall builds send none of it.
//
// 0.7.0, close call replays (CloseCall.mc): a message with t "cc" carries a
// close call's replay record. It is kept for "Recent close calls" and, when
// fresh, prompts with the verdict and a REPLAY button (after the call's own
// overlay, if that is showing).
//
// 0.8.0, balls near a line (NearBall.mc): "nb" carries one ball as it was
// measured, "np" a piece of the camera's pictures of it. They do not prompt:
// the score screen's button and the match menu open the last one's replay. A call
// or a point covers an open replay while it shows, as it covers any other screen.
module Call {
    const IN = 0;
    const OUT = 1;
    const FAULT = 2;
    const DOUBLE_FAULT = 3;
    const CLOSE = 4;
    const POINT = 5;     // a point awarded without a call (shown, never parsed)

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
        } else if (k == POINT) {
            return "POINT";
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
        } else if (k == POINT) {
            return [new Attention.VibeProfile(100, 400)] as Array<Attention.VibeProfile>;
        }
        return [new Attention.VibeProfile(60, 100)] as Array<Attention.VibeProfile>;
    }
}

// Owns the phone-message registration, the call on screen and its one expiry
// timer (with ScoreView's two timers that is 3, the Connect IQ limit).
class PhoneLink {
    // This long after a replay closed by itself the score screen takes no tap or button.
    const CLOSED_MS = 700;

    hidden var _call as Array<Number>? = null;
    hidden var _until as Number = 0;
    hidden var _timer as Timer.Timer? = null;
    hidden var _lastSeq as Number = -1;
    hidden var _lastW as Number = -1;
    hidden var _word as Graphics.FontType? = null;
    hidden var _wordH as Number = 0;
    // The award shown with the call: [result (player or Auto.SKIP_*), reason].
    hidden var _aw as Array<Number>? = null;
    // How many calls arrived (shown nowhere; handy in the simulator log).
    var received as Number = 0;
    // LineCall auto scoring (AutoScore.mc); the setting is read in start().
    var auto as AutoScorer = new AutoScorer(Auto.OFF);
    // The score screen while it is shown (ScoreView.onShow / onHide): points are only scored there.
    var scoreView as ScoreView? = null;
    // Close call replays: the prompt on screen, one waiting behind a call, and the replay open (if any).
    hidden var _cc as Array<Number>? = null;
    hidden var _ccUntil as Number = 0;
    hidden var _ccNext as Array<Number>? = null;
    hidden var _ccNextAt as Number = 0;
    var replay as ReplayView? = null;
    // The score screen a replay was opened over: a point LineCall awards meanwhile is still scored.
    var under as ScoreView? = null;
    // When a replay closed without the player asking for it.
    hidden var _closedAt as Number? = null;

    function initialize() {
    }

    // Match menu > LineCall scoring: "I'm at this end now" (Auto.NEAR / FAR) or Auto.OFF.
    function setAutoNow(e as Number, m as TennisMatch?) as Void {
        auto.setNow(e, m);
        Prefs.put(Prefs.K_AUTO, auto.base);
    }

    function start() as Void {
        auto = new AutoScorer(Prefs.get(Prefs.K_AUTO, Auto.OFF));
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
        if (NB.isNear(data)) {
            nearBall(data as Dictionary);
            return;
        }
        var cc = CC.parse(data);
        if (cc != null) {
            closeCall(cc, data as Dictionary);
            return;
        }
        var c = Call.parse(data);
        var a = Auto.parse(data);
        if (c == null && a == null) {
            return;
        }
        var nowS = Time.now().value();
        if (c != null) {
            if (Call.isStale(c[4], nowS)) {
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
        }
        var r = Auto.NO_AWARD;
        var ev = 0;
        var ctl = getApp().controller;
        var open = replay;
        if (a != null) {
            // Under a replay the score screen is still the one in use.
            var sv = scoreView == null && open != null ? under : scoreView;
            var m = (ctl != null && sv != null && !ctl.paused) ? ctl.match : null;
            r = auto.onAward(a, System.getTimer(), nowS, m);
            if (r >= 0 && ctl != null && sv != null) {
                ev = ctl.pointWith(r, false);
                auto.applied(r, System.getTimer(), ctl.match);
                // (Under a replay nobody sees it, and its timer would be one more than an app may have.)
                if ((ev & Tennis.EV_MATCH) == 0 && sv == scoreView) {
                    sv.flash(r);
                }
            }
            if (a[0] != 0) {
                received++;
                System.println("PhoneLink award " + (a[0] == Auto.NEAR ? "NEAR" : "FAR") + " " + Auto.reasonWord(a[1]) + " n=" + a[2] + " -> " + r);
            }
        }
        // A new call or point while a replay nobody has touched for a while is open: play has gone on, the score is
        // wanted. Before that it shows over the replay, which goes on after it.
        if ((c != null || r >= 0) && open != null && open.idleMs() > NV.PLAY_MS) {
            closeReplay(WatchUi.SLIDE_IMMEDIATE);
            open = null;
        }
        var shown = r >= 0 || r == Auto.SKIP_ENDS;
        var vibe = [] as Array<Attention.VibeProfile>;
        if (c != null) {
            show(c, shown ? Auto.SHOW_MS : Call.SHOW_MS, a != null && a[0] != 0 ? [r, a[1]] as Array<Number> : null);
            vibe = Call.vibe(c[0]);
        } else if (shown) {
            var p = a as Array<Number>;
            show([Call.POINT, 0, 0, p[2], p[3], 0] as Array<Number>, Auto.SHOW_MS, [r, p[1]] as Array<Number>);
            vibe = Call.vibe(Call.POINT);
        } else {
            return;
        }
        // A game, set or change of ends won by the award: its buzz after the call's.
        if (r >= 0 && (ev & (Tennis.EV_GAME | Tennis.EV_SET | Tennis.EV_MATCH)) != 0) {
            vibe.add(new Attention.VibeProfile(0, 250));
            vibe.addAll(MatchController.vibeFor(ev));
        }
        if (Attention has :vibrate) {
            try {
                Attention.vibrate(vibe);
            } catch (e) {
            }
        }
        if (r >= 0 && ctl != null && (ev & Tennis.EV_MATCH) != 0) {
            if (open != null) {
                closeReplay(WatchUi.SLIDE_IMMEDIATE);
            }
            ctl.pause();
            showSummary(ctl);
        }
    }

    // A ball near a line, or a piece of its pictures. No buzz and no prompt: play goes on, the button is there.
    hidden function nearBall(d as Dictionary) as Void {
        var b;
        var words = false;
        if ((d.get("t") as String).equals("nb")) {
            b = NB.parse(d);
            if (b == null) {
                return;
            }
            var w = Call.num((d.get("w") as Object?), 0);
            b.cameAt = w <= 0 || Time.now().value() - w <= NB.FRESH_S ? System.getTimer() : 0;
            if (NB.keep(b)) {
                received++;
            }
            b = NB.byId(b.id);
            if (b == null) {
                return;
            }
            words = true;
            System.println("PhoneLink near ball " + b.word + " " + b.dist + " t=" + System.getTimer());
        } else {
            b = NB.piece(d);
            if (b == null) {
                return;
            }
            var p = b.pics;
            if (p != null && NB.open == null && b == NB.last()) {
                p.work(NB.STEPS);
            }
            System.println("PhoneLink pictures " + (b.none ? "none" : (b.pics as NearPics).upTo + " of " + (b.pics as NearPics).total) + " t=" + System.getTimer());
        }
        var v = replay;
        if (v != null && v instanceof NearView && v.ball() == b) {
            v.changed(words);
        }
        WatchUi.requestUpdate();
    }

    // Closes the open replay without the player having asked for it.
    function closeReplay(slide as WatchUi.SlideType) as Void {
        _closedAt = System.getTimer();
        WatchUi.popView(slide);
    }

    // A replay has just closed by itself: a tap or BACK that comes now was meant for it, and on the score screen
    // it would score or take back a point.
    function justClosed() as Boolean {
        var t = _closedAt;
        return t != null && System.getTimer() - t < CLOSED_MS;
    }

    // The replay of a ball near a line, over the screen that is open (in place of another replay).
    function openNear(b as NearBall) as Void {
        var v = replay;
        if (v != null && v instanceof NearView) {
            v.show(b);
            return;
        }
        var n = new NearView(b);
        if (v != null) {
            WatchUi.switchToView(n, new NearDelegate(n), WatchUi.SLIDE_IMMEDIATE);
        } else {
            WatchUi.pushView(n, new NearDelegate(n), WatchUi.SLIDE_UP);
        }
    }

    // A close call's record: kept for the list; a fresh one prompts (after a
    // call still on screen), with a short buzz.
    hidden function closeCall(r as Array<Number>, d as Dictionary) as Void {
        if (!CC.remember(r)) {
            return;   // the same record again (a retried send)
        }
        received++;
        var w = Call.num((d.get("w") as Object?), 0);
        var fresh = w <= 0 || Time.now().value() - w <= CC.FRESH_S;
        System.println("PhoneLink close call " + CC.kindWord(r) + " m=" + r[10] + " fresh=" + fresh + " t=" + System.getTimer());
        if (!fresh) {
            return;
        }
        if (active()) {
            // The call's own overlay first (it buzzed already); the prompt when it goes.
            _ccNext = r;
            _ccNextAt = System.getTimer();
            return;
        }
        prompt(r, true);
    }

    hidden function prompt(r as Array<Number>, buzz as Boolean) as Void {
        _cc = r;
        _ccUntil = System.getTimer() + CC.PROMPT_MS;
        stopTimer();
        var t = new Timer.Timer();
        try {
            t.start(method(:expire), CC.PROMPT_MS, false);
            _timer = t;
        } catch (e) {
        }
        if (Attention has :vibrate) {
            try {
                Attention.vibrate(buzz ? [new Attention.VibeProfile(70, 180)] as Array<Attention.VibeProfile>
                                       : [new Attention.VibeProfile(40, 60)] as Array<Attention.VibeProfile>);
            } catch (e) {
            }
        }
        WatchUi.requestUpdate();
    }

    // The call went: a close call waiting behind it prompts now (if it is still fresh).
    hidden function promoteCloseCall() as Void {
        var r = _ccNext;
        _ccNext = null;
        if (r != null && System.getTimer() - _ccNextAt < CC.PROMPT_MS) {
            prompt(r, false);
        }
    }

    function promptActive() as Boolean {
        if (_cc != null && (_ccUntil - System.getTimer()) <= 0) {
            _cc = null;
        }
        return _cc != null && !active();
    }

    hidden function hidePrompt() as Void {
        _cc = null;
        stopTimer();
        WatchUi.requestUpdate();
    }

    // A tap while the prompt shows: on REPLAY it plays, anywhere else it only hides the prompt.
    // True when the tap was the prompt's.
    function promptTap(evt as WatchUi.ClickEvent) as Boolean {
        if (!promptActive()) {
            return false;
        }
        var r = _cc as Array<Number>;
        var xy = evt.getCoordinates();
        var ds = System.getDeviceSettings();
        var b = CCDraw.replayButton(ds.screenWidth, ds.screenHeight);
        var pad = ds.screenHeight / 20;
        hidePrompt();
        if (xy[0] >= b[0] - pad && xy[0] <= b[0] + b[2] + pad && xy[1] >= b[1] - pad && xy[1] <= b[1] + b[3] + pad) {
            openReplay(r, null);
        }
        return true;
    }

    // START while the prompt shows: play it.
    function promptKey() as Boolean {
        if (!promptActive()) {
            return false;
        }
        var r = _cc as Array<Number>;
        hidePrompt();
        openReplay(r, null);
        return true;
    }

    // BACK while the prompt shows: hide it only.
    function promptBack() as Boolean {
        if (!promptActive()) {
            return false;
        }
        hidePrompt();
        return true;
    }

    // Play a record: in the replay already open, or a new one over the current screen.
    // at: a fixed moment (seconds) for the simulator's screenshots, else null.
    function openReplay(r as Array<Number>, at as Float?) as Void {
        // LineCall 0.6.0 sends the same ball with its flight and pictures as well.
        var b = at == null ? NB.ofRecord(r) : null;
        if (b != null) {
            openNear(b);
            return;
        }
        var v = replay;
        if (v != null) {
            v.play(r, at);
            return;
        }
        v = new ReplayView(r);
        v.frozen = at;
        WatchUi.pushView(v, new ReplayDelegate(v), WatchUi.SLIDE_UP);
    }

    hidden function show(c as Array<Number>, ms as Number, aw as Array<Number>?) as Void {
        if (promptActive()) {
            // A new call over a close call prompt: the prompt comes back after it.
            _ccNext = _cc;
            _ccNextAt = System.getTimer();
        }
        _cc = null;
        _call = c;
        _aw = aw;
        _until = System.getTimer() + ms;
        stopTimer();
        var t = new Timer.Timer();
        try {
            t.start(method(:expire), ms, false);
            _timer = t;
        } catch (e) {
            // No timer free: the next redraw after SHOW_MS clears it (see active()).
        }
        WatchUi.requestUpdate();
    }

    function expire() as Void {
        _timer = null;
        if (_call != null) {
            _call = null;
            promoteCloseCall();
        } else {
            _cc = null;
        }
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
            promoteCloseCall();
        }
        return _call != null;
    }

    // Hide the call now (a scoring tap or BACK on the score screen).
    function dismiss() as Void {
        if (_call != null) {
            stopTimer();
            _call = null;
            promoteCloseCall();
            WatchUi.requestUpdate();
        }
    }

    // On screens where a tap would change something unseen (setup, coin, summary) or
    // is not for the score (a replay): the first tap only hides the call. True when it did.
    function consumeTap() as Boolean {
        if (active()) {
            dismiss();
            return true;
        }
        return false;
    }

    // consumeTap, and a close call prompt's tap (REPLAY plays, elsewhere hides).
    function consumeTapAt(evt as WatchUi.ClickEvent) as Boolean {
        return promptTap(evt) || consumeTap();
    }

    // Draw the call over the whole screen. Call last in a view's onUpdate.
    function draw(dc as Dc) as Void {
        if (!active()) {
            if (promptActive()) {
                CCDraw.prompt(dc, _cc as Array<Number>);
            }
            return;
        }
        var c = _call as Array<Number>;
        var k = c[0];
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var ink = Call.fg(k);
        var bg = Call.bg(k);
        var word = Call.word(k);
        var lines = [word] as Array<String>;
        if (k == Call.DOUBLE_FAULT) {
            lines = ["DOUBLE", "FAULT"] as Array<String>;
        }
        var detail = Call.detail(k, c[2]);
        var top = Call.serveLabel(c[1]);
        if (c[5] != 0) {
            top = "TEST CALL";
        }
        var bottom = "LINECALL";
        // Auto scoring: who got the point, or why it was not scored.
        var aw = _aw;
        if (aw != null) {
            var r = aw[0];
            if (r >= 0) {
                var name = r == Tennis.ME ? "ME" : "THEM";
                if (k == Call.POINT) {
                    bg = r == Tennis.ME ? Ui.ME_C : Ui.OPP_C;
                    ink = 0x000000;
                    lines = ["POINT", name] as Array<String>;
                    detail = Auto.reasonWord(aw[1]);
                    top = "LINECALL";
                } else {
                    top = "POINT " + name;
                }
                // Over a replay BACK only hides the call.
                if (replay == null) {
                    bottom = "BACK = UNDO";
                }
            } else if (r == Auto.SKIP_ENDS) {
                if (k == Call.POINT) {
                    bg = Call.AMBER_BG;
                    ink = 0x000000;
                    lines = ["CHECK", "YOUR END"] as Array<String>;
                    detail = "not scored";
                    top = "LINECALL";
                }
                bottom = "CHECK YOUR END";
            } else if (r == Auto.SKIP_MANUAL || r == Auto.SKIP_RECENT) {
                bottom = "ALREADY SCORED";
            }
        }
        dc.setColor(bg, bg);
        dc.clear();
        dc.fillRectangle(0, 0, w, h);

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
        Ui.text(dc, cx, yd, detail, ink,
                [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);

        if (top != null) {
            Ui.text(dc, cx, (h * 0.16).toNumber(), top, ink,
                    [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);
        }
        Ui.text(dc, cx, (h * 0.88).toNumber(), bottom, ink,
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
