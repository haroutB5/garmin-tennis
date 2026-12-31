#!/usr/bin/env python3
"""Turn balls near a line as LineCall writes them for the watch into Monkey C, for the unit tests and simulator builds.

  tools/sim/near-data.py [--test] <out.mc> <ball> [<ball> ...]

<ball> is a path without its ending: <ball>-nb.txt is the "nb" message as "key value" lines (lists with
commas), <ball>.txt its picture pieces, one a line: "first count total base64" (left out when there are none).
LineCall's tests write them when LINECALL_SHOTS is set (linecall-android: WatchSampleTest writes the drawn
ball of its "Send test call"; WatchPicturesRealTest those of a kept match). Only drawn balls go into this
repo: pieces of real match footage are built from a folder outside it.
--test: a (:test) module NearFix for test/, else (:inject) functions for tools/sim/inject-near/.
"""
import os, sys

def value(k, v):
    if k in ("r", "f"):
        return "[" + v + "]"
    if k in ("b", "k", "n", "w"):
        return v
    return '"' + v.replace('"', "'") + '"'

args = sys.argv[1:]
test = args[0] == "--test"
if test:
    args = args[1:]
out, balls = args[0], args[1:]
tag, pad = ("", "    ") if test else ("(:inject)\n", "")
o = ["import Toybox.Lang;", "", "// Written by tools/sim/near-data.py: balls near a line as LineCall sends them."]
o += ["(:test)", "module NearFix {"] if test else []
o += [tag + pad + "const NEAR_BALLS = %d;" % len(balls), "", tag + pad + "function nearBall(i as Number) as Dictionary {"]
for i, b in enumerate(balls):
    kv = [l.rstrip("\n").split(" ", 1) for l in open(b + "-nb.txt") if l.strip()]
    o.append(pad + "    if (i == %d) {   // %s" % (i, os.path.basename(b)))
    o.append(pad + "        return {%s} as Dictionary;" % ", ".join('"%s" => %s' % (k, value(k, v)) for k, v in kv))
    o.append(pad + "    }")
o += [pad + "    return {} as Dictionary;", pad + "}", "", tag + pad + "function nearPieces(i as Number) as Array {"]
for i, b in enumerate(balls):
    rows = [l.split() for l in open(b + ".txt")] if os.path.exists(b + ".txt") else []
    rows = [r for r in rows if len(r) == 4]
    o.append(pad + "    if (i == %d) {" % i)
    o.append(pad + "        return [" + (",\n                " + pad).join('[%s, %s, %s, "%s"]' % tuple(r) for r in rows) + "] as Array;")
    o.append(pad + "    }")
o += [pad + "    return [] as Array;", pad + "}"] + (["}"] if test else [])
open(out, "w").write("\n".join(o) + "\n")
