# SPDX-License-Identifier: GPL-3.0-only
from pathlib import Path
import sqlite3,zipfile
base=Path("Scripture")
base.mkdir(exist_ok=True)
target=base/"Bible.sqlite"
temp=Path(".build/bibles/new.sqlite")
temp.unlink(missing_ok=True)
db=sqlite3.connect(temp)
db.executescript("""
create table verses(version text,book integer,chapter integer,verse integer,body text);
create unique index refs on verses(version,book,chapter,verse);
create virtual table words using fts5(body,content='verses',content_rowid='rowid');
""")
codes="GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SOL ISA JER LAM EZE DAN HOS JOE AMO OBA JON MIC NAH HAB ZEP HAG ZEC MAL MAT MAR LUK JOH ACT ROM 1CO 2CO GAL EPH PHI COL 1TH 2TH 1TI 2TI TIT PHM HEB JAM 1PE 2PE 1JO 2JO 3JO JUD REV".split()
for filename,version,count in [('engwebp','WEB',31103)]:
    with zipfile.ZipFile('.build/bibles/'+filename+'.zip') as z:
        (base/(version+'-source.htm')).write_bytes(z.read(next(s for s in z.namelist() if s.endswith('_about.htm'))))
        rows=z.read(next(s for s in z.namelist() if s.endswith('_vpl.txt'))).decode('utf-8-sig').splitlines()
    assert len(rows)==count
    for line in rows:
        code,ref,body=line.split(' ',2)
        chapter,verse=map(int,ref.split(':'))
        db.execute("insert into verses values(?,?,?,?,?)",(version,codes.index(code),chapter,verse,body.strip()))
    assert db.execute("select count(*) from (select distinct book,chapter from verses where version=?)",(version,)).fetchone()[0]==1189
db.execute("insert into words(words) values('rebuild')")
db.execute("insert into words(words) values('optimize')")
db.commit()
assert db.execute("pragma integrity_check").fetchone()[0]=='ok'
db.close()
temp.replace(target)
