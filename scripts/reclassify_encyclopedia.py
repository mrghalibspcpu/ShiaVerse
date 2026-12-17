#!/usr/bin/env python3
"""Remove standalone calendar-day pages and conservatively refine corpus groups.

Run once on the 1.33 WikiShia SQLite database. Original article IDs and text
are preserved; only exact day/month titles and their dependent rows are removed.
Specific title-based rules refine existing subject groups. Ambiguous titles
stay in their broad original group rather than guessing a subject from words
inside unrelated article text.
"""
import argparse
import re
import sqlite3

MONTHS = ('جنوری', 'فروری', 'مارچ', 'اپریل', 'مئی', 'جون', 'جولائی', 'اگست',
          'ستمبر', 'اکتوبر', 'نومبر', 'دسمبر', 'محرم', 'صفر', 'ربیع الاول',
          'ربیع الثانی', 'جمادی الاول', 'جمادی الثانی', 'رجب', 'شعبان', 'رمضان',
          'شوال', 'ذوالقعدہ', 'ذوالحجہ', 'ذی الحجہ')
DAY = re.compile(r'^[0-9۰-۹٠-٩]{1,2}\s+(?:' + '|'.join(map(re.escape, MONTHS)) + r')$')
# A narrow rule may run only on an existing group. Match the title, not prose;
# priority makes overlapping rules deterministic. Unmatched articles remain in
# a broad group and are never silently dropped.
REFINEMENTS = [
    (1, 9, 'scholars', 'علما، فقہا و شخصیات', r'^امام خمینی'),
    (1, 4, 'practices', 'فقہ، عبادات و رسومات', r'^امام (?:جماعت|جمعہ|راتب)$'),
    (5, 11, 'quran_verses', 'آیاتِ قرآن', r'^آی(?:ت|ات)(?:\s|$)'),
    (5, 12, 'quran_surahs', 'سورہ ہائے قرآن', r'^سور[ہۃ](?:\s|$)'),
    (6, 13, 'books', 'کتب و تصانیف', r'\(کتاب\)|（کتاب）'),
    (6, 14, 'hadith', 'احادیث و روایات', r'^حدیث(?:\s|$)|^احادیث(?:\s|$)'),
    (6, 15, 'supplications', 'دعائیں، زیارات و مناجات', r'^(?:دعا(?:ئے|ی|\s)|زیارت(?:\s|نامہ)|مناجات(?:\s|$)|صلوات(?:\s|$))'),
    (4, 16, 'prayer', 'نماز و متعلقہ احکام', r'^(?:نماز(?:\s|$)|ارکان نماز$|اوقات نماز$|اعضائے سجدہ$)'),
    (4, 17, 'hajj', 'حج و عمرہ', r'^(?:حج(?:\s|$)|عمرہ(?:\s|$)|ارکان حج$|ایام حج$|احرام$)'),
    (4, 18, 'fasting', 'روزہ و متعلقہ احکام', r'^(?:روزہ(?:\s|$)|افطار(?:\s|$)|استہلال$)'),
    (7, 19, 'karbala', 'واقعۂ کربلا و عاشورا', r'(?:کربلا|عاشورا|عاشوراء)'),
    (7, 20, 'battles', 'جنگیں، غزوات و سرایا', r'^(?:جنگ(?:\s|$)|غزو[ہۃ](?:\s|$)|سری[ہۃ](?:\s|$)|[0-9]+ روزہ جنگ)'),
    (8, 21, 'shrines', 'حرم، مزارات و قبور', r'^(?:حرم(?:\s|$)|روض[ہۃ](?:\s|$)|مزار(?:\s|$)|قبر(?:\s|$)|مقبر[ہۃ](?:\s|$))'),
    (8, 22, 'mosques', 'مساجد', r'^(?:مسجد(?:\s|$)|جامع مسجد(?:\s|$))'),
]


