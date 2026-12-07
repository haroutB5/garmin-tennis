import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Attention;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Sensor;
import Toybox.System;

// Glue between the pure scoring engine, the activity recording and the clock.
class MatchController {
    var match as TennisMatch;
    var matchNo as Number = 1;
    var paused as Boolean = false;
    var recording as Boolean = false;

    hidden var _fmt as Number;
    hidden var _deuce as Number;
    hidden var _final as Number;
    hidden var _first as Number;

    hidden var _session as ActivityRecording.Session? = null;
    hidden var _lapsAdded as Number = 0;          // sets of this match already closed as laps
    hidden var _prevScores as String = "";        // earlier matches on the same activity
    hidden var _prev as Array<Number> = [0, 0, 0, 0, 0, 0]; // earlier matches: setsMe, setsOpp, srvWon, srvPts, retWon, retPts

    // Clock (ms of un-paused time), independent of the recording so it works without one.
    hidden var _accum as Number = 0;
    hidden var _resumedAt as Number = 0;
    hidden var _matchStart as Number = 0;
    var matchEndMs as Number = -1;

    // FIT developer fields
    hidden var _fLapMe as FitContributor.Field? = null;
    hidden var _fLapOpp as FitContributor.Field? = null;
    hidden var _fLapSrv as FitContributor.Field? = null;
    hidden var _fLapRet as FitContributor.Field? = null;
    hidden var _fSetsMe as FitContributor.Field? = null;
    hidden var _fSetsOpp as FitContributor.Field? = null;
    hidden var _fSrvWon as FitContributor.Field? = null;
    hidden var _fSrvPts as FitContributor.Field? = null;
    hidden var _fRetWon as FitContributor.Field? = null;
    hidden var _fRetPts as FitContributor.Field? = null;
    hidden var _fScore as FitContributor.Field? = null;

    function initialize(fmt as Number, deuce as Number, fin as Number, first as Number) {
        _fmt = fmt;
        _deuce = deuce;
        _final = fin;
        _first = first;
        match = new TennisMatch(fmt, deuce, fin, first);
        _resumedAt = System.getTimer();
    }

    // ---- recording ---------------------------------------------------------

    function startRecording() as Void {
        try {
            Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        } catch (e) {
        }
        startGps();
        if (!(Toybox has :ActivityRecording)) {
            return;
        }
        try {
            var s = ActivityRecording.createSession({
                :name => "Tennis",
                :sport => tennisSport(),
                :subSport => Activity.SUB_SPORT_GENERIC
            });
            _session = s;
            createFields(s);
            s.start();
            recording = true;
            writeFields();
        } catch (e) {
            _session = null;
            recording = false;
        }
    }

    // GPS on for the whole match so the recording gets real distance and speed.
    hidden var _gpsOn as Boolean = false;

    hidden function startGps() as Void {
        if (_gpsOn || !(Toybox has :Position)) {
            return;
        }
        try {
            Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
            _gpsOn = true;
        } catch (e) {
            _gpsOn = false;
        }
    }

    function stopGps() as Void {
        if (!_gpsOn) {
            return;
        }
        _gpsOn = false;
        try {
            Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
        } catch (e) {
        }
    }

    // The session reads positions itself; the callback only keeps the stream alive.
    function onPosition(info as Position.Info) as Void {
    }

    // Tennis where the firmware knows it; otherwise a generic activity.
    hidden function tennisSport() as Activity.Sport {
        if (Activity has :SPORT_TENNIS) {
            return Activity.SPORT_TENNIS;
        }
        return Activity.SPORT_GENERIC;
    }

    hidden function createFields(s as ActivityRecording.Session) as Void {
        var lap = {:mesgType => FitContributor.MESG_TYPE_LAP};
        var ses = {:mesgType => FitContributor.MESG_TYPE_SESSION};
        _fLapMe = s.createField("set_games_me", 0, FitContributor.DATA_TYPE_UINT8, lap);
        _fLapOpp = s.createField("set_games_opp", 1, FitContributor.DATA_TYPE_UINT8, lap);
        _fLapSrv = s.createField("set_serve_won", 2, FitContributor.DATA_TYPE_UINT16, lap);
        _fLapRet = s.createField("set_return_won", 3, FitContributor.DATA_TYPE_UINT16, lap);
        _fSetsMe = s.createField("sets_me", 4, FitContributor.DATA_TYPE_UINT8, ses);
        _fSetsOpp = s.createField("sets_opp", 5, FitContributor.DATA_TYPE_UINT8, ses);
        _fSrvWon = s.createField("serve_pts_won", 6, FitContributor.DATA_TYPE_UINT16, ses);
        _fSrvPts = s.createField("serve_pts", 7, FitContributor.DATA_TYPE_UINT16, ses);
        _fRetWon = s.createField("return_pts_won", 8, FitContributor.DATA_TYPE_UINT16, ses);
        _fRetPts = s.createField("return_pts", 9, FitContributor.DATA_TYPE_UINT16, ses);
        _fScore = s.createField("match_score", 10, FitContributor.DATA_TYPE_STRING,
                                {:mesgType => FitContributor.MESG_TYPE_SESSION, :count => 64});
    }

