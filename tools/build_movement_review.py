"""Assemble a local, standalone HTML viewer for the V1.8.4 test receipts."""
from pathlib import Path
from shutil import copyfile
import json
import sys

front, scout, output = map(Path, sys.argv[1:])
output.mkdir(parents=True, exist_ok=False)
files = output/"art"
files.mkdir()
clips = {}
layers = {"Front": [], "Left": [], "Scout": []}
for folder in (front, scout):
    for source in folder.iterdir():
        if not source.is_file() or source.suffix not in (".png",".pixelrig",".pixelmotion",".json"):
            continue
        if source.name.endswith("-sheet.frames.json"):
            clips[source.name.split("-sheet.")[0]] = json.loads(source.read_text("utf8"))
        for character, names in layers.items():
            if source.name.startswith(character+"-part-"):
                names.append(source.name)
        copyfile(source,files/source.name)
for names in layers.values():
    names.sort()
assert all(layers.values()) and len(clips)==7
template = Path(__file__).with_name("movement_review.html").read_text("utf8")
data = json.dumps([clips, layers], ensure_ascii=False).replace("<",r"\u003c")
(output/"index.html").write_text(template.replace("/*receipt*/null",data),"utf8")
print(output/"index.html",len(list(files.iterdir())),"files")
