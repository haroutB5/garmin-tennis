# Rally Tally

A tennis scorekeeper for the Garmin **Venu 3** (Connect IQ watch app, Monkey C).
Tap the top or bottom half of the screen to score, and it records the match as
a Garmin **Tennis** activity (HR, one lap per set, serve/return points won).

Besides best-of-3/5/unlimited sets, it has two standalone tiebreak formats:
**Tiebreak to 7** and **Tiebreak to 10**.

![screens](docs/contact-sheet.png)

## On the watch

| Action | What it does |
|---|---|
| Tap **top half** | Point to the opponent ("THEM") |
| Tap **bottom half** | Point to me ("ME") |
| Tap the **middle band** (±32 px) | Nothing. It's a dead zone, so a sloppy tap on the line doesn't score |
| Tap **▶ REPLAY** in the middle band (0.8.0) | The replay of the last ball near a line (it is there once LineCall sent one) |
| **BACK** (bottom button) or swipe right from the left edge | Undo the last point (up to 50) |
| **START** (top button) or hold BACK | Match menu: Pause/Resume, Replay near line, End match, Swap server (before the first point), LineCall scoring, Balls near a line (Close calls until LineCall sent one), Back to score |

* A second tap within 0.4 s is ignored (double taps, sweat smears).
* The watch buzzes once for a point, twice for a game, three times for **change ends**, and long for a set or match.
* While paused, taps don't score.
* At match point the summary opens automatically, with **Next match**, **Discard** and **Save** buttons (START opens the same choices as a menu). BACK on the summary undoes the winning point.

Screen: big white points on black, top half = them (orange), bottom half = me
(cyan). In set formats the games of the current set sit in the coloured box
beside the points; in a standalone tiebreak the same place shows the name.

**Court (where to serve from):** on the right is a top-down court, seen from
your end: them at the top, you at the bottom, net across the middle (the same
halves you tap). The server is the yellow ball behind their baseline, on the
side they serve from, and the service box the serve must land in (the
diagonal one) is filled. The server's backcourt says **DEUCE** or **AD**.
Deuce is the server's own right: screen-right when you serve, screen-left
when they serve (they face you). In games the side follows the points played
(even = deuce); in a tiebreak the server goes 1 then 2-2 and the side
alternates every point. On a **golden or star point** the receiver chooses:
both of their boxes are outlined, the ball waits in the middle and their
backcourt says **PICK**.

The middle band has the completed sets (columns: them on top, me below, the
set winner in colour) and the match time (the only timer; red while paused).
The header shows SET n / DEUCE / ADVANTAGE / GOLDEN POINT / STAR POINT /
TIEBREAK / CHANGE ENDS, and the footer heart rate and the time of day.

## Line calls from LineCall (0.5.0)

With the **LineCall** phone app (Android, a phone on a tripod that calls the
lines) and Garmin Connect on the same phone, each call LineCall makes shows up
on the watch while Rally Tally is open:

* **OUT** and **FAULT**: one long strong buzz, the screen turns **red** with the
  word and how far out (e.g. *34 cm out*), and *1st serve* / *2nd serve* on top for serves.
* **DOUBLE FAULT**: two long buzzes, red.
* **CLOSE** (too near the line for LineCall to call): two short buzzes, **amber**.
* **IN** only if *Also send IN* is on in LineCall: one short buzz, green.
* It stays 2.5 s, then the score is back. A tap on a half still scores (and hides
  it); BACK still undoes. On the setup, coin and summary screens the first tap only hides it.
* Calls that waited more than 20 s (sent while Rally Tally was closed) are dropped.
* *Send test call* in LineCall (Settings > Garmin watch) shows **TEST CALL / OUT**.

Message format: `source/PhoneLink.mc` and `source/AutoScore.mc` (and
`watch/WatchProtocol.kt` in linecall-android).

### LineCall scoring (0.6.0, auto scoring)

With LineCall 0.4.1 or later ("Score points on the watch", on by default) the
phone also says who won a point, **only when it is sure**:

