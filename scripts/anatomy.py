"""Anatomy figure generator for Overlo4d.

The body is drawn for the viewer's left half of a 200x400 figure and mirrored. Every shape is a
list of points; the generator runs a smooth closed curve through them, so a muscle is edited by
moving its points rather than hand-writing Bezier handles. A point written "!x,y" is a sharp corner.

    python3 scripts/anatomy.py swift > Sources/Overlo4d/Exercises/AnatomyShapes.swift
    python3 scripts/anatomy.py js > scripts/mockups/anatomy.js

Each side has an outline (the silhouette, which clips everything else), muscle regions and a few
open contour lines (collarbones, kneecaps, spine) that are only stroked. Muscles may overshoot the
outline; the clip trims them to the body. Output paths use only absolute M, L, C and Z so the Swift
parser stays tiny.
"""
import json
import sys

W = 200
DETAIL = True

# The silhouette's left half, from the top of the head down the outside of the body and back up the
# inside of the leg to the crotch. The hand is palm forward, so the thumb is on the outer side.
OUTLINE = (
    "100,6 91.5,8 86,14.5 83.8,23 83.8,28.5 81.8,29.5 81.8,35 84.5,38 86,43 89.3,48 89.8,54 89,60.5 84,65.5 "
    "74,69.5 62,73 51,77 43,84 38,93.5 35.5,106 34,124 32,138 30,151 27,165 24.5,182 24,198 24,210 22.5,219 "
    "18.5,226 16,233.5 16.8,237.5 19.8,237 !23.5,231 22,240 23,247 26,250.5 30,251 34,248.5 37.5,241 40,232 "
    "41,221 41,211 44.5,198 49,182 53,167 56,153 58,140 59.5,128 !61.5,119 62.5,132 65,146 67.5,160 68.5,172 "
    "66.5,186 62.5,200 59.5,216 56.5,234 55.5,252 57,270 60.5,286 63.5,298 64,308 59.5,320 57,334 58.5,349 "
    "64,363 69,374 69.5,381 66.5,387 62,392 62,395.5 !65,397.5 !87,397.5 89,393 87,384 86,376 89,362 92.5,346 "
    "94,330 91.5,316 90.5,304 92,292 94.5,276 96.5,258 98.5,242 !100,231"
)

