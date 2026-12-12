"""Build the studio's character data from the pinned CC0 MakeHuman assets."""

import argparse
import gzip
import hashlib
import json
from pathlib import Path, PurePosixPath
import posixpath
import subprocess
from zipfile import ZipFile


SOURCE = "1f508f6083b2f823dab15de924b3bde72e08d77c"
SYSTEM_SHA256 = "b542127a8e25547c7c29c19f2d1d2adb9a664c80396ecd694095dbc8028a0107"
TARGETS = {
    "shoulders": ["measure/measure-shoulder-dist"],
    "chest": ["torso/torso-scale-depth"],
    "torso": ["torso/torso-scale-vert"],
    "waist": ["torso/torso-vshape"],
    "hips": ["hip/hip-scale-horiz"],
    "neck": ["neck/neck-scale-horiz", "neck/neck-scale-vert"],
    "face": ["head/head-scale-horiz"],
    "nose": ["nose/nose-scale-depth"],
    "jaw": ["chin/chin-width"],
    "fat": ["stomach/stomach-tone"],
}
for side in ("l", "r"):
    for name, parts in {
        "arm": ("upperarm-scale-vert", "lowerarm-scale-vert"),
        "leg": ("upperleg-scale-vert", "lowerleg-scale-vert"),
        "hand": ("hand-scale",),
        "foot": ("foot-scale",),
    }.items():
        TARGETS[f"{side}_{name}"] = [f"armslegs/{side}-{part}" for part in parts]

PROXIES = {
    "training_clothes": "clothes/female_sportsuit01/female_sportsuit01",
    "casual_clothes": "clothes/male_casualsuit02/male_casualsuit02",
    "shoes": "clothes/shoes02/shoes02",
    "hat": "clothes/fedora01/fedora01",
    "crop": "hair/short03/short03",
    "bob": "hair/bob02/bob02",
    "curls": "hair/afro01/afro01",
    "brows": "eyebrows/eyebrow001/eyebrow001",
    "eyes": "eyes/high-poly/high-poly",
}


def obj(source, keep=None):
    points, uv, faces = [], [], []
    group = ""
    for line in source.splitlines():
        fields = line.split()
        if not fields:
            continue
        match fields[0]:
            case "v":
                points.append(tuple(float(value) for value in fields[1:4]))
            case "vt":
                uv.append((float(fields[1]), 1 - float(fields[2])))
            case "g":
                group = fields[1]
            case "f" if keep is None or group in keep:
                corners = []
                for point in fields[1:]:
                    indices = point.split("/")
                    corners.append((int(indices[0]) - 1, int(indices[1]) - 1))
                for i in range(1, len(corners) - 1):
                    triangle = [corners[0], corners[i], corners[i + 1]]
                    if len({point[0] for point in triangle}) == 3:
                        faces.append(triangle)
    remap, vertices, texcoords, indices, original_faces = {}, [], [], [], []
    for triangle in faces:
        for corner in triangle:
            if corner not in remap:
                remap[corner] = len(vertices)
                vertices.append(corner[0])
                texcoords.extend(uv[corner[1]])
            indices.append(remap[corner])
            original_faces.append(corner[0])
    return points, {"vertices": vertices, "uv": texcoords, "indices": indices, "faces": original_faces}


def target(paths, direction=""):
    result = {}
    for path in paths:
        for line in Path(f"{path}{direction}.target").read_text(encoding="utf-8-sig").splitlines():
            values = line.split("#", 1)[0].split()
            if not values:
                continue
            index = int(values[0])
            old = result.get(index, (0, 0, 0))
            result[index] = tuple(round(a + float(b), 6) for a, b in zip(old, values[1:]))
    return [value for index, xyz in sorted(result.items()) for value in (index, *xyz)]


def normalized_weights(weights):
    strongest = sorted(weights.items(), key=lambda pair: (-pair[1], pair[0]))[:4]
    total = sum(weight for _, weight in strongest)
    values = [(index, round(weight / total, 6)) for index, weight in strongest] if total > 0 else [(0, 1)]
    return values + [(0, 0)] * (4 - len(values))


def skin(mesh, lookup):
    mesh["bones"], mesh["weights"] = [], []
    for point in mesh["vertices"]:
        for bone, weight in normalized_weights(lookup[point]):
            mesh["bones"].append(bone)
            mesh["weights"].append(weight)


