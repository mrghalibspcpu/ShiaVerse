#!/usr/bin/env python3
"""Assign contiguous display numbers to existing Fatimiyya duas and sermons.

IDs, text, segments, sources and chapter membership are untouched. Prayer times
and weekdays use their established chronological order; all other entries keep
source order. The two sermons have their own numbering.
"""
import sqlite3
import sys

with sqlite3.connect(sys.argv[1]) as db:
    rows = db.execute('''SELECT d.id, d.chapter_id FROM duas d JOIN chapters c ON c.id=d.chapter_id
        ORDER BY c.sort_order, CASE d.id
            WHEN 9 THEN 1 WHEN 6 THEN 2 WHEN 8 THEN 3 WHEN 7 THEN 4
            WHEN 13 THEN 1 WHEN 14 THEN 2 WHEN 12 THEN 3 WHEN 16 THEN 4
            WHEN 17 THEN 5 WHEN 15 THEN 6 WHEN 11 THEN 7
            ELSE d.sort_order END, d.id''').fetchall()
    assert len(rows) == 65 and sum(chapter == 12 for _, chapter in rows) == 2
    dua_no = sermon_no = 0
    for row_id, chapter in rows:
        if chapter == 12:
            sermon_no += 1
            number = sermon_no
        else:
            dua_no += 1
            number = dua_no
        db.execute('UPDATE duas SET sort_order=? WHERE id=?', (number, row_id))
    assert dua_no == 63 and sermon_no == 2
    db.commit()
    assert db.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    assert not db.execute('PRAGMA foreign_key_check').fetchall()