# (muscle or None, points, mirrored?[, DETAIL])
# Regions are drawn in order, and every one is edged in the skin colour, so neighbours that touch
# are separated by one even line. A DETAIL region is a sliver on its own muscle that only adds the
# line between two heads (upper and lower chest, the serratus); it isn't tapped or measured.
# motion_figure.py cuts its front parts from FRONT: a new muscle there, or a new untracked shape or
# line away from the neck and shins, needs a matching entry in that script.
FRONT = [
    # Neck: the two straps from behind the ears to the breastbone, which also mark the jaw.
    (None, "!89.5,44 93.5,50 96.5,58 99,68 !99.2,75 95,71 91.8,63 90,54", True),
    ("traps", "!89.6,56.5 85,63 76,68 63,73 !59,76 70,76.2 82,75.2 !93.5,74 91.5,66", True),
    ("sideDelts", "!65,74.5 53,75.5 43,81.5 36.5,91 33.5,103 34,114 !39.5,123.5 46,112 49.5,99 55.5,87 !65,77", True),
    ("frontDelts", "!67,76.5 58,85 52,96 46.5,109 !41,122 47.5,119 54,111 60,102 66,92 !72,78.5 69.5,76.5", True),
    ("chest", "!73,78.5 86,77.5 !99.3,79.5 99.4,100 !99.3,121 93,126 83,127.5 72,124.5 64,117 !58.5,107 62,101 68,91", True),
    ("chest", "!62,103.5 74,96.5 86,94.5 !99.3,95.5 86,95.5 74,97.5", True, DETAIL),
    ("triceps", "!40,122 35,131 33,143 33.8,153 !36,158 37.5,147 38,134 !42,124", True),
    ("triceps", "!58,117 61.5,128 60.5,141 57.5,152 !54,158 56,145 57,131 !55.5,119.5", True),
    ("biceps", "!55,111.5 57.5,121 57.5,133 55,146 51,156 !47,161.5 42.5,159 39.5,150 39,139 40.5,128 !43.5,123 49.5,119", True),
    ("forearms", "!38,155 32,160 27.5,172 24.5,188 23.5,204 !25.5,216 !31,216 33,203 37,189 41,176 42.5,166 !41,159", True),
    ("forearms", "!43,163.5 49,164.5 !56,157 54.5,169 50.5,182 45.5,195 42,207 !40,217 !33.5,216.5 35.5,204 39.5,190 43,176", True),
    ("abs", "R 87.6,130 99.3,128.6 99.3,143.4 86.6,144.6", True),
    ("abs", "R 86.4,146.6 99.3,145.4 99.3,160.4 86,161.2", True),
    ("abs", "R 86,163.4 99.3,162.6 99.3,177.4 86.4,178", True),
    ("abs", "!86.8,180.4 !99.3,179.6 !99.3,214 96.5,220 92,213 89,202 87.4,191", True),
    ("obliques", "!61,118 69,126 77,129.5 !85,130.5 84,148 83.6,166 84.4,184 87,199 !89,209 82,204.5 74,197 "
                 "!64,190 68,176 67,162 64.5,146 !60,130", True),
    ("obliques", "!63.5,130.5 72,133.5 !80.5,140.5 71,135", True, DETAIL),
    ("obliques", "!65,141 73,143.5 !81.5,151 72,145", True, DETAIL),
    ("obliques", "!66.5,152 74,154.5 !82,162 73,156", True, DETAIL),
    ("quads", "!66,197 61,209 56.5,224 53.5,244 54,262 58,278 !65,295 69,285 68.5,266 68,244 70,224 !73.5,205.5", True),
    ("quads", "!75,207 81,217 85.5,234 86.5,252 84.5,270 82,283 !79,292 74,288 71.5,274 69.8,252 70.2,232 !72.5,215", True),
    ("quads", "!89.5,257 94,268 95.5,282 93.5,294 88.5,300.5 83,298.5 !81.5,292 85,279 86.5,268", True),
    ("adductors", "!78.5,211.5 89,221 !99.5,232.5 98.8,244 96.5,259 !92,276 88.5,262 87,244 83.5,226", True),
    (None, "78,294.5 73.5,297.5 72.8,304 75,310 !78,313 81,310 83,304 82.4,297.5", True),
    ("calves", "!66,310 59,319 55.5,334 58,349 63.5,362 !70.5,376 73,362 75,342 74.5,322 !71.5,312", True),
    ("calves", "!84.5,310 91,316 95,330 93.5,345 89,358 !83.5,368 81.5,352 80.8,336 81.5,320", True),
]
FRONT_LINES = [
    ("!69,76.8 81,75.8 91,76.6 !97.5,78.6", True),     # collarbone
    ("!27,240 !26.2,249", True),                        # fingers
    ("!30.8,240.5 !31,250", True),
    ("!34.5,238 !35,246.5", True),
    ("!78,316 78.4,340 !77.5,370", True),               # shin
    ("!68,192 77,204 !91,217", True),                   # hip crease
    ("!68.5,390.5 !69,396", True),                      # toes
    ("!74,391 !74,396", True),
]
BACK = [
    ("traps", "!100,47 95.5,55 89.8,62 80,68.5 !62,74 73,80.5 83,89 90,100 95,117 !100,138 "
              "105,117 110,100 117,89 127,80.5 !138,74 120,68.5 110.2,62 104.5,55", False),
    ("traps", "!100,56 100.6,96 !100,132 99.4,96", False, DETAIL),
    ("sideDelts", "!65,74.5 53,75.5 43,81.5 36.5,91 33.5,103 34,114 !39.5,123.5 46,112 49.5,99 55.5,87 !65,77", True),
    ("rearDelts", "!66,76 !72,81 68,90 61,99 52,108 !42,122 46.5,109 50,97 56.5,86", True),
    ("upperBack", "!73,82.5 82.5,90.5 89,101 !93,112 87,116.5 77,119 68,118.5 !58.5,112 61,104 69,96", True),
    ("upperBack", "!62,110 74,107 !89,101 75,108", True, DETAIL),
    ("lats", "!59.5,115.5 68,121 78,121.5 88,118 !94,114.5 96.5,127 !99,141 95,152 91,167 !84.5,189 76,181 "
             "69,170 65,156 62,138", True),
    ("triceps", "!42,121 36.5,130 34,143 34.5,153 !38,159 43,153 46,143 46.5,130 !45,120", True),
    ("triceps", "!48,117.5 49,131 48,144 !46,155 50,159 54.5,153 58,142 60,130 !57.5,115.5 53,114", True),
    ("forearms", "!36,159 30.5,165 27,175 24.5,190 23.5,204 !25.5,216 !31,216 33,203 37,189 41,176 42,167 !40.5,161", True),
    ("forearms", "!44,163 49,164.5 !56,158 54.5,170 50.5,182 45.5,195 42,207 !40,217 !33.5,216.5 35.5,204 39.5,190 43,176", True),
    ("obliques", "!64,163 71,176 78,184.5 !85,192 !86,202 77,198 !64,195 67.5,180", True),
    ("lowerBack", "!99.3,144 96,151 92.5,167 !86,190 87.5,200 !92,208 !99.3,212", True),
    ("glutes", "!64,197.5 74,201 !89,209.5 80,212 69,217 !57,227 59,212", True),
    ("glutes", "!57,230 68,219.5 81,214 91,212.5 !99.3,218 99.4,236 !99,249 91,256 80,258 68,254.5 !57,243", True),
    ("hamstrings", "!57,252 66,258 !77,260 78.5,274 77,288 72,300 !68,307 63,298 59,284 55.5,268", True),
    ("hamstrings", "!79.5,261 !92,259 93,272 90.5,288 !86.5,307 82,300 79,288 80,275", True),
    ("adductors", "!95,258 !99.5,252 98.5,268 95.5,282 !91,295 93.5,276", True),
    ("calves", "!69,311 61,319 56.5,334 58,348 64,358 !71,357 76,348 77.2,334 76,320 !73.5,312", True),
    ("calves", "!82,311.5 79,322 78.2,338 !80,355 85.5,361 91,352 95,338 93.5,323 !88,312", True),
    ("calves", "!63,359 72,360.5 78,357.5 83,363 !89,360 86,369 83.5,378 !73,378 69,369", True),
]
BACK_LINES = [
    ("!27,240 !26.2,249", True),                        # fingers
    ("!30.8,240.5 !31,250", True),
    ("!34.5,238 !35,246.5", True),
    ("!73.5,380 !74,391", True),                        # heel cord
    ("!82.5,380 !82,391", True),
    ("!70,309 78,305 !85,309", True),                   # back of the knee
]