* **DOUBLE FAULT**: the receiver's point.
* **OUT** on a rally ball: the point of the player who did not hit it.
* **A clear double bounce**: the point of the player who hit into that half
  (the second bounce must be where the ball's own flight out of the first
  bounce puts it, and nothing comes back over the net for 1.5 s).
* Anything else (CLOSE, a ball into the net, a lost ball, a first-serve fault,
  an IN) scores nothing: tap it as before.

Turn it on in the match menu (START): **LineCall scoring** > *Camera end* (the
phone is behind you) or *Far end* (the phone is across the net), **where you
stand now**. Off is the default and stays remembered. The watch follows the
change of ends itself (it counts them from the score), so set it once per
match; a new match reminds you (*Auto: camera end*) and the footer says
**AUTO** while it is on.

* A point it scores shows for 3 s: the call (red OUT / DOUBLE FAULT) with
  **POINT ME** / **POINT THEM** on top, or, for a double bounce, **POINT / ME**
  (cyan) or **POINT / THEM** (orange). The bottom says **BACK = UNDO**: BACK
  undoes it as any point.
* **No double counting**: if you tap a half within 6 s after it scored, the
  same player does nothing (*Scored by LineCall*), the other player moves the
  point (*Changed: ME*). If you already tapped within 6 s before it arrives, it
  is not scored (*ALREADY SCORED* on the call). The same message twice (same
  sequence number and stamp) scores once.
* **Ends check**: each serve call says which end served. If that disagrees with
  the score's server and your end, nothing is scored (*CHECK YOUR END*, footer
  *END?*) until a serve call agrees again or you set your end in the menu.
* Points are scored only on the score screen, not while paused, and not from
  a message more than 10 s old.

Simulator screenshots (`docs/screenshots/auto/`, from `scenario-autoscore.sh`):
an OUT scored for ME, a double bounce for THEM, a tap after an award, a tap
that moves the point, CHECK YOUR END, and an award after a manual tap.

![calls](docs/calls-sheet.png)

### Close call replays (0.7.0)

