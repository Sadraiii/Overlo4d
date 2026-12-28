#!/usr/bin/env python3
"""Renders the muscle view's body from the same 3D model the exercise demos use.

Writes Resources/MuscleBody: a grey front and back picture of the male and female body, one
soft mask per muscle to tint, a coarse label grid for taps, and manifest.json that places them.
The pictures are committed, so run this only after the 3D data or this script changes:

    bash scripts/exercises3d/fetch.sh && python3 scripts/muscle_body.py

Needs numpy and Pillow. Data: talktofit-3d-exercises (MIT), see Sources/Overlo4dPlayer/LICENSE.
"""
import heapq
import json
import shutil
import struct
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "Resources/Exercise3D"
OUT = ROOT / "Resources/MuscleBody"

# The bottom of a lateral raise: standing straight with the arms just clear of the trunk.
POSE_CLIP, POSE_FRAME = "dumbbell-lateral-raise", 6
WIDTH, HEIGHT = 540, 1080
SUPERSAMPLE = 2
LABEL_CELL = 4
MASK_BLUR = 0.8
# World units shown from the soles up, as a share of the body's own height.
FRAME_HEIGHT = 1.03
# Triangles this far down the concavity ranking (percent) seed a muscle belly; the rest, the
# grooves between bellies, are filled from them. Seeds smaller than the minimum are noise.
BELLY_PERCENTILE = 55
MINIMUM_BELLY_TRIANGLES = 8

# The data's muscle names, mapped to the app's `Muscle` cases. Hip flexors, tibialis and neck
# are not tracked by the app, so they stay grey.
MUSCLES = {
    "Chest": "chest", "Front Delts": "frontDelts", "Side Delts": "sideDelts",
    "Rear Delts": "rearDelts", "Biceps": "biceps", "Triceps": "triceps", "Forearms": "forearms",
    "Core": "abs", "Obliques": "obliques", "Traps": "traps", "Upper Back": "upperBack",
    "Lats": "lats", "Lower Back": "lowerBack", "Glutes": "glutes", "Abductors": "glutes",
    "Quads": "quads", "Hamstrings": "hamstrings", "Adductors": "adductors", "Calves": "calves",
}
ORDER = list(dict.fromkeys(MUSCLES.values()))

# Bellies the data marks wrongly, mostly the layered back, checked by eye. The numbers come from
# `bellies`, which gives the same ones every run for the pinned data; the mirror twin follows.
CORRECTIONS = {
    "male": {
        "traps": [54, 58, 59, 60, 121], "upperBack": [55], "lats": [50, 52, 53], None: [16],
    },
    "female": {"traps": [79, 81, 166], "lats": [71, 78], "abs": [106], None: [15, 104, 125]},
}
# Side bellies that carry on round to the back: their rear-facing part belongs to this muscle.
REAR_FACES = {"male": {22: "lats"}}
# Shoulders modelled as a single belly: its forward half is the front delt.
ONE_PIECE_SHOULDERS = {"female": [155]}


def read_clip(path):
    raw = path.read_bytes()
    start = struct.unpack("<I", raw[4:8])[0]
    return json.loads(raw[8:start].rstrip(b"\0 ")), raw[start:]


def section(header, data, key, dtype):
    offset, length = header["layout"][key]
    return np.frombuffer(data[offset:offset + length], dtype=dtype)


def posed_body(sex):
    """Vertex positions, normals, texture coordinates and triangles of the standing body."""
    header, data = read_clip(DATA / f"clips/{POSE_CLIP}-{sex}.bin")
    rig_path = DATA / "rigs" / header["rig"]
    rig = json.loads(rig_path.with_suffix(".json").read_text())
    rig_data = rig_path.with_suffix(".bin").read_bytes()
    joint_count = len(rig["joints"])
    weld = section(rig, rig_data, "weld", np.uint16).astype(int)
    spans = section(rig, rig_data, "spans", np.uint8).astype(int)
    bones = section(rig, rig_data, "bones", np.uint8).astype(int)
    bind = section(rig, rig_data, "bind", np.float32).reshape(-1, 4)
    frames = section(header, data, header["paths"]["good"], np.float32)
    joints = frames.reshape(-1, joint_count, 3, 4)[POSE_FRAME]

    # Each point is the sum of its bones' transforms of a preweighted rest position.
    moved = np.einsum("nij,nj->ni", joints[bones], bind)
    points = np.zeros((len(spans), 3), np.float32)
    np.add.at(points, np.repeat(np.arange(len(spans)), spans), moved)

    triangles = section(rig, rig_data, "indices", np.uint16).astype(int).reshape(-1, 3)
    corners = points[weld[triangles]]
    face_normals = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    normals = np.zeros_like(points)
    for corner in range(3):
        np.add.at(normals, weld[triangles[:, corner]], face_normals)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    uv = section(rig, rig_data, "uv", np.uint16).reshape(-1, 2) / 65535
    return points[weld], normals[weld], uv, triangles, weld[triangles]


