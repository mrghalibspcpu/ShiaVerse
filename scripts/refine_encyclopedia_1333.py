#!/usr/bin/env python3
"""Conservatively split the 1.33.2 encyclopedia into specific title-based chapters.

Only clear title matches are moved. The source groups retain ambiguous titles;
article IDs and all text and relationship tables remain unchanged.
"""
import argparse
import re
import sqlite3

rules=[
('mahd','امام مہدیؑ، غیبت و ظہور',[1,3],r'^(?:امام مہدی|امام زمان|غیبت امام|تعجیل فرج|انتظار فرج|توقیع|بقیۃ اللہ)'),
('imam_ali','امام علیؑ سے متعلق مضامین',[1],r'^(?:امام علی(?! نقی)|امیر المؤمنین|ابو تراب)'),
('imam_husayn','امام حسینؑ سے متعلق مضامین',[1],r'^(?:امام حسین|ثار اللہ|اربعین پیدل)'),
('imam_rida','امام رضاؑ سے متعلق مضامین',[1],r'^امام رضا'),
('fatima','حضرت فاطمہ زہراؑ سے متعلق مضامین',[2],r'^(?:حضرت فاطمہ|ایام فاطمیہ|خطبہ فدکیہ|تسبیحات حضرت زہرا|ام ابیہا|بتول$)'),
('prophets','انبیاء علیہم السلام',[2,5],r'^حضرت (?:آدم|ابراہیم|اسحاق|اسماعیل|الیاس|ایوب|داؤد|سلیمان|موسی|عیسی|یسع|عزیر)'),
('resurrection','معاد و آخرت',[3],r'^(?:آخرت|آخری حساب|اخروی بدن|ابد(?:ی|ی عذاب)|برزخ|جسم برزخی|جسمانی معاد|جہنم|حوض کوثر|اشراط الساعہ|تجسم اعمال)'),
('tawhid','توحید و صفاتِ الٰہی',[3],r'^(?:اللہ$|توحید|اسماء الحسنی|ارادہ الہی|صفات الہی|برہان علیت)'),
('sects','مذاہب و مکاتبِ فکر',[3],r'^(?:اسماعیلیہ|اشعریہ|امامیہ$|اہل سنت و الجماعت|بہائیت|باطنی گری|زیدیہ|وہابیت)'),
('ethics','اخلاق و اخلاقی اوصاف',[3],r'^(?:اخلاق|ایثار|ایفائے عہد|تواضع|توکل|جھوٹ|حسد|حلم|تعصب|تفاخر)$'),
('purity','طہارت و نجاست',[4],r'^(?:آب کر|آب مضاف|وضو|غسل|تیمم|نجاست|مطہرات|تطہیر|ازالہ نجاست|استبراء)'),
('marriage','نکاح و خاندانی احکام',[4],r'^(?:نکاح|طلاق|ازدواج|بیوی کی اجازت|تعدد ازواج|ایلاء|حق مہر|باکرہ لڑکی سے شادی|ایک ساتھ دو بہنوں سے نکاح)'),
('financial','مالی احکام',[4],r'^(?:خمس|زکات|صدقہ|وقف|ارث|بیع|ربا|قرض)'),
('funeral','میت اور تجہیز و تکفین',[4],r'^(?:میت کی تجہیز|نماز میت|غسل میت|کفن|دفن|تشییع جنازہ|تلقین میت|احتضار)'),
('quran_exegesis','تفسیر و تراجمِ قرآن',[5],r'^(?:تفسیر|ترجمہ قرآن|تأویل)'),
('quran_recitation','تلاوت و علومِ قراءت',[5],r'^(?:تجوید|ترتیل|حفظ قرآن|ختم قرآن|قرائت|حروف یرملون)'),
('sahifa_sajjadiyya','صحیفہ سجادیہ کی دعائیں',[6],r'^صحیفہ سجادیہ کی'),
('sermons','خطبے و مکتوبات',[6],r'^(?:خطبہ|شرح نہج البلاغہ)'),
('calendar','اسلامی سنین و تقویم',[7,10],r'^(?:سنہ [0-9۰-۹٠-٩]|اسلامی تقویم|عیسوی تقویم)'),
('festivals','اسلامی اعیاد و مناسبات',[7],r'^(?:عید|اعیاد|اطعام غدیر|شب قدر)'),
('institutions','دینی ادارے و مدارس',[8,10],r'^(?:حوزہ علمیہ|حوزہ علمی|جامعہ(?! \(ضد ابہام\))|جامعۃ|مدرسہ|سلطان المدارس|وفاق المدارس)'),
('karbala_people','کربلا کے اصحاب و شہداء',[9],r'^(?:حبیب بن مظاہر|حر بن یزید|عباس بن علی|علی اکبر|علی اصغر|ابو ثمامہ صائدی|بریر بن خضیر|جون بن حوی)'),
('hadith_titles','احادیث کے عنوانات',[1,2],r'^حدیث(?:\s|$)'),
]

def migrate(db):
    if db.execute('SELECT count(*) FROM groups').fetchone()[0] != 22:
        raise ValueError('Expected the 22-group 1.33.2 encyclopedia')
    rows = db.execute('SELECT id,title_ur,group_id FROM articles ORDER BY id').fetchall()
    changed = set()
    for group_id, (slug, title, sources, pattern) in enumerate(rules, start=23):
        matches = [(article_id,) for article_id, name, source in rows
                   if article_id not in changed and source in sources and re.search(pattern, name)]
        if not matches:
            raise ValueError(f'Empty chapter: {title}')
        db.execute('INSERT INTO groups VALUES (?, ?, ?, ?, 0)', (group_id, slug, title, group_id))
        db.executemany('UPDATE articles SET group_id=? WHERE id=?', [(group_id, row[0]) for row in matches])
        changed.update(row[0] for row in matches)
        print(group_id, title, len(matches))
    db.execute('UPDATE groups SET article_count=(SELECT count(*) FROM articles WHERE group_id=groups.id)')
    db.execute("INSERT OR REPLACE INTO metadata(key,value) VALUES ('classification_note', 'Specific title-based chapters; ambiguous articles retained in broad groups. Not individually expert-reviewed.')")
    db.commit()
    assert db.execute('PRAGMA integrity_check').fetchone()[0] == 'ok'
    assert db.execute('SELECT count(*) FROM articles').fetchone()[0] == 3279

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('database')
    with sqlite3.connect(parser.parse_args().database) as db:
        migrate(db)