    hidden function set(f as FitContributor.Field?, v as Numeric or String) as Void {
        if (f != null) {
            f.setData(v);
        }
    }

    // Lap fields describe one set; session fields the whole activity.
    hidden function writeFields() as Void {
        if (_session == null) {
            return;
        }
        var m = match;
        var h = m.history;
        if (h.size() > _lapsAdded) {
            writeLap(h[_lapsAdded]);
        } else {
            set(_fLapMe, m.games[0]);
            set(_fLapOpp, m.games[1]);
            set(_fLapSrv, m.setSrvWon[0]);
            set(_fLapRet, m.setSrvPlayed[1] - m.setSrvWon[1]);
        }
        set(_fSetsMe, _prev[0] + m.sets[0]);
        set(_fSetsOpp, _prev[1] + m.sets[1]);
        set(_fSrvWon, _prev[2] + m.myServeWon());
        set(_fSrvPts, _prev[3] + m.myServePlayed());
        set(_fRetWon, _prev[4] + m.myReturnWon());
        set(_fRetPts, _prev[5] + m.myReturnPlayed());
        var sc = allScores();
        set(_fScore, sc.length() > 63 ? sc.substring(sc.length() - 63, sc.length()) as String : sc);
    }

    hidden function writeLap(e as Array<Number>) as Void {
        set(_fLapMe, e[0]);
        set(_fLapOpp, e[1]);
        set(_fLapSrv, e[Tennis.H_SW_ME]);
        set(_fLapRet, e[Tennis.H_SP_OPP] - e[Tennis.H_SW_OPP]);
    }

    // A set's lap is closed once the next set has started (so undoing a
    // set-winning point straight away does not leave a stray lap).
    hidden function closeLaps() as Void {
        var h = match.history;
        if (h.size() < _lapsAdded) {
            _lapsAdded = h.size(); // undone across a closed lap: the lap stays, numbering resyncs
        }
        var started = (match.pts[0] + match.pts[1] + match.games[0] + match.games[1]) > 0;
        while (h.size() > _lapsAdded && (started || h.size() > _lapsAdded + 1)) {
            var s = _session;
            if (s != null) {
                writeLap(h[_lapsAdded]);
                try {
                    s.addLap();
                } catch (e) {
                }
            }
            _lapsAdded += 1;
        }
    }

    function allScores() as String {
        var cur = match.scoreString();
        if (!match.over) {
            var standalone = match.format == Tennis.FMT_TB7 || match.format == Tennis.FMT_TB10;
            if ((standalone || match.isSuperTb()) && (match.pts[0] + match.pts[1] > 0)) {
                cur += (cur.length() > 0 ? " " : "") + "[" + match.pts[0].toString() + "-" + match.pts[1].toString() + "]*";
            } else if (match.games[0] + match.games[1] > 0) {
                cur += (cur.length() > 0 ? " " : "") + match.games[0].toString() + "-" + match.games[1].toString() + "*";
            }
        }
        if (_prevScores.length() == 0) {
            return cur;
        }
        if (cur.length() == 0) {
            return _prevScores;
        }
        return _prevScores + " | " + cur;
    }

    function pause() as Void {
        if (paused) {
            return;
        }
        paused = true;
        _accum += System.getTimer() - _resumedAt;
        var s = _session;
        if (s != null && s.isRecording()) {
            s.stop();
        }
    }

    function resume() as Void {
        if (!paused) {
            return;
        }
        paused = false;
        _resumedAt = System.getTimer();
        var s = _session;
        if (s != null && !s.isRecording()) {
            s.start();
        }
    }

    function save() as Boolean {
        return finish(true);
    }

    function discard() as Boolean {
        return finish(false);
    }