def triangle_muscles(sex, triangle_count):
    """Which muscle each triangle belongs to (index into ORDER, -1 for none).

    Every clip marks the triangles of the muscles it trains, so together they map the whole body.
    """
    catalog = {entry["id"]: entry for entry in json.loads((DATA / "catalog.json").read_text())}
    votes = defaultdict(lambda: np.zeros(triangle_count, np.int32))
    clips = defaultdict(int)
    for path in sorted((DATA / "clips").glob(f"*-{sex}.bin")):
        header, data = read_clip(path)
        faces = section(header, data, "faces", np.uint16)
        offset = 0
        muscles = catalog[path.name[: -len(f"-{sex}.bin")]]["muscles"]
        for muscle, index_count in zip(muscles, header["counts"][1:]):
            face_count = index_count // 3
            votes[muscle["name"]][faces[offset:offset + face_count]] += 1
            clips[muscle["name"]] += 1
            offset += face_count
    share = np.zeros((len(ORDER), triangle_count))
    for name, muscle in MUSCLES.items():
        if clips[name]:
            row = ORDER.index(muscle)
            share[row] = np.maximum(share[row], votes[name] / clips[name])
    return np.where(share.max(axis=0) > 0.5, share.argmax(axis=0), -1)


def groove_scores(points, faces, neighbours):
    """How deep in a groove each triangle lies: positive where the surface folds inward."""
    corners = points[faces]
    face_normals = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    normals = np.zeros_like(points)
    for corner in range(3):
        np.add.at(normals, faces[:, corner], face_normals)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)

    edges = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    start, end = np.unique(np.sort(edges, axis=1), axis=0).T
    step = points[end] - points[start]
    step /= np.maximum(np.linalg.norm(step, axis=1, keepdims=True), 1e-9)
    concavity, degree = np.zeros(len(points)), np.zeros(len(points))
    np.add.at(concavity, start, (step * normals[start]).sum(1))
    np.add.at(concavity, end, -(step * normals[end]).sum(1))
    np.add.at(degree, start, 1)
    np.add.at(degree, end, 1)
    scores = (concavity / np.maximum(degree, 1))[faces].mean(1)
    # Smoothed once over the neighbouring triangles so single creases don't split a belly.
    return np.array([
        (2 * scores[face] + sum(scores[n] for n in near)) / (2 + len(near))
        for face, near in enumerate(neighbours)
    ])


def bellies(points, faces):
    """Splits the surface along its grooves. Returns a belly number for every triangle."""
    sharing = defaultdict(list)
    for face, (a, b, c) in enumerate(faces):
        for edge in ((a, b), (b, c), (c, a)):
            sharing[min(edge), max(edge)].append(face)
    neighbours = [[] for _ in faces]
    for group in sharing.values():
        for face in group:
            neighbours[face] += [other for other in group if other != face]
    scores = groove_scores(points, faces, neighbours)
    seed = scores < np.percentile(scores, BELLY_PERCENTILE)

    belly = np.full(len(faces), -1)
    count = 0
    seen = np.zeros(len(faces), bool)
    for first in np.flatnonzero(seed):
        if seen[first]:
            continue
        seen[first] = True
        members = [first]
        for face in members:  # Grows while iterating: a flood fill over the seeds.
            for other in neighbours[face]:
                if seed[other] and not seen[other]:
                    seen[other] = True
                    members.append(other)
        if len(members) >= MINIMUM_BELLY_TRIANGLES:
            belly[members] = count
            count += 1

    # Flood the grooves from the bellies, shallowest triangles first.
    queue = [(scores[o], o, belly[f]) for f in np.flatnonzero(belly >= 0) for o in neighbours[f] if belly[o] < 0]
    heapq.heapify(queue)
    while queue:
        _, face, number = heapq.heappop(queue)
        if belly[face] >= 0:
            continue
        belly[face] = number
        for other in neighbours[face]:
            if belly[other] < 0:
                heapq.heappush(queue, (scores[other], other, number))
    return belly


