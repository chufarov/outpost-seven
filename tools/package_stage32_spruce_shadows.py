"""Portable x64 .32 candidate from verified .31 Windows scaffold and checked .32 PCK."""
from hashlib import sha256
from pathlib import Path
import json
import sys
import zipfile

from make_pck_update import parse

ROOT = Path(__file__).resolve().parents[1]
PCK_BASE = '49588ff33f831e26021c5b474bf66cc5958bcf4566738553c0eee7fbf6c35756'
ZIP_BASE = '168cd9f468623505a0ceb34e2e06f38aa60ae26cee8d4f8f3de6661cb8c7fd21'
EXE = '582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb'
SHADER = '6cbbeba4ee889b7ef7f2a558e9bdd12eb309386a8d7d9fb2d99e71d369ab1363'
VERSION = '0.32.0-preview.1'
COMMIT = 'dc3baee3cdcd71a1c0794aeb986b6431587426ee'


def digest(data):
    return sha256(data).hexdigest()


def describe(data):
    return {'bytes': len(data), 'sha256': digest(data)}


def main(stable, target, out):
    assert digest(stable.read_bytes()) == ZIP_BASE
    candidate, entries = parse(target)
    assert len(entries) == 897
    n, offset, size, _ = next(x for x in entries if x[0] == 'graphics/forest_wind.gdshader')
    assert digest(candidate[offset:offset+size]) == SHADER
    assert (ROOT/'VERSION').read_text().strip() == VERSION
    replacement = {'OutpostSeven.pck': candidate, 'VERSION':(ROOT/'VERSION').read_bytes(),
                   'README_RU.txt':(ROOT/'builds/README_RU.txt').read_bytes()}
    with zipfile.ZipFile(stable) as old, zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=5) as dst:
        baseline = json.loads(old.read('BUILD_MANIFEST.json'))
        assert baseline['version']=='0.31.0-preview.1' and set(baseline['files'])==set(old.namelist())-{'BUILD_MANIFEST.json'}
        records = {}
        for entry in old.infolist():
            name = entry.filename
            if name == 'BUILD_MANIFEST.json':
                continue
            prior = old.read(entry)
            assert describe(prior)==baseline['files'][name], name
            if name=='OutpostSeven.exe': assert digest(prior)==EXE
            if name=='OutpostSeven.pck': assert digest(prior)==PCK_BASE
            data=replacement.get(name,prior)
            records[name]=describe(data)
            dst.writestr(entry,data,compress_type=zipfile.ZIP_DEFLATED,compresslevel=5)
        manifest={'version':VERSION,'status':'candidate: verified Godot GL and headless; native Windows launch unverified',
                  'base_commit':COMMIT,'base_zip_sha256':ZIP_BASE,'pck_sha256':digest(candidate),
                  'exe_sha256':EXE,'files':records}
        dst.writestr(old.getinfo('BUILD_MANIFEST.json'),json.dumps(manifest,ensure_ascii=False,indent=2).encode(),
                     compress_type=zipfile.ZIP_DEFLATED,compresslevel=5)
    with zipfile.ZipFile(out) as dst:
        assert dst.testzip() is None and json.loads(dst.read('BUILD_MANIFEST.json'))==manifest
        assert set(dst.namelist())==set(records)|{'BUILD_MANIFEST.json'}
        for name, info in records.items(): assert describe(dst.read(name))==info, name
        changed={n for n in records if records[n]!=baseline['files'][n]}
        assert changed==set(replacement)
    report={'zip_sha256':digest(out.read_bytes()),'zip_bytes':out.stat().st_size,
            'version':VERSION,'zip_entries':len(records)+1,'unchanged_original_files':len(records)-len(changed),
            'changed_original_files':sorted(changed),'manifest_rewritten':True,
            'exact_pck_sha256':digest(candidate),'original_windows_exe_sha256':EXE,'native_windows_tested':False}
    out.with_suffix('.manifest.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report,indent=2))


if __name__=='__main__':
    main(*(Path(x).resolve() for x in sys.argv[1:4]))
