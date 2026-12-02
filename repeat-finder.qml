//=============================================================================
//  Repeat Finder – MuseScore Studio 4.4+ plugin
//
//  Finds repeated passages in a score and rewrites them with repeat barlines
//  |: :| and 1st/2nd endings (voltas) to make the score shorter. Lyrics of the
//  removed copy are moved to the next verse line under the first copy.
//  The whole change is a single undo step (Ctrl+Z).
//
//  Copyright (C) 2026 luna-vulpo
//  SPDX-License-Identifier: GPL-3.0-only
//
//  This program is free software: you can redistribute it and/or modify it
//  under the terms of the GNU General Public License version 3 as published
//  by the Free Software Foundation. It comes with ABSOLUTELY NO WARRANTY.
//  See the LICENSE file for details.
//=============================================================================
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import MuseScore 3.0

MuseScore {
    version: "1.0.0"
    title: "Repeat Finder"
    description: "Finds repeated passages and rewrites them with repeats and voltas to shorten the score. / Wykrywa powtórzone fragmenty i zapisuje je repetycjami z woltami, żeby skrócić partyturę."
    categoryCode: "composing-arranging-tools"
    thumbnailName: "repeat-finder.png"
    pluginType: "dialog"
    requiresScore: true
    width: 760
    height: 560

    property var measures: []      // Measure objects, index 0 = bar 1
    property var prints: []        // bar fingerprints
    property var cands: []         // proposals
    property string info: ""
    property int maxEnding: 4      // longest 1st ending, in bars
    property var spans: []         // [start, end] ticks of slurs, hairpins, pedal lines…
    property int spanErrors: 0

    // ---------- translation ----------
    // English by default, Polish when the system locale is Polish.
    readonly property bool pl: Qt.locale().name.indexOf("pl") === 0
    readonly property var plText: ({
        "|: ": "|: ",
        "|: with voltas: ": "|: z woltami: ",
        "bars ": "takty ",
        " = bars ": " = takty ",
        ", 1st ending: ": ", wolta 1.: ",
        " bars)": " takt.)",
        "lyrics will move to the next verse line (%1 syllables)": "tekst przeniosę do kolejnego wiersza (%1 syl.)",
        "WARNING: %1 markings (dynamics, texts) in the removed copy will be lost": "UWAGA: %1 oznaczeń (dynamika, napisy) w usuwanej kopii zniknie",
        "Found %1 proposals. Uncheck the ones you do not want.": "Znaleziono propozycji: %1. Odznacz te, których nie chcesz.",
        "No repeated passages found.": "Nie znaleziono powtórzeń do zapisania repetycją.",
        "WARNING: could not read %1 slurs/lines – check the result.": "UWAGA: nie odczytano %1 łuków/linii – sprawdź wynik.",
        "Nothing selected.": "Nic nie zaznaczono.",
        "Done: removed %1 bars, added %2 voltas. Undo: Ctrl+Z.": "Gotowe: usunięto %1 takt., dodano wolt: %2. Cofnięcie: Ctrl+Z.",
        "Could not add voltas – add them from the palette:": "Nie udało się dodać wolt – dodaj je z palety:",
        "Find repeats": "Szukaj powtórzeń",
        "Apply selected": "Zastosuj zaznaczone",
        "Close": "Zamknij"
    })
    function tx(s, a1, a2) {
        var r = (pl && plText[s] !== undefined) ? plText[s] : s
        if (a1 !== undefined) r = r.replace("%1", a1)
        if (a2 !== undefined) r = r.replace("%2", a2)
        return r
    }

    // ---------- reading ----------
    function collectMeasures() {
        var a = []
        for (var m = curScore.firstMeasure; m; m = m.nextMeasure) a.push(m)
        measures = a
    }
    function startTick(i) { return measures[i].firstSegment.tick }
    function endTick(i) {
        return i + 1 < measures.length ? startTick(i + 1) : curScore.lastSegment.tick + 1
    }

    // Bar fingerprint: length plus every chord/rest on all staves and voices
    // (pitch, duration, ties). Lyrics, dynamics and articulation are ignored.
    function fingerprint(i) {
        var m = measures[i], t0 = startTick(i)
        var parts = ["L" + (endTick(i) - t0)]
        var ntracks = curScore.nstaves * 4
        for (var s = m.firstSegment; s; s = s.nextInMeasure) {
            for (var tr = 0; tr < ntracks; tr++) {
                var e = s.elementAt(tr)
                if (!e || (e.type !== Element.CHORD && e.type !== Element.REST)) continue
                var d = (s.tick - t0) + "/" + tr + ":" + e.actualDuration.str
                if (e.type === Element.REST) parts.push(d + "R")
                else if (e.type === Element.CHORD) {
                    var ns = []
                    for (var k = 0; k < e.notes.length; k++) {
                        var n = e.notes[k]
                        ns.push(n.pitch + (n.tieBack ? "<" : "") + (n.tieForward ? ">" : ""))
                    }
                    ns.sort()
                    parts.push(d + "C" + ns.join(","))
                }
            }
        }
        return parts.join(";")
    }

    function isEmpty(i) { return prints[i].indexOf("C") < 0 }
    function allEmpty(a, len) {
        for (var k = a; k < a + len; k++) if (!isEmpty(k)) return false
        return true
    }
    function readSpans() {
        var out = [], err = 0, sp = curScore.spanners || []
        for (var k = 0; k < sp.length; k++) {
            try {
                var t = sp[k].spannerTick.ticks, len = sp[k].spannerTicks.ticks
                out.push([t, t + len])
            } catch (e) { err++ }
        }
        spans = out; spanErrors = err
    }
    // a spanner crosses cut point c (ends on the chord at c or later)
    function spanCrosses(c) {
        for (var k = 0; k < spans.length; k++) if (spans[k][0] < c && spans[k][1] >= c) return true
        return false
    }
    // a spanner starts or ends inside [a,b)
    function spanTouches(a, b) {
        for (var k = 0; k < spans.length; k++) if (spans[k][0] < b && spans[k][1] >= a) return true
        return false
    }
    function spansOk(c) {             // c: proposal
        var b = c.a + c.L + c.e
        var cuts = [startTick(c.a), startTick(b)]
        if (c.kind === "volta") cuts.push(startTick(c.a + c.L))
        if (b + c.L < measures.length) cuts.push(startTick(b + c.L))
        for (var k = 0; k < cuts.length; k++) if (spanCrosses(cuts[k])) return false
        return !spanTouches(startTick(b), endTick(b + c.L - 1))
    }
    function same(a, b, len) {       // blocks [a,a+len) and [b,b+len)
        if (a + len > measures.length || b + len > measures.length) return false
        for (var k = 0; k < len; k++) if (prints[a + k] !== prints[b + k]) return false
        return true
    }
    // key or time signature change in bars [a,b) – such passages are skipped
    function hasSigChange(a, b) {
        for (var k = a; k < b; k++)
            for (var s = measures[k].firstSegment; s; s = s.nextInMeasure)
                for (var st = 0; st < curScore.nstaves; st++) {
                    var e = s.elementAt(st * 4)
                    if (e && !e.generated && (e.type === Element.KEYSIG || e.type === Element.TIMESIG)) return true
                }
        return false
    }
    function hasRepeatMarks(a, b) {   // bars [a,b) already have repeat barlines
        for (var k = a; k < b; k++)
            if (measures[k].repeatStart || measures[k].repeatEnd) return true
        return false
    }
    // tie entering the first bar of a block or leaving its last bar
    function tieIn(i) {
        for (var s = measures[i].firstSegment; s; s = s.nextInMeasure) {
            if (s.segmentType !== Segment.ChordRest) continue
            for (var tr = 0; tr < curScore.nstaves * 4; tr++) {
                var e = s.elementAt(tr)
                if (e && e.type === Element.CHORD)
                    for (var k = 0; k < e.notes.length; k++) if (e.notes[k].tieBack) return true
            }
            return false
        }
        return false
    }
    function tieOut(i) {
        var last = {}
        for (var s = measures[i].firstSegment; s; s = s.nextInMeasure) {
            if (s.segmentType !== Segment.ChordRest) continue
            for (var tr = 0; tr < curScore.nstaves * 4; tr++) {
                var e = s.elementAt(tr)
                if (e) last[tr] = e
            }
        }
        for (var t in last)
            if (last[t].type === Element.CHORD)
                for (var k = 0; k < last[t].notes.length; k++) if (last[t].notes[k].tieForward) return true
        return false
    }
    function tiesAcross(a, len) { return tieIn(a) || tieOut(a + len - 1) }

    // ---------- search ----------
    function analyze() {
        collectMeasures()
        var p = []
        for (var i = 0; i < measures.length; i++) p.push(fingerprint(i))
        prints = p
        readSpans()
        // trailing empty bars (rests only) are not analysed
        var N = measures.length
        while (N > 0 && isEmpty(N - 1)) N--
        var out = [], i = 0
        while (i < N) {
            var best = null
            for (var L = Math.floor((N - i) / 2); L >= 1; L--) {
                if (allEmpty(i, L)) continue   // rests only – skip
                // |: X :|  →  X X
                if (same(i, i + L, L) && spansOk({ kind: "rep", a: i, L: L, e: 0 }) && !hasRepeatMarks(i, i + 2 * L) && !hasSigChange(i + 1, i + 2 * L) && !tiesAcross(i, L)) {
                    if (!best || L > best.saves) best = { kind: "rep", a: i, L: L, e: 0, saves: L }
                }
                // |: X [1. Y] :| [2. Z]  →  X Y X Z
                for (var e = 1; e <= maxEnding; e++) {
                    var b = i + L + e
                    if (b + L > N) break   // N excludes trailing empty bars
                    if (same(i, b, L) && !same(i + L, b + L, e) && spansOk({ kind: "volta", a: i, L: L, e: e }) && !hasRepeatMarks(i, b + L) && !hasSigChange(i + 1, b + L)
                        && !tiesAcross(i, L)
                        && !tieOut(b - 1)                       // tie from the end of the 1st ending into the removed copy
                        && !(b + L < N && tieIn(b + L))) {      // tie into the 2nd ending
                        if (!best || L > best.saves) best = { kind: "volta", a: i, L: L, e: e, saves: L }
                        break
                    }
                }
            }
            if (best) {
                best.on = true
                out.push(best)
                i = best.a + 2 * best.L + best.e
            } else i++
        }
        cands = out
        describe()
    }

    function copyRange(c) {           // [start, end) of the copy to remove
        var b = c.a + c.L + c.e
        return [b, b + c.L]
    }
    function lyricsDiffer(c) {
        var r = copyRange(c), d = 0
        for (var k = 0; k < c.L; k++) {
            var A = chordsOf(c.a + k), B = chordsOf(r[0] + k)
            for (var key in B) {
                var tb = lyricTexts(B[key]), ta = A[key] ? lyricTexts(A[key]) : ""
                if (tb !== "" && tb !== ta) d++
            }
        }
        return d
    }
    function hasAnnotations(i0, i1) {
        var n = 0
        for (var i = i0; i < i1; i++)
            for (var s = measures[i].firstSegment; s; s = s.nextInMeasure)
                n += s.annotations ? s.annotations.length : 0
        return n
    }
    function describe() {
        for (var k = 0; k < cands.length; k++) {
            var c = cands[k], r = copyRange(c)
            c.label = (c.kind === "rep" ? tx("|: ") : tx("|: with voltas: "))
                + tx("bars ") + (c.a + 1) + "–" + (c.a + c.L)
                + tx(" = bars ") + (r[0] + 1) + "–" + r[1]
                + (c.kind === "volta" ? tx(", 1st ending: ") + (c.a + c.L + 1) + "–" + (c.a + c.L + c.e) : "")
                + "  (−" + c.saves + tx(" bars)")
            var w = []
            var ld = lyricsDiffer(c)
            if (ld) w.push(tx("lyrics will move to the next verse line (%1 syllables)", ld))
            var an = hasAnnotations(r[0], r[1])
            if (an) w.push(tx("WARNING: %1 markings (dynamics, texts) in the removed copy will be lost", an))
            c.warn = w.join("; ")
        }
        info = cands.length ? tx("Found %1 proposals. Uncheck the ones you do not want.", cands.length)
                            : tx("No repeated passages found.")
        if (spanErrors) info += "\n" + tx("WARNING: could not read %1 slurs/lines – check the result.", spanErrors)
        list.model = cands.length; list.model = cands
    }

    // ---------- lyrics ----------
    function chordsOf(i) {            // map "offset/track" -> Chord
        var m = measures[i], t0 = startTick(i), res = {}
        for (var s = m.firstSegment; s; s = s.nextInMeasure) {
            if (s.segmentType !== Segment.ChordRest) continue
            for (var tr = 0; tr < curScore.nstaves * 4; tr++) {
                var e = s.elementAt(tr)
                if (e && e.type === Element.CHORD) res[(s.tick - t0) + "/" + tr] = e
            }
        }
        return res
    }
    function lyricTexts(ch) {
        var a = []
        for (var k = 0; k < ch.lyrics.length; k++) a.push(ch.lyrics[k].verse + ":" + ch.lyrics[k].text)
        a.sort()
        return a.join("|")
    }
    function maxVerse(i0, i1) {
        var v = -1
        for (var i = i0; i < i1; i++) {
            var C = chordsOf(i)
            for (var key in C)
                for (var k = 0; k < C[key].lyrics.length; k++) v = Math.max(v, C[key].lyrics[k].verse)
        }
        return v
    }
    function moveLyrics(c) {
        if (!lyricsDiffer(c)) return
        var r = copyRange(c)
        var base = maxVerse(c.a, c.a + c.L) + 1
        for (var k = 0; k < c.L; k++) {
            var A = chordsOf(c.a + k), B = chordsOf(r[0] + k)
            for (var key in B) {
                if (!A[key]) continue
                for (var j = 0; j < B[key].lyrics.length; j++) {
                    var src = B[key].lyrics[j]
                    var n = newElement(Element.LYRICS)
                    n.text = src.text
                    n.verse = base + src.verse
                    n.syllabic = src.syllabic
                    A[key].add(n)
                    try { n.lyricTicks = src.lyricTicks } catch (e) {}
                }
            }
        }
    }

    // ---------- writing ----------
    // Volta over bars [i0, i0+len). In MuseScore 4.7 cursor.add() does not
    // position spanners, so tick, length and tracks are set explicitly.
    function addVolta(i0, len, num) {
        var t0 = startTick(i0), t1 = endTick(i0 + len - 1), whole = division * 4
        var v = newElement(Element.VOLTA)
        v.spannerTick = fraction(t0, whole)
        v.spannerTicks = fraction(t1 - t0, whole)
        v.track = 0
        v.spannerTrack2 = 0
        try { v.volta_ending = [num] } catch (e1) {}
        try { v.beginText = num + "." } catch (e2) {}
        var c = curScore.newCursor(); c.track = 0; c.rewindToTick(t0)
        c.add(v)
    }
    function apply() {
        var chosen = cands.filter(function (c) { return c.on })
        if (!chosen.length) { info = tx("Nothing selected."); return }
        curScore.startCmd()
        // from the end, so earlier bar indices do not shift
        for (var k = chosen.length - 1; k >= 0; k--) {
            var c = chosen[k], r = copyRange(c)
            moveLyrics(c)
            measures[c.a].repeatStart = true
            measures[c.a + c.L + c.e - 1].repeatEnd = true
            for (var i = r[1] - 1; i >= r[0]; i--) removeElement(measures[i])
        }
        // voltas are added after the bars are removed, on the new numbering
        collectMeasures()
        var removed = 0, nv = 0, errs = []
        for (var q = 0; q < chosen.length; q++) {
            var cc = chosen[q]
            if (cc.kind === "volta") {
                var v1 = cc.a + cc.L - removed          // 0-based index
                var v2 = v1 + cc.e
                var len2 = Math.min(cc.e, measures.length - v2)
                try {
                    addVolta(v1, cc.e, 1); nv++
                    if (len2 > 0) { addVolta(v2, len2, 2); nv++ }
                } catch (e) {
                    errs.push(tx("bars ") + (v1 + 1) + "–" + (v2 + cc.e) + ": " + e)
                }
            }
            removed += cc.L
        }
        curScore.endCmd()
        info = tx("Done: removed %1 bars, added %2 voltas. Undo: Ctrl+Z.", removed, nv)
            + (errs.length ? "\n" + tx("Could not add voltas – add them from the palette:") + "\n" + errs.join("\n") : "")
        cands = []; list.model = []
    }

    ColumnLayout {
        anchors.fill: parent; anchors.margins: 10; spacing: 8
        RowLayout {
            Button { text: tx("Find repeats"); onClicked: analyze() }
            Button { text: tx("Apply selected"); enabled: cands.length > 0; onClicked: apply() }
            Item { Layout.fillWidth: true }
            Button { text: tx("Close"); onClicked: quit() }
        }
        Label { text: info; wrapMode: Text.Wrap; Layout.fillWidth: true }
        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
            delegate: ColumnLayout {
                width: list.width
                CheckBox {
                    text: modelData.label
                    checked: modelData.on
                    onToggled: cands[index].on = checked
                }
                Label {
                    visible: modelData.warn !== ""
                    text: "    " + modelData.warn
                    wrapMode: Text.Wrap; Layout.fillWidth: true; color: "#b05000"
                }
            }
        }
    }
}