def mirrored_triangles(centres):
    """For every triangle, the one closest to its reflection on the other side of the body."""
    reflected = centres * [-1, 1, 1]
    return np.concatenate([
        ((chunk[:, None] - centres[None]) ** 2).sum(-1).argmin(1)
        for chunk in np.array_split(reflected, len(centres) // 500 + 1)
    ])


def anatomical_muscles(points, faces, marked, corrections, rear_faces, shoulders=()):
    """Gives each whole muscle belly the muscle most of it is marked as.

    The data marks muscles with blocky regions; the grooves in the mesh give the real outlines.
    Both sides of the body vote together. The mesh's grooves differ slightly between them, so one
    side's outlines are then mirrored onto the other.
    """
    belly = bellies(points, faces)
    corners = points[faces]
    area = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1)
    twins = mirrored_triangles(corners.mean(1))
    mirrored = marked[twins]
    votes = np.zeros((belly.max() + 1, len(ORDER) + 1))  # The last column is "no muscle".
    for labels in (marked, mirrored):
        np.add.at(votes, (belly[belly >= 0], labels[belly >= 0]), area[belly >= 0])
    winner = votes.argmax(1)
    winner[winner == len(ORDER)] = -1
    for muscle, numbers in corrections.items():
        for number in numbers:
            other_side = belly[twins[belly == number]]
            twin = np.bincount(other_side[other_side >= 0]).argmax()
            winner[[number, twin]] = -1 if muscle is None else ORDER.index(muscle)
    muscles = np.where(belly >= 0, winner[belly], -1)
    facing = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])[:, 2]
    for number, muscle in rear_faces.items():
        muscles[(belly == number) & (facing < 0)] = ORDER.index(muscle)
    centres = corners.mean(1)
    muscles = np.where(centres[:, 0] > 0, muscles[twins], muscles)
    forward = centres[:, 2]
    for number in shoulders:
        other_side = belly[twins[belly == number]]
        twin = np.bincount(other_side[other_side >= 0]).argmax()
        for side in (belly == number, belly == twin):
            muscles[side & (forward > np.median(forward[side]))] = ORDER.index("frontDelts")
    return muscles


def rasterize(screen, depth, triangles):
    """The front-most triangle and its barycentric weights for every pixel."""
    width, height = WIDTH * SUPERSAMPLE, HEIGHT * SUPERSAMPLE
    nearest = np.full((height, width), -np.inf)
    owner = np.full((height, width), -1)
    weights = np.zeros((height, width, 3))
    for number, corners in enumerate(triangles):
        (x0, y0), (x1, y1), (x2, y2) = screen[corners]
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(area) < 1e-9:
            continue
        left, right = max(int(min(x0, x1, x2)), 0), min(int(max(x0, x1, x2)) + 2, width)
        top, bottom = max(int(min(y0, y1, y2)), 0), min(int(max(y0, y1, y2)) + 2, height)
        if left >= right or top >= bottom:
            continue
        x, y = np.meshgrid(np.arange(left, right) + 0.5, np.arange(top, bottom) + 0.5)
        w1 = ((x - x0) * (y2 - y0) - (x2 - x0) * (y - y0)) / area
        w2 = ((x1 - x0) * (y - y0) - (x - x0) * (y1 - y0)) / area
        w0 = 1 - w1 - w2
        z = w0 * depth[corners[0]] + w1 * depth[corners[1]] + w2 * depth[corners[2]]
        window = nearest[top:bottom, left:right]
        front = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6) & (z > window)
        if front.any():
            window[front] = z[front]
            owner[top:bottom, left:right][front] = number
            weights[top:bottom, left:right][front] = np.stack([w0, w1, w2], -1)[front]
    return owner, weights


