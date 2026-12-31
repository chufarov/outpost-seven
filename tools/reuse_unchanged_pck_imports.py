"""Reuse exact imported artifacts only for source assets known unchanged.

Run after editor import using a verified prior PCK, with --exclude-source for
each changed model, texture, or import settings. Skips every matching basename
conservatively (imported paths store original basename + source path hash).
Never replace a newly imported changed model or texture with the older artifact.
"""
from pathlib import Path
import argparse
from make_pck_update import parse

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prior_pck",type=Path)
    parser.add_argument("project",type=Path)
    parser.add_argument("--exclude-source",action="append",default=[])
    args=parser.parse_args()
    root=args.project.resolve()
    excluded={Path(v).name.removesuffix(".import") for v in args.exclude_source}
    b,items=parse(args.prior_pck)
    n=size=0
    skipped=[]
    for name,off,length,md in items:
        if not name.startswith(".godot/imported/"):continue
        path=root/name
        if any(path.name.startswith(base+"-") for base in excluded):
            skipped.append(name)
            continue
        if not path.is_file():continue
        raw=b[off:off+length]
        if path.read_bytes()!=raw:
            path.write_bytes(raw);n+=1;size+=length
    print("Reused exact published import artifacts:",n,"bytes:",size)
    print("Preserved new imports:",len(skipped))
    for name in sorted(skipped):print("  ",name)

if __name__=="__main__":main()
