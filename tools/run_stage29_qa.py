"""Run exact PCK regression suite, then replay post-chapter actions from the
actual completed-day save. No owner save data or fixed-FPS performance claims.
Usage: python tools/run_stage29_qa.py path/to/OutpostSeven.pck output_dir
"""
from pathlib import Path
import json, os, subprocess, sys

pack, out = (Path(s).resolve() for s in sys.argv[1:3])
out.mkdir(parents=True, exist_ok=True)
subprocess.run([sys.executable, str(Path(__file__).with_name('run_stage28_qa.py')),
                str(pack), str(out)], check=True)
full_day = out / 'full_day_60'
env = os.environ.copy()
for key, name in [('XDG_DATA_HOME', 'data'), ('XDG_CACHE_HOME', 'cache'), ('XDG_CONFIG_HOME', 'config')]:
    env[key] = str(full_day / name)
args = ['godot', '--headless', '--audio-driver', 'Dummy', '--main-pack', str(pack),
        '--fixed-fps', '60', '--script', 'res://tests/test_stage29_free_exploration.gd',
        '--', '--qa-stage22', '--profile=0', '--verify-stage29-checkpoints']
log = out / 'stage29_free_exploration.log'
with log.open('w') as stream:
    result = subprocess.run(args, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=240)
text = log.read_text()
summary = [line for line in text.splitlines() if line.startswith('STAGE29_FREE_EXPLORATION ')]
passed = result.returncode == 0 and summary == ['STAGE29_FREE_EXPLORATION 101/101'] and not any(s in text for s in ['SCRIPT ERROR:', 'Parse Error', 'FAIL ', 'ObjectDB instances were leaked'])
print(summary)
(out / 'stage29_result.json').write_text(json.dumps({'pass': passed, 'exit': result.returncode, 'summary': summary}, indent=2))
if not passed: sys.exit(1)

# Use the freshly generated lake checkpoint, not a stale or fabricated save.
import shutil
arrival = list((full_day / 'data').rglob('outpost7_lake_qa.json'))
if len(arrival) != 1:
    raise SystemExit('Expected exactly one actual lake arrival checkpoint')
shutil.copyfile(arrival[0], arrival[0].with_name('lake_arrival_baseline.json'))
autosave_args = args[:]
autosave_args[autosave_args.index('res://tests/test_stage29_free_exploration.gd')] = 'res://tests/test_stage29_autosave.gd'
autosave_args.remove('--verify-stage29-checkpoints')
autosave_log = out / 'stage29_autosave.log'
with autosave_log.open('w') as stream:
    result = subprocess.run(autosave_args, env=env, stdout=stream, stderr=subprocess.STDOUT, timeout=240)
text = autosave_log.read_text()
summary = [line for line in text.splitlines() if line.startswith('STAGE29_AUTOSAVE ')]
passed = result.returncode == 0 and summary == ['STAGE29_AUTOSAVE 33/33 stage=12'] and not any(s in text for s in ['SCRIPT ERROR:', 'Parse Error', 'FAIL ', 'ObjectDB instances were leaked'])
print(summary)
(out / 'stage29_autosave_result.json').write_text(json.dumps({'pass': passed, 'exit': result.returncode, 'summary': summary}, indent=2))
if not passed: sys.exit(1)