def render(body, muscles, texture, back):
    """Grey shading, coverage and muscle of every pixel, seen from the front or the back."""
    points, normals, uv, triangles = body[:4]
    if back:
        turn = np.array([-1, 1, -1])
        points, normals = points * turn, normals * turn
    scale = HEIGHT * SUPERSAMPLE / (points[:, 1].max() * FRAME_HEIGHT)
    screen = np.stack([
        points[:, 0] * scale + WIDTH * SUPERSAMPLE / 2,
        HEIGHT * SUPERSAMPLE - (points[:, 1] + points[:, 1].max() * (FRAME_HEIGHT - 1) / 2) * scale,
    ], axis=1)
    owner, weights = rasterize(screen, points[:, 2], triangles)
    covered = owner >= 0
    corners, barycentric = triangles[owner[covered]], weights[covered]

    normal = (normals[corners] * barycentric[..., None]).sum(1)
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9)
    normal[normal[:, 2] < 0] *= -1  # Faces are two-sided: light the side facing the camera.
    coordinate = (uv[corners] * barycentric[..., None]).sum(1)
    rows, columns = texture.shape[:2]
    albedo = texture[
        np.clip((coordinate[:, 1] * rows).astype(int), 0, rows - 1),
        np.clip((coordinate[:, 0] * columns).astype(int), 0, columns - 1),
    ] / 255
    key = np.array([-0.45, 0.5, 0.74])
    key /= np.linalg.norm(key)
    light = 0.46 + 0.56 * np.clip(normal @ key, 0, 1) + 0.10 * np.clip(normal[:, 2], 0, 1)

    shade = np.zeros(owner.shape)
    shade[covered] = np.clip(albedo * light, 0, 1)
    label = np.where(covered, muscles[owner], -1)
    return shade, covered, label


def shrink(values):
    """Averages the supersampled pixels down to the output size."""
    return values.reshape(HEIGHT, SUPERSAMPLE, WIDTH, SUPERSAMPLE).mean(axis=(1, 3))


def grey_alpha(grey, alpha):
    pixels = np.stack([grey, alpha], axis=-1)
    return Image.fromarray(np.round(pixels * 255).astype(np.uint8), "LA")


def write_side(name, shade, covered, label):
    alpha = shrink(covered.astype(float))
    # Averaged over covered pixels only, so the outline doesn't darken toward the background.
    grey = shrink(shade) / np.maximum(alpha, 1e-9)
    grey_alpha(np.clip(grey, 0, 1), alpha).save(OUT / f"{name}.png")

    places = {}
    for index, muscle in enumerate(ORDER):
        coverage = shrink((label == index).astype(float))
        mask = Image.fromarray(np.round(coverage * 255).astype(np.uint8))
        mask = mask.filter(ImageFilter.GaussianBlur(MASK_BLUR))
        box = mask.point(lambda value: 255 if value > 8 else 0).getbbox()
        # Slivers peeking round the side of the body would only be noise.
        if box is None or coverage.sum() < 120:
            continue
        cropped = np.asarray(mask.crop(box)) / 255
        grey_alpha(np.ones_like(cropped), cropped).save(OUT / f"{name}-{muscle}.png")
        places[muscle] = [box[0], box[1], box[2] - box[0], box[3] - box[1]]

    offset = LABEL_CELL * SUPERSAMPLE // 2
    cells = label[offset::LABEL_CELL * SUPERSAMPLE, offset::LABEL_CELL * SUPERSAMPLE]
    visible = np.isin(cells, [ORDER.index(muscle) for muscle in places])
    (OUT / f"{name}.labels").write_bytes(np.where(visible, cells + 1, 0).astype(np.uint8).tobytes())
    return places


def main():
    if not (DATA / "catalog.json").exists():
        raise SystemExit("No 3D data. Run: bash scripts/exercises3d/fetch.sh")
    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir(parents=True)
    manifest = {
        "width": WIDTH, "height": HEIGHT, "labelCell": LABEL_CELL,
        "muscles": ORDER, "places": {},
    }
    for sex in ("male", "female"):
        body = posed_body(sex)
        points, _, _, triangles, faces = body
        welded = np.zeros((faces.max() + 1, 3))
        welded[faces] = points[triangles]
        muscles = anatomical_muscles(
            welded, faces, triangle_muscles(sex, len(triangles)),
            CORRECTIONS[sex], REAR_FACES.get(sex, {}), ONE_PIECE_SHOULDERS.get(sex, ()))
        texture = np.asarray(Image.open(DATA / f"skins/{sex}.jpg").convert("L"))
        for side in ("front", "back"):
            name = f"{sex}-{side}"
            manifest["places"][name] = write_side(name, *render(body, muscles, texture, side == "back"))
            print(name, "muscles:", ", ".join(manifest["places"][name]))
    (OUT / "manifest.json").write_text(json.dumps(manifest, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    main()