def proxy(archive, base_name, lookup, output, key):
    folder = PurePosixPath(base_name).parent
    def read(name):
        return archive.read(posixpath.normpath(str(folder / name))).decode("utf-8", errors="replace")

    source = read(PurePosixPath(base_name).name + ".mhclo")
    if "explicitly released as CC0" not in source:
        raise ValueError(f"Missing asset license notice for {base_name}")
    refs, hidden, scales, settings = [], set(), [[], [], []], {}
    mode = ""
    for line in source.splitlines():
        fields = line.split("#", 1)[0].split()
        if not fields:
            continue
        first = fields[0]
        if first in ("obj_file", "material"):
            settings[first] = fields[1]
        elif first in ("x_scale", "y_scale", "z_scale"):
            scales["xyz".index(first[0])] = [int(fields[1]), int(fields[2]), float(fields[3])]
        elif first in ("verts", "delete_verts", "weights"):
            mode = first
        elif mode == "verts" and first.isdecimal():
            if len(fields) == 1:
                refs.append([int(first), 0, 0, 1, 0, 0, 0, 0, 0])
            else:
                refs.append([*map(int, fields[:3]), *map(float, fields[3:])])
        elif mode == "delete_verts" and first.isdecimal():
            previous = None
            range_pending = False
            for field in fields:
                if field == "-":
                    range_pending = True
                    continue
                end = int(field)
                hidden.update(range(previous, end + 1) if range_pending else [end])
                previous, range_pending = end, False
    points, mesh = obj(read(settings["obj_file"]))
    if len(points) != len(refs) or any(len(row) != 9 for row in refs):
        raise ValueError(f"Invalid references in {base_name}")
    weights = []
    for row in refs:
        influences = {}
        for reference, scale in zip(row[:3], row[3:6]):
            for index, value in lookup[reference].items():
                influences[index] = influences.get(index, 0.0) + value * max(scale, 0)
        weights.append(influences)
    skin(mesh, weights)
    mesh.update(refs=[item for row in refs for item in row], hidden=sorted(hidden), scales=scales)
    material_path = PurePosixPath(settings["material"])
    material_folder = folder / material_path.parent
    for line in read(settings["material"]).splitlines():
        fields = line.split()
        if fields and fields[0] == "diffuseTexture":
            file = posixpath.normpath(str(material_folder / fields[1]))
            png = output / f"{key}.png"
            png.write_bytes(archive.read(file))
            mesh["texture"] = png.name
            mesh["source_texture"] = file
            break
    return mesh


def build(source, archive_path, output):
    revision = subprocess.check_output(["git", "-C", source, "rev-parse", "HEAD"], text=True).strip()
    with archive_path.open("rb") as archive_file:
        archive_hash = hashlib.file_digest(archive_file, "sha256").hexdigest()
    if revision != SOURCE or archive_hash != SYSTEM_SHA256:
        raise ValueError("Use the pinned MakeHuman source and system CC0 archive.")
    data = source / "makehuman" / "data"
    points, body = obj((data / "3dobjs/base.obj").read_text(encoding="utf-8"), {"body"})
    rig = json.loads((data / "rigs/default.mhskel").read_text(encoding="utf-8"))
    weights = json.loads((data / "rigs/default_weights.mhw").read_text(encoding="utf-8"))
    if rig["license"] != "CC0" or weights["license"] != "CC0":
        raise ValueError("Unexpected rig or weight license")
    bones = []
    labels = {}

    def add(name):
        if name in labels:
            return labels[name]
        spec = rig["bones"][name]
        parent = add(spec["parent"]) if spec["parent"] else -1
        labels[name] = len(bones)
        bones.append([name, parent, rig["joints"][spec["head"]], rig["joints"][spec["tail"]]])
        return labels[name]

    for name in rig["bones"]:
        add(name)
    lookup = [{} for point in points]
    for name, rows in weights["weights"].items():
        for index, influence in rows:
            lookup[index][labels[name]] = influence
    skin(body, lookup)
    macros = {}
    targets = data / "targets"
    for body_type in ("male", "female"):
        for region in ("african", "asian", "caucasian"):
            name = f"{region}-{body_type}-young"
            macros[name] = target([targets / "macrodetails" / name])
        for muscle in ("minmuscle", "averagemuscle", "maxmuscle"):
            for weight in ("minweight", "averageweight", "maxweight"):
                name = f"{body_type}-young-{muscle}-{weight}"
                macros[name] = target([targets / "macrodetails" / ("universal-" + name)])
    shapes = {key: [target([targets / part for part in parts], "-" + direction)
                    for direction in ("decr", "incr")] for key, parts in TARGETS.items()}
    output.mkdir(parents=True, exist_ok=True)
    with ZipFile(archive_path) as archive:
        meshes = {key: proxy(archive, value, lookup, output, key) for key, value in PROXIES.items()}
    payload = {"version": 1, "points": [v for p in points for v in p], "body": body,
               "bones": bones, "macros": macros, "shapes": shapes, "meshes": meshes}
    encoded = json.dumps(payload, separators=(",", ":"), allow_nan=False).encode()
    (output / "human.anatomy").write_bytes(gzip.compress(encoded, compresslevel=9, mtime=0))
    print(f"{len(points)} source vertices, {len(body['indices']) // 3} body triangles, {len(bones)} bones")
    for key, mesh in meshes.items():
        print(key, len(mesh["indices"]) // 3, mesh.get("source_texture", "no texture"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("system_archive", type=Path)
    parser.add_argument("--output", type=Path, default=Path("assets/anatomy"))
    args = parser.parse_args()
    build(args.source, args.system_archive, args.output)