# Individually reviewed cases that the old broad history bucket misplaced.
OVERRIDES = {
    'احمد بن علی نجاشی': 9, 'اسماء بن خارجہ فزاری': 9,
    'ایٹن کوہلبرگ': 9, 'بجدل بن سلیم کلبی': 9,
    'حجاج بن یوسف ثقفی': 9, 'سرجون بن منصور رومی': 9,
    'سنان بن انس نخعی': 9, 'اسد عاشورا': 9,
    'آتشکدہ فارس': 8, 'انبار': 8, 'بین‌ الحرمین': 8,
    'اثبات الوصیه للامام علی بن ابی‌طالب (حلی)': 13,
    'اثبات الوصیہ للامام علی بن ابی طالب(مسعودی)': 13,
    'الامالی (سید مرتضی)': 13, 'تفسیر نور الثقلین': 13,
    'جعل حدیث': 14, 'بعثت انا و الساعۃ کہاتین': 14,
    'اجتماعی قرآن خوانی': 5, 'تفسیر تاریخی': 5,
    'اخروی بدن': 3, 'اسرافیل': 3, 'اشراط الساعہ': 3,
    'تطائر کتب': 3, 'جسم برزخی': 3, 'جہنم': 3, 'حوض کوثر': 3,
    'احیاء': 4, 'اعتکاف': 4, 'افطاری': 18, 'سحری': 18,
    'اربعین حسینی': 19, 'تاسوعا': 19,
    'حضرت قاسم کی شادی': 19, 'حج نا تمام امام حسین': 19,
    'کربلا پر وہابیوں کا حملہ (1216ھ)': 7, 'جنگ بندی': 7,
}


def migrate(db):
    rows = db.execute('SELECT id, title_ur, group_id FROM articles ORDER BY id').fetchall()
    if len(rows) != 3894:
        raise ValueError('Expected the original 3,894 article corpus; refusing to reapply')
    removed = [row[0] for row in rows if DAY.fullmatch(row[1].strip())]
    if len(removed) != 615:
        raise ValueError(f'Unexpected number of exact calendar days: {len(removed)}')
    db.execute('CREATE TEMP TABLE removed_days(id INTEGER PRIMARY KEY)')
    db.executemany('INSERT INTO removed_days VALUES (?)', [(x,) for x in removed])
    for table in ('sections', 'source_references', 'aliases', 'topic_articles'):
        db.execute(f'DELETE FROM {table} WHERE article_id IN (SELECT id FROM removed_days)')
    db.execute('DELETE FROM related_articles WHERE source_article_id IN (SELECT id FROM removed_days) OR target_article_id IN (SELECT id FROM removed_days)')
    db.execute('DELETE FROM articles WHERE id IN (SELECT id FROM removed_days)')
    for _, target, slug, title, _ in REFINEMENTS:
        if target > 10:
            db.execute('INSERT OR IGNORE INTO groups VALUES (?, ?, ?, ?, 0)', (target, slug, title, target))
    for article_id, title, original in rows:
        if article_id in removed:
            continue
        if original == 7 and title in OVERRIDES:
            db.execute('UPDATE articles SET group_id=? WHERE id=?', (OVERRIDES[title], article_id))
            continue
        for source, target, _, _, pattern in REFINEMENTS:
            if original == source and re.search(pattern, title):
                db.execute('UPDATE articles SET group_id=? WHERE id=?', (target, article_id))
                break
    db.execute('DELETE FROM groups WHERE id NOT IN (SELECT DISTINCT group_id FROM articles)')
    db.execute('UPDATE groups SET article_count=(SELECT COUNT(*) FROM articles WHERE group_id=groups.id)')
    db.execute("INSERT OR REPLACE INTO metadata(key,value) VALUES ('classification_note', 'Calendar-day articles removed; specific subjects refined, ambiguous articles retained in broad chapters.')")
    db.commit()
    print('Removed calendar-day articles:', len(removed))
    for row in db.execute('SELECT id,title_ur,article_count FROM groups ORDER BY sort_order'):
        print(*row)
    if db.execute('PRAGMA integrity_check').fetchone()[0] != 'ok':
        raise ValueError('SQLite integrity check failed')

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('database')
    args = parser.parse_args()
    with sqlite3.connect(args.database) as connection:
        migrate(connection)
