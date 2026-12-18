#!/usr/bin/env python3
"""Move individually identified Karbala topics out of the broad history chapter.

IDs and content remain unchanged; other titles remain in history when uncertain.
"""
import sqlite3
import sys

TITLES = (
    'بنی اسد خواتین کی عزاداری', 'توابین کا قیام', 'حسینی شیر خواروں کا اجتماع',
    'ذوالجناح', 'شام غریباں', 'شبث بن ربعی تمیمی', 'شمر بن ذی الجوشن',
    'شیعتی ما ان شربتم ماء عذب فاذکرونی', 'صالح بن وہب', 'طف',
    'عبید اللہ بن زیاد', 'عمر بن سعد کا لشکر', 'عشرہ محرم', 'غاضریہ',
    'قاضی شریح کا فتوا', 'قیام امام حسینؑ', 'قیام مختار', 'لا یوم کیومک یا اباعبداللہ',
    'مجلس عزاداری', 'محرم کی عزاداری', 'مشعل برداری (رسم)', 'موکب',
    'نہر علقمہ', 'یا لثارات الحسین', 'یزید بن حارث بن رویم', 'یوم حسین (رسم)',
)
with sqlite3.connect(sys.argv[1]) as db:
    for title in TITLES:
        cur = db.execute('UPDATE articles SET group_id=19 WHERE group_id=7 AND title_ur=?', (title,))
        if cur.rowcount != 1:
            raise ValueError(f'Expected exactly one history article: {title}')
    db.execute("UPDATE groups SET title_ur='تاریخِ اسلام و تاریخی واقعات' WHERE id=7")
    db.execute("UPDATE groups SET title_ur='واقعۂ کربلا، عاشورا و متعلقہ موضوعات' WHERE id=19")
    db.execute('UPDATE groups SET article_count=(SELECT count(*) FROM articles WHERE group_id=groups.id)')
    db.commit()
    assert db.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    assert db.execute('SELECT count(*) FROM articles').fetchone()[0] == 3279
