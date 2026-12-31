"""Repack exact .31 with only the validated Godot-exported spruce shader."""
from hashlib import sha256
from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile

from make_pck_update import parse

BASE = '49588ff33f831e26021c5b474bf66cc5958bcf4566738553c0eee7fbf6c35756'
NAME = 'graphics/forest_wind.gdshader'
ROOT = Path(__file__).resolve().parents[1]
CANDIDATE_SHADER = '6cbbeba4ee889b7ef7f2a558e9bdd12eb309386a8d7d9fb2d99e71d369ab1363'


def main(old, fresh, output):
    old_bytes, stable = parse(old)
    fresh_bytes, exported = parse(fresh)
    assert sha256(old_bytes).hexdigest() == BASE
    stable_index = {n: (o, s, m) for n, o, s, m in stable}
    exported_index = {n: (o, s, m) for n, o, s, m in exported}
    start, size, md = exported_index[NAME]
    shader = fresh_bytes[start:start+size]
    assert shader == (ROOT / 'game' / NAME).read_bytes()
    assert sha256(shader).hexdigest() == CANDIDATE_SHADER
    assert stable_index[NAME][2] != md
    with tempfile.TemporaryDirectory(prefix='stage32-exact-', dir=output.parent) as tmp:
        temp = Path(tmp)
        files = []
        for i, (n, (offset, length, _)) in enumerate(sorted(stable_index.items())):
            path = temp / str(i)
            path.write_bytes(shader if n == NAME else old_bytes[offset:offset+length])
            files.append({'path': n, 'source': str(path)})
        manifest = temp / 'manifest.json'
        manifest.write_text(json.dumps(files, separators=(',', ':')))
        env = os.environ | {f'XDG_{key}_HOME': str(temp / key.lower()) for key in ('DATA','CONFIG','CACHE')}
        cmd = ['godot','--headless','--audio-driver','Dummy','--path',str(ROOT/'game'),
               '--script',str(ROOT/'tools/pack_stage31_selected_resources.gd'),'--',
               '--manifest='+str(manifest),'--output='+str(output)]
        subprocess.run(cmd, check=True, env=env, timeout=180)
    final, out = parse(output)
    assert {n for n, *_ in out} == set(stable_index) and len(out) == len(stable_index) == 897
    modified = []
    for n, offset, length, _ in out:
        original_offset, original_length, _ = stable_index[n]
        data = final[offset:offset+length]
        if data != old_bytes[original_offset:original_offset+original_length]:
            modified.append(n)
            assert n == NAME and data == shader
    assert modified == [NAME]
    evidence = {'base_pck_sha256':BASE, 'fresh_pck_sha256':sha256(fresh_bytes).hexdigest(),
                'candidate_pck_sha256':sha256(final).hexdigest(), 'candidate_bytes':len(final),
                'shader_sha256':CANDIDATE_SHADER, 'pack_entries':len(out),
                'byte_identical_entries':len(out)-1, 'replaced_entries':modified,
                'discarded_unrelated_export_entries':sorted(set(exported_index)-set(stable_index))}
    output.with_suffix('.resources.json').write_text(json.dumps(evidence, indent=2))
    print(json.dumps(evidence, indent=2))


if __name__ == '__main__':
    main(*(Path(x).resolve() for x in sys.argv[1:4]))
