"""Portable, self-contained Windows distribution; validates payload and archive.

Use exact exported EXE and PCK. No dependencies or previous release needed.
"""
from pathlib import Path
import argparse
import hashlib
import json
import zipfile

ROOT = Path(__file__).resolve().parents[1]
def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()
def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, required=True)
    parser.add_argument("--pck", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    version = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
    if not version:
        raise ValueError("VERSION is empty")
    for path, magic in [(args.exe, b"MZ"), (args.pck,b"GDPC")]:
        with path.open("rb") as f:
            if f.read(len(magic)) != magic:
                raise ValueError(f"Unexpected payload format: {path}")
    members = {"OutpostSeven.exe":args.exe,"OutpostSeven.pck":args.pck,"VERSION":ROOT/"VERSION"}
    for p in sorted((ROOT/"builds").iterdir()):
        if p.is_file() and (p.suffix.lower() in {".bat",".txt",".ps1"} or p.name == "Native-OpenGL.cfg"):
            members[p.name]=p
    for name in ("Start-Safe.bat","README_RU.txt","GODOT-LICENSE.txt","GODOT-COPYRIGHT.txt"):
        if name not in members:
            raise FileNotFoundError(name)
    third_party = ROOT/"art_source"/"third_party"
    for p in sorted(third_party.rglob("*")):
        if p.is_file() and p.suffix.lower() in {".md",".txt"} and (
                p.name.lower().startswith(("readme", "license", "copying", "attribution"))):
            members["licenses/"+p.relative_to(third_party).as_posix()]=p
    # Keep the asset provenance and sound notes already shipped in 0.26.
    # These are not generated third-party material licenses; they explain origin.
    for name in ("AUDIO26_DRIVE_FOLEY_RU.md","AUDIO26_RU.md","LEE_CARVER_25_RU.md","RESCUE_TRANSPORT_25_RU.md","VALLEY_SKYLINE_26_RU.md"):
        p=ROOT/"docs"/name
        if p.is_file(): members["licenses/"+name]=p
    manifest = {"version":version,"files":{name:{"bytes":p.stat().st_size,"sha256":sha(p)}
               for name,p in sorted(members.items())}}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    temp = args.output.with_suffix(".tmp")
    with zipfile.ZipFile(temp,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for name,path in sorted(members.items()):
            z.write(path,name)
        z.writestr("BUILD_MANIFEST.json",json.dumps(manifest,ensure_ascii=False,indent=2))
    with zipfile.ZipFile(temp) as z:
        if z.testzip() is not None:
            raise ValueError("ZIP CRC invalid")
        for name, info in manifest["files"].items():
            with z.open(name) as f:
                actual = hashlib.file_digest(f,"sha256").hexdigest()
            if actual != info["sha256"] or z.getinfo(name).file_size != info["bytes"]:
                raise ValueError(f"ZIP member mismatch: {name}")
    temp.replace(args.output)
    checksum = sha(args.output)
    args.output.with_name("SHA256.txt").write_text(f"{checksum}  {args.output.name}\n",encoding="ascii")
    print(f"PORTABLE_VERIFIED {version} {len(members)} files {args.output.stat().st_size} bytes {checksum}")
if __name__=="__main__":
    main()