With the LineCall release after 0.5.23, each **close call** (a bounce the phone shows a
Line zoom replay for: the same test as LineCall's own *Close calls* list) also
comes to the watch as one small message, and the watch draws the replay itself:

* **Prompt**: two buzzes, then 8 s of *LINECALL · CLOSE CALL*, the verdict
  chip (**IN** lime, **OUT** red, **TOO CLOSE TO CALL** amber), the distance
  (*3.5 cm out*, *2.4 cm on the line*), where and when (*near service line ·
  serve · 20:55*) and a lime **REPLAY** button. Tap REPLAY or press START to
  play it; a tap elsewhere or BACK only hides it (it never scores or undoes).
  If a call is showing (the red FAULT), the prompt waits until it ends.
* **Replay** (about 5.5 s, drawn on the watch): the court from behind the
  baseline with a *CLOSE CALL* chip, the camera comes down over the mark and
  to the ground looking across the line; the verdict lands with the lime
  overlap on the paint (IN) or the red gap to the line (OUT), or the soft
  ±2 sigma halo when it is too close to call. It ends **from above, to scale**
  (the width it covers is written when it is more than 26 cm; the halo, 2 sigma
  capped at 1.5 m as on the phone, widens it to 3 m at most and then runs off the
  round edge, so the mark and the line stay readable), with
  the readout (*±1.0 cm · near service line*). A tap skips to the end, or plays
  it again; BACK closes it.
* **Recent close calls**: the last 5, newest first, kept across matches. Open
  them from the match menu (START > **Close calls**, which says the last one)
  or by holding BACK on the setup screen; tap one to replay it.
* A record that waited more than 60 s (sent while Rally Tally was closed) is
  kept in the list without a prompt. The same record twice is kept once.

**Message** (`source/CloseCall.mc`, `CC.parse`): `{"t": "cc", "r": [17 ints],
"n": seq, "w": epoch s}`. `r` is LineCall's close call record, version 1:

| # | Field | Unit |
|---|---|---|
| 0 | version (1) | |
| 1 | kind: 0 IN, 1 OUT, 2 FAULT, 3 DOUBLE FAULT, 4 CLOSE (too close to call) | |
| 2 | line: 0 baseline, 1 sideline, 2 service line, 3 centre line, 4 corner, 5 other | |
| 3 | flags: 1 far half, 2 serve | |
| 4, 5 | out of the court through the deciding edge, unit vector | x1000 |
| 6, 7 | foot: the point on the line's outer edge nearest the mark, court metres (x across, y along, near half y < 0) | 1e-4 m |
| 8, 9 | the mark's centre along the line / out of the court, from the foot | 1e-4 m |
| 10 | margin: the ball's edge to the line's outer edge, + out | 1e-4 m |
| 11 | one-sigma error toward the line | 1e-4 m |
| 12 | skid: first touch to where the ball left the court | 1e-4 m |
| 13 | direction of travel in the line frame (9000 = straight out) | 1/100 degree |
| 14 | ball radius | 1e-4 m |
| 15 | how far the judge moved the line | 1e-4 m |
| 16 | when | epoch s |

17 integers per message. The watch rebuilds the mark, the line and the camera
path from it (the same geometry as the phone's replay), so no pictures are sent.
Peak memory in the simulator during a replay: about 92 KB of 782 KB.

Simulator screenshots (`docs/screenshots/closecall/`, from `scenario-closecall.sh`):
a FAULT call then its prompt, the live replay (overview, above the mark, the
verdict at ground level, the end from above), the score after a replay, the IN
and too-close prompts, every verdict near and far at ground level and from above,
the recent list and the match menu item.

![close calls](docs/screenshots/closecall/contact-sheet.jpg)

### Balls near a line (0.8.0)

With LineCall 0.6.0 or later (Settings > Garmin watch > *Replay on the watch*, on by
default) every ball that landed near a line at the phone's end or the far one comes to
the watch, **called or not**, and the last one can be looked at again without the phone
(LineCall leaves out balls only sent back between points):

* **▶ REPLAY** in the middle of the score screen: a lime pill for 20 s after the ball
  landed, then a round button that stays. Its bright part is how much of the camera's
  pictures has come. No buzz and no prompt. A tap a little above or below it opens the
  replay as well and never scores.
* **The replay**, by itself, about 10 s:
  1. *The flight LineCall measured*, drawn, at half speed: over the net, onto the court,
     away again. Then **from above, to scale**: the mark, its error, the line, the word
     (**OUT**, **FAULT**, **IN**, **TOO CLOSE TO CALL**, or a grey **NOT CALLED**) and the distance.
  2. *What the camera saw*: its own pictures, filling the screen, in slow motion
     (*15 ms before*, *7 ms after*).
  3. *The picture nearest the touch*, closer (*TOUCH*, or how many ms before or after it
     the camera took it): bare for a second, then with the line's outer
     edge (lime), its inner edge (thin) and the mark. The edges stay open beside the ball:
     nothing covers the place that is to be judged. *by the paint: 20 cm past* is the
     distance measured from the paint in that picture, when it differs from the one by LineCall's line.
* **Hands on**: tap the left or right side for one picture back or on, the middle to stop
  and play, swipe up or down for the drawing from above and back, START from the
  beginning, BACK closes. Left alone it closes after 75 s.
* **Also** in the match menu: *Replay near line* (second entry) and *Balls near a line*,
  the last 8 in the order they landed, kept across matches. Their pictures are kept for the newest 3 (and the one
  that is open) and until the app closes. During a match BACK on a ball opened from the list leads to the score.
* **Play goes on**: a call shows over an open replay at once, and a point LineCall awards is scored under it. The
  replay stands still meanwhile and goes on where it was. A tap, a swipe, START or BACK while the call shows only hides
  the call. A replay nobody has touched for 20 s closes with the next call or point: the score is there again, with BACK = UNDO.
  (For 0.7 s after a replay closed by itself the score screen takes no tap or button: it was meant for the replay.)
* The far end of the court is measured with a few camera dots only: *rough* stands with it.
* The watch **only receives**. It cannot overrule a call (that is on the phone). Messages
  that cross between phone and watch can freeze a watch app
  ([Garmin bug report CIQQA-4866](https://forums.garmin.com/developer/connect-iq/i/bug-reports/instinct-2-watch-app-stops-drawing-and-stops-receiving-phone-messages-iq-when-phone-and-watch-messages-cross)),
  and a frozen score is worse than a call that is judged on the phone.
* *Send test call* in LineCall also sends a drawn ball near a line with pictures: the way
  to try this at home. LineCall's settings then say how long the pictures took.

**Messages.** `source/NearBall.mc` describes every field at its top (the phone's side is
`watch/WatchBall.kt` and `watch/WatchPictures.kt` in linecall-android; change both together):

* `{"t": "nb", ...}`: one ball. The 17 integers of a close call record (kind 5 = not called),
  its flight as 25 integers (three numbers for each power of the time, before and after the touch, in the line's own
  frame), and the phone's own words for the call, the distance and the line. A few hundred bytes.
* `{"t": "np", ...}`: a piece of its pictures, 2,000 bytes of records as base64 text. At most 128 x 128 dots a
  picture, the court once and for each picture only the 4 x 4 squares that differ from it. The
  picture at the touch comes first. A real ball takes 3 to 6 pieces for 8 to 22 pictures (5 to 11 KB).

**What it costs the watch.** A Venu 3 stops an app that takes more than 240,000 steps (bytecodes) in one
callback, and the pictures of one ball take up to a million. So a piece is only kept when it comes and is
drawn in goes of 80,000 steps, one with a message or a second of the score screen, 30,000 between
two frames of a replay (`NB.STEPS`, `NB.STEPS_FRAME`, `NB.COST`). Measured in the simulator, by letting a loop of a known
length run after the call until the watchdog stops it: a frame of the drawn flight up to
26,000, a picture 5,000, the picture with its lines 8,000, a message with its go up to 77,000. Peak memory with six
balls: 199 KB of 782 KB; the pictures are in the graphics pool (4 MB), at most two balls' at a time, up to 0.75 MB each.

Simulator screenshots (`docs/screenshots/near/`, from `scenario-near.sh`, with the drawn test ball):

![balls near a line](docs/screenshots/near/contact-sheet.jpg)

## Setup and who serves

Setup is one screen with only the options that apply:

* **Format:** Best of 3 sets · Best of 5 sets · Unlimited sets · Tiebreak to 7 · Tiebreak to 10
* **Deciding set** (best of 3/5 only): Full set, or Super tiebreak (first to 10, win by 2) instead of the last set
* **Deuce rule** (set formats only): Advantage · Golden point · Star point

Tap a row to change it (all choices fit on one screen; the selected choice's
box is sized from the measured text, so it fits the watch's own fonts) and **START** (the green
button or the START key) to continue. Then **Who serves first?**: tap the top
half (them) or the bottom half (me), the same halves you score with, or **Coin
toss** in the middle. The coin flips (spins and arcs for about 1.3 s) and lands
on **HEADS** (gold, H) or **TAILS** (silver, T) with a short buzz. You agree
between you what the call means, then **Who serves?** shows the same halves
again with the result in the middle: one tap on THEM (top) or ME (bottom)
starts the match with that server, **RE-TOSS** flips again, and BACK goes back
to the picker. (The result shows big for about a second first; a tap or the
START key skips straight to Who serves?.)
Until the first point you can still change it with START → **Swap server**.
**Next match** asks again. The format choices are remembered between matches.

## Scoring rules implemented

* Games: 0/15/30/40, then the deuce rule:
  * **Advantage:** win by two points.
  * **Golden point** (no-ad): at 40-40 the next point wins the game.
  * **Star Point:** the first and second deuce are played with advantage as normal. If the game reaches deuce a third time, the next point (the star point) wins it. The receiver chooses the side for that point. Source: the International Padel Federation (FIP) approved the Star Point unanimously on 28 Nov 2025 and uses it from the 2026 season ([FIP announcement](https://www.padelfip.com/2025/12/between-innovation-and-tradition-introducing-the-star-point-the-scoring-system-that-appeals-to-everyone)). It is **not** in the ITF Rules of Tennis, which only allow No-Ad (golden point) as an alternative. Here it's offered as an optional club rule.
* Sets: first to 6 games, win by 2. At **6-6** there's a **7-point tiebreak** (first to 7, win by 2), in every set including a full deciding set.
* **Super tiebreak:** if chosen, it replaces the deciding set at 1-1 (Bo3) or 2-2 (Bo5). First to 10, win by 2.
* **Tiebreak to 7 / to 10** (standalone match): first to 7/10, win by 2. So 7-6 continues and 8-6 wins; 10-9 continues and 11-9 wins.
* **Serve:** servers alternate by game, and the order carries across sets. In a tiebreak, the player whose turn it is serves 1 point, then each player serves 2 (A, B, B, A, A, ...). The first point is from the deuce court, then sides alternate. After a tiebreak set, the player who received first in the tiebreak serves first in the next set.
* **Change ends:** after odd games of each set (1, 3, 5, ...). At the end of a set if its game total is odd (a 7-6 set counts as 13). Every 6 points in any tiebreak.
* Unlimited sets never finish on their own: use **End match**.

## Activity recording

* `ActivityRecording` session, sport **Tennis** (`Activity.SPORT_TENNIS`). Falls back to Generic if the firmware doesn't have it. HR comes from the wrist sensor.
* **One lap per set.** A set's lap is closed when the first point of the next set is played (or when the session stops), so undoing a set-winning point straight away doesn't leave a stray lap.
* Pause stops the timer. **Next match** keeps the same activity and starts a new lap.
* Custom FIT (developer) fields, verified in the simulator FIT with `fitdecode`:

| id | message | field |
|---|---|---|
| 0, 1 | lap | `set_games_me`, `set_games_opp` |
| 2, 3 | lap | `set_serve_won`, `set_return_won` (my points won on serve / on return in that set) |
| 4, 5 | session | `sets_me`, `sets_opp` |
| 6, 7 | session | `serve_pts_won`, `serve_pts` |
| 8, 9 | session | `return_pts_won`, `return_pts` |
| 10 | session | `match_score` string, e.g. `6-4 3-6 [10-8]` (my score first; with Next match: `match1 \| match2`) |

* If the app is closed mid-match (system exit, low battery), the recording is saved.

## Build, test, simulator

```bash
./build.sh                 # signed bin/rallytally-venu3.prg (key: ~/.config/garmin-ciq/developer_key.der)
./build.sh venu3 venu3s
./test.sh                  # builds with --unit-test, runs all (:test) in the venu3 simulator
tools/sim/run-sim.sh bin/rallytally-venu3.prg venu3 tools/sim/out/bo3  tools/sim/scripts/scenario-bo3.sh
tools/sim/run-sim.sh bin/rallytally-venu3.prg venu3 tools/sim/out/tb10 tools/sim/scripts/scenario-tb10.sh
# LineCall calls without a phone: a build that injects calls on a schedule (tools/sim/inject/)
tools/sim/build-inject.sh && tools/sim/run-sim.sh bin/rallytally-inject-venu3.prg venu3 tools/sim/out/calls tools/sim/scripts/scenario-calls.sh
# LineCall scoring (0.6.0): awards, double bounce, undo, taps within the window, ends check
tools/sim/build-inject.sh venu3 inject-auto && tools/sim/run-sim.sh bin/rallytally-inject-auto-venu3.prg venu3 tools/sim/out/auto tools/sim/scripts/scenario-autoscore.sh
# Close call replays (0.7.0): prompts, live and frozen replays of every verdict, the recent list
tools/sim/build-inject.sh venu3 inject-cc && WAIT=10 tools/sim/run-sim.sh bin/rallytally-inject-cc-venu3.prg venu3 tools/sim/out/closecall tools/sim/scripts/scenario-closecall.sh
# Balls near a line (0.8.0): the button, the replay while the pictures still come, every phase, the list, the menu.
# tools/sim/near-data.py makes the injected balls (and test/NearFix.mc) from what LineCall's WatchPicturesTest writes.
tools/sim/build-inject.sh venu3 inject-near && WAIT=10 tools/sim/run-sim.sh bin/rallytally-inject-near-venu3.prg venu3 tools/sim/out/near tools/sim/scripts/scenario-near.sh
# Play goes on while a replay is open (0.8.0): calls and points over it, hidden by a tap or BACK, closed when left alone, from the list
tools/sim/build-inject.sh venu3 inject-over && WAIT=10 tools/sim/run-sim.sh bin/rallytally-inject-over-venu3.prg venu3 tools/sim/out/over tools/sim/scripts/scenario-over.sh
# The real LineCall app on an Android emulator (debug build with -PwatchTethered=true) over the simulator's ADB bridge
adb forward tcp:7381 tcp:7381
NET=host tools/sim/run-sim.sh bin/rallytally-venu3.prg venu3 tools/sim/out/bridge tools/sim/scripts/bridge-linecall.sh
#   then in LineCall: Settings > Garmin watch > Send test call (or open linecall-debug://watch-test)
# The same with balls near a line and their pictures; LineCall must be running first
NET=host WAIT=10 tools/sim/run-sim.sh bin/rallytally-venu3.prg venu3 tools/sim/out/bridge-near tools/sim/scripts/bridge-near.sh
```

End to end on 7 Dec 2026 (LineCall debug on an Android 16 emulator, this build in
the simulator): six "Send test call" presses, six OUT overlays on the watch, none lost
or doubled; the phone's write to the watch's log varied by 120 ms between calls
(`docs/screenshots/calls/42-real-linecall-test-call.png`).

The simulator runs headless in Docker (`ciq-sim:ubuntu2204`, Xvfb, built from
`tools/sim/Dockerfile`). Scenario scripts drive it with `xdotool` (`me N`,
`opp N`, `start_btn`, `back_btn`, `drag`, `shot NAME`). The simulator needs the
device fonts: `connect-iq-sdk-manager device download -d venu3 --include-fonts`.
Heavy steps go through `dev-team/tools/heavy-job.sh`.

Code layout: `source/TennisMatch.mc` is the pure scoring engine with no device
APIs, and `test/TennisMatchTests.mc` has its tests. `MatchController.mc`
handles the engine, recording, FIT fields, clock and vibration. The UI is in
`SetupView` (setup + option pickers), `ServeView` (who serves first),
`ScoreView`/`ScoreDelegate` and `SummaryView`; `Ui.mc` has the colours and the
round-screen helpers that keep text and buttons inside the circle. `CloseCall.mc`
and `ReplayView.mc` are the close call replay, `NearBall.mc` (messages, pictures) and
`NearView.mc` (camera, replay, button) the balls near a line.

## Update the watch through the Connect IQ store (private beta)

This is how the app on the watch is updated; it needs no cable.

1. Build the store package for both watches (`build.sh` makes only the `.prg` files; `*.iq` stays out of git):
   `"$(cat ~/.Garmin/ConnectIQ/current-sdk.cfg)/bin/monkeyc" -e -f monkey.jungle -o bin/rallytally-X.Y.Z.iq -y ~/.config/garmin-ciq/developer_key.der -w`. It must end with *2 OUT OF 2 DEVICES BUILT*.
2. On the app's page in the Connect IQ store, signed in as the developer: *Upload New Version*, choose the `.iq`, type the version of `manifest.xml`, then *Upload and publish*. Despite its name the button keeps a beta private.
3. The next page must say *Beta App*, *Status: Verified*, *Signature: Verified*, the version and both watches. Write *What's New*, then *Submit*.
4. *Upload New Version* now shows it as the latest app version; the store page itself can lag behind.
5. On the phone, open the Connect IQ app: it offers the update, or takes it by itself when its automatic updates are on. Then look at the watch: the setup screen shows the version it runs under START (`v0.8.0`). Trust that one; developers report that the phone app can say a version is installed [before the watch has it](https://forums.garmin.com/developer/connect-iq/f/connect-iq-web-store/412136/users-not-being-able-to-update-app-to-latest-version-connect-iq-pushes-installs-old-versions).

## Sideload onto the Venu 3 (USB cable, Linux)

Only for trying a build that is not in the store.

1. `./build.sh` (output: `bin/rallytally-venu3.prg`).
2. Plug the Venu 3 into the PC with its charging cable and wake the watch. It connects as an MTP device. Open it once in the file manager (it shows as *Venu 3*) so GVFS mounts it, or run `gio mount -li | grep -i -A3 garmin`.
3. `./sideload.sh`. This copies the file to `GARMIN/APPS/RallyTally.prg` on the watch. To do it by hand, copy `bin/rallytally-venu3.prg` into *Internal Storage → GARMIN → APPS*.
4. Eject the watch in the file manager and unplug it. The watch shows *Verifying Connect IQ apps* for a moment.
5. On the watch, press the top-right button and scroll to **Rally Tally**. If it isn't in the list, scroll to the bottom, choose *Edit/Add*, and add it.
6. To update, repeat steps 1-4 (the file is overwritten). To remove, delete `GARMIN/APPS/RallyTally.prg`.

## Known gaps

* Balls near a line (0.8.0) are checked with unit tests, with real balls of a filmed match in the simulator, and end to end: LineCall on an Android emulator judged a filmed match and its balls came to the simulator over the ADB bridge with their pictures. Not yet on the watch itself. Still to see there: how smooth the drawn flight is, and how long the pictures take over Bluetooth. Garmin's phone library makes the bridge as slow as it takes Bluetooth to be (600 bytes a second): 14 to 18 s for all pictures of a ball, about 8 s until the one at the touch. On real watches others measured [about 2 s a message](https://forums.garmin.com/developer/connect-iq/f/discussion/316906/sending-data-from-android-to-watch-is-too-slow), which would make it 7 to 13 s. The drawn flight needs no pictures and plays at once. In the simulator START does not choose an entry of the match menu; tap it.
* Close call replays (0.7.0) are checked with unit tests (LineCall's own records) and injected messages in the simulator, not yet on the watch itself: the frame rate of the 3D part on the real Venu 3 is still to see (it draws about 15 frames a second, with each record's shapes built once).
* LineCall scoring (0.6.0) is checked with unit tests and injected messages in the simulator (`tools/sim/scripts/scenario-autoscore.sh`), not yet on court. It is off until you pick your end in the match menu.
* LineCall calls (0.5.0) are checked in the simulator (injected calls, and LineCall's debug build over the simulator's ADB bridge); the real phone-to-watch time over Bluetooth is not measured yet. The watch must have Rally Tally open, and Garmin Connect must be running on the phone. Calls show over the setup, coin, score and summary screens; over the match menu the watch only buzzes.

* 0.2.0 was used on a real Venu 3 (private beta); 0.3.0 is on the beta; the 0.3.1 coin toss (HEADS/TAILS, then Who serves?) is checked in the simulator only so far. Box widths now come from the watch's own text measurements, so the real-device font width is covered, but the court's readability outdoors is worth a look.
* The court is always drawn from your end (you at the bottom), whatever end you are physically at; it does not flip at change of ends.
* Big digits use a vector font (`RobotoCondensedBold` if the watch has it, else regular Roboto, which is what the simulator shows).
* Singles only: no doubles server rotation. No break-point or set-point indicators.
* A deciding full set always uses a 7-point tiebreak at 6-6. Advantage final sets and the Grand Slam 10-point tiebreak at 6-6 aren't options.
* Undo across a set boundary *after* the next set has started can leave one extra lap. The scores themselves are always correct.
* The match isn't restored if the app is killed. The activity is saved, but scoring can't resume.
* Garmin Connect generally shows Connect IQ custom fields only for store-installed apps. With a sideload the values are in the FIT file (*Export Original*) but may not appear on the Connect activity page.