    hidden function finish(keep as Boolean) as Boolean {
        stopGps();
        var s = _session;
        _session = null;
        recording = false;
        if (s == null) {
            return false;
        }
        try {
            writeFieldsTo(s);
            if (s.isRecording()) {
                s.stop();
            }
            return keep ? s.save() : s.discard();
        } catch (e) {
            return false;
        }
    }

    hidden function writeFieldsTo(s as ActivityRecording.Session) as Void {
        _session = s;
        writeFields();
        _session = null;
    }

    function saveIfRecording() as Void {
        if (_session != null) {
            save();
        }
    }

    // Same activity, new match (one lap per set continues); first = who serves first.
    function nextMatch(first as Number) as Void {
        _first = first;
        var m = match;
        _prev[0] += m.sets[0];
        _prev[1] += m.sets[1];
        _prev[2] += m.myServeWon();
        _prev[3] += m.myServePlayed();
        _prev[4] += m.myReturnWon();
        _prev[5] += m.myReturnPlayed();
        _prevScores = allScores();
        var s = _session;
        if (s != null) {
            try {
                s.addLap();
            } catch (e) {
            }
        }
        matchNo += 1;
        match = new TennisMatch(_fmt, _deuce, _final, _first);
        _lapsAdded = 0;
        _matchStart = clockMs();
        matchEndMs = -1;
        resume();
        writeFields();
    }

    // ---- scoring -----------------------------------------------------------

    // Before the first point only: the other player serves first.
    function swapFirstServer() as Void {
        if (match.pointCount == 0) {
            _first = 1 - match.firstServer;
            match = new TennisMatch(_fmt, _deuce, _final, _first);
            writeFields();
        }
    }

    function point(w as Number) as Number {
        return pointWith(w, true);
    }

    // buzzIt false: the caller buzzes (LineCall auto scoring buzzes the call, then vibeFor(ev)).
    function pointWith(w as Number, buzzIt as Boolean) as Number {
        var ev = match.point(w);
        if (ev == 0 && match.over) {
            return 0;
        }
        afterChange();
        if (buzzIt) {
            buzz(ev);
        }
        return ev;
    }

    function undo() as Boolean {
        var ok = match.undo();
        if (ok) {
            afterChange();
            buzz(-1);
        }
        return ok;
    }

    hidden function afterChange() as Void {
        if (match.over) {
            if (matchEndMs < 0) {
                matchEndMs = clockMs();
            }
        } else {
            matchEndMs = -1;
        }
        closeLaps();
        writeFields();
    }

    hidden function buzz(ev as Number) as Void {
        if (!(Attention has :vibrate)) {
            return;
        }
        try {
            Attention.vibrate(vibeFor(ev));
        } catch (e) {
        }
    }

    // The buzz for point() events (ev < 0: an undo).
    static function vibeFor(ev as Number) as Array<Attention.VibeProfile> {
        var p;
        if (ev < 0) {
            p = [new Attention.VibeProfile(30, 60), new Attention.VibeProfile(0, 80), new Attention.VibeProfile(30, 60)];
        } else if ((ev & (Tennis.EV_MATCH | Tennis.EV_SET)) != 0) {
            p = [new Attention.VibeProfile(100, 500)];
        } else if ((ev & Tennis.EV_CHANGE_ENDS) != 0) {
            p = [new Attention.VibeProfile(80, 150), new Attention.VibeProfile(0, 100),
                 new Attention.VibeProfile(80, 150), new Attention.VibeProfile(0, 100),
                 new Attention.VibeProfile(80, 150)];
        } else if ((ev & Tennis.EV_GAME) != 0) {
            p = [new Attention.VibeProfile(80, 150), new Attention.VibeProfile(0, 100), new Attention.VibeProfile(80, 150)];
        } else {
            p = [new Attention.VibeProfile(50, 60)];
        }
        return p as Array<Attention.VibeProfile>;
    }

    // ---- clock -------------------------------------------------------------

    function clockMs() as Number {
        return paused ? _accum : _accum + (System.getTimer() - _resumedAt);
    }

    function matchMs() as Number {
        var end = matchEndMs >= 0 ? matchEndMs : clockMs();
        return end - _matchStart;
    }

    static function fmtTime(ms as Number) as String {
        var s = ms / 1000;
        var h = s / 3600;
        var m = (s / 60) % 60;
        var sec = s % 60;
        if (h > 0) {
            return h.toString() + ":" + m.format("%02d") + ":" + sec.format("%02d");
        }
        return m.toString() + ":" + sec.format("%02d");
    }

    function heartRate() as Number? {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        return null;
    }
}