def points(text):
    """[(x, y, corner)] from "x,y !x,y ..."."""
    out = []
    for token in text.split():
        corner = token.startswith("!")
        x, y = token.lstrip("!").split(",")
        out.append((float(x), float(y), corner))
    return out


def fmt(value):
    return f"{round(value, 1):g}"


def spline(pts, closed=True):
    """A Catmull-Rom curve through the points as cubic Beziers; corners get no tangent."""
    n = len(pts)

    def tangent(i):
        if pts[i][2]:
            return (0.0, 0.0)
        if closed:
            a, b = pts[(i - 1) % n], pts[(i + 1) % n]
        else:
            a, b = pts[max(i - 1, 0)], pts[min(i + 1, n - 1)]
        return ((b[0] - a[0]) / 6, (b[1] - a[1]) / 6)

    d = [f"M{fmt(pts[0][0])},{fmt(pts[0][1])}"]
    for i in range(n if closed else n - 1):
        p, q = pts[i], pts[(i + 1) % n]
        tp, tq = tangent(i), tangent((i + 1) % n)
        d.append(f"C{fmt(p[0] + tp[0])},{fmt(p[1] + tp[1])} {fmt(q[0] - tq[0])},{fmt(q[1] - tq[1])} {fmt(q[0])},{fmt(q[1])}")
    if closed:
        d.append("Z")
    return " ".join(d)


