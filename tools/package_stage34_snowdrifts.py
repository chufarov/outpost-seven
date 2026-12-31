"""Portable x64 .34 candidate from the verified .33 Windows scaffold and checked .34 PCK."""
from hashlib import sha256
from pathlib import Path
import json
import sys
import zipfile

from make_pck_update import parse

ROOT = Path(__file__).resolve().parents[1]
PCK_BASE = '9bf3e23c9134bc9a80a58bea1fca2a737eb6c35e612690b15a3957bb6d379a58'
ZIP_BASE = '278c255559f2e9024c355ef720f66bc4abbbb6cfdf8d87721a72660b69c53c1d'
EXE = '582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb'
VERSION = '0.34.0-preview.1'
COMMIT = '1c5168f481869f7b087e8ef95a55719eda094861'


def digest(data):
    return sha256(data).hexdigest()


def describe(data):
    return {'bytes': len(data), 'sha256': digest(data)}


def main(stable, target, out):
    assert digest(stable.read_bytes()) == ZIP_BASE
    candidate, entries = parse(target)
    assert len(entries) == 902
    proof = json.loads(target.with_suffix(".resources.json").read_text())
    assert proof["candidate_pck_sha256"] == digest(candidate)
    assert proof["unchanged_entries"] == 894 and proof["removed"] == []
    assert set(proof["replaced"]) == {"world/surface_service.gdc", "world/cabin_world.gdc", "data/save_service.gdc", "missions/day_01/day_01.gdc", ".godot/imported/terrain_near_stage18.glb-24c18806a395823f6d410f724e0e05bf.scn"}
    n, offset, size, _ = next(x for x in entries if x[0] == "data/stage34_snowdrifts.json")
    assert candidate[offset:offset+size] == (ROOT/"game"/n).read_bytes()
    assert (ROOT/'VERSION').read_text().strip() == VERSION
    replacement = {'OutpostSeven.pck': candidate, 'VERSION':(ROOT/'VERSION').read_bytes(),
                   'README_RU.txt':(ROOT/'builds/README_RU.txt').read_bytes()}
    with zipfile.ZipFile(stable) as old, zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=5) as dst:
        baseline = json.loads(old.read('BUILD_MANIFEST.json'))
        assert baseline['version']=='0.33.0-preview.1' and set(baseline['files'])==set(old.namelist())-{'BUILD_MANIFEST.json'}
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