def rounded(pts, radius=2.6):
    """A polygon with rounded corners, for the blocks of the abs."""
    n = len(pts)

    def toward(a, b, distance):
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = (dx * dx + dy * dy) ** 0.5
        t = min(distance / length, 0.5)
        return (a[0] + dx * t, a[1] + dy * t)

    d = []
    for i in range(n):
        corner, before, after = pts[i], pts[i - 1], pts[(i + 1) % n]
        start, end = toward(corner, before, radius), toward(corner, after, radius)
        d.append(f"{'M' if i == 0 else 'L'}{fmt(start[0])},{fmt(start[1])}")
        c1 = (start[0] + (corner[0] - start[0]) * 0.6, start[1] + (corner[1] - start[1]) * 0.6)
        c2 = (end[0] + (corner[0] - end[0]) * 0.6, end[1] + (corner[1] - end[1]) * 0.6)
        d.append(f"C{fmt(c1[0])},{fmt(c1[1])} {fmt(c2[0])},{fmt(c2[1])} {fmt(end[0])},{fmt(end[1])}")
    d.append("Z")
    return " ".join(d)


def flip(pts):
    return [(W - x, y, corner) for x, y, corner in reversed(pts)]


def shape(text, mirrored=False, closed=True):
    is_rounded = text.startswith("R ")
    pts = points(text[2:] if is_rounded else text)
    if mirrored:
        pts = flip(pts)
    return rounded(pts) if is_rounded else spline(pts, closed)


def outline():
    half = points(OUTLINE)
    # The centre-line points belong to both halves, so the mirrored half skips them.
    return spline(half + [p for p in flip(half) if p[0] != W / 2])


def expand(shapes):
    out = []
    for muscle, text, mirrored, *rest in shapes:
        detail = bool(rest and rest[0])
        out.append((muscle, shape(text), detail))
        if mirrored:
            out.append((muscle, shape(text, mirrored=True), detail))
    return out


def lines(shapes):
    out = []
    for text, mirrored in shapes:
        out.append(shape(text, closed=False))
        if mirrored:
            out.append(shape(text, mirrored=True, closed=False))
    return out


def js():
    """The same shapes for the README mockups: [muscle, path, detail]."""
    data = {
        "outline": outline(),
        "front": [[m, p, d] for m, p, d in expand(FRONT)],
        "back": [[m, p, d] for m, p, d in expand(BACK)],
        "frontLines": lines(FRONT_LINES),
        "backLines": lines(BACK_LINES),
    }
    return ("// Generated by scripts/anatomy.py from the same shapes as AnatomyShapes.swift (200 x 400).\n"
            f"const ANATOMY = {json.dumps(data)};\n")


def swift():
    def regions(shapes):
        rows = []
        for muscle, path, detail in expand(shapes):
            name = f".{muscle}" if muscle else "nil"
            rows.append(f'        (muscle: {name}, path: "{path}", detail: {"true" if detail else "false"}),')
        return "\n".join(rows)

    def strings(paths):
        return "\n".join(f'        "{path}",' for path in paths)

    return f'''// Generated by scripts/anatomy.py. Edit the generator, not this file.

/// The body outline, muscle regions and contour lines for the front and back figures, in a
/// 200 × 400 coordinate space.
enum AnatomyShapes {{
    static let width = 200.0
    static let height = 400.0

    /// The silhouette, the same from the front and the back. Muscles are clipped to it.
    static let outline = "{outline()}"

    static let front: [(muscle: Muscle?, path: String, detail: Bool)] = [
{regions(FRONT)}
    ]

    static let back: [(muscle: Muscle?, path: String, detail: Bool)] = [
{regions(BACK)}
    ]

    /// Open lines drawn over the skin: collarbones, kneecaps, hip creases.
    static let frontLines = [
{strings(lines(FRONT_LINES))}
    ]

    /// The spine and the backs of the knees.
    static let backLines = [
{strings(lines(BACK_LINES))}
    ]
}}
'''


if __name__ == "__main__":
    sys.stdout.write(js() if sys.argv[1] == "js" else swift())
