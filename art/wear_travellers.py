"""Build the traveller GLBs and append their tiles to the wardrobe atlas.

    python -B art/wear_travellers.py

Metres, Y up, front -Z. Neck pieces are centred at the collar and packs use the
same origin. Head pieces use the middle of the hood opening as their origin.
"""

from math import cos, pi, sin
from pathlib import Path

import numpy as np
from PIL import Image

from wear_custom import Piece, plain
from wear_geometry import to_linear, write


def color(hex_color):
    return tuple(bytes.fromhex(hex_color)[i] / 255 for i in range(3))


# Ear openings of the crowns, one per eared animal: how far the opening reaches along eight
# directions in (arc from the lower edge, z), metres of the hat file. Measured where each animal's
# ears cross the uncut crown at its fit in wear_fit.gd, plus 1.5 cm. Measure again if a fit moves.
EARS = {
    'hat_forest_hood': {
        'cat': (0.543, 0.391, 0.097, -0.108, -0.178, -0.124, 0.09, 0.389),
        'fox': (0.547, 0.416, 0.12, -0.107, -0.193, -0.139, 0.086, 0.391),
        'rabbit': (0.577, 0.418, 0.06, -0.262, -0.387, -0.268, 0.055, 0.413),
        'raccoon': (0.503, 0.38, 0.087, -0.182, -0.295, -0.201, 0.058, 0.36),
    },
    'hat_rune_hood': {
        'cat': (0.514, 0.37, 0.099, -0.107, -0.182, -0.119, 0.089, 0.379),
        'fox': (0.533, 0.376, 0.09, -0.117, -0.191, -0.113, 0.116, 0.41),
        'rabbit': (0.579, 0.416, 0.054, -0.243, -0.354, -0.236, 0.073, 0.426),
        'raccoon': (0.492, 0.356, 0.066, -0.178, -0.268, -0.166, 0.094, 0.374),
    },
    'hat_work_helmet': {
        'cat': (0.51, 0.347, 0.071, -0.021, -0.033, -0.016, 0.111, 0.383),
        'fox': (0.507, 0.36, 0.078, -0.02, -0.042, -0.03, 0.106, 0.378),
        'rabbit': (0.554, 0.384, 0.045, -0.206, -0.282, -0.184, 0.081, 0.409),
        'raccoon': (0.45, 0.326, 0.073, -0.084, -0.129, -0.089, 0.084, 0.332),
    },
}
ARC = .0073  # metres of crown per degree of arch
DIRS = [(cos(i * pi / 4), sin(i * pi / 4)) for i in range(8)]


def clip(polygon, side):
    """The part of a convex polygon where `side` is not negative."""
    out = []
    for i, a in enumerate(polygon):
        b = polygon[(i + 1) % len(polygon)]
        da, db = side(a), side(b)
        if da >= 0:
            out.append(a)
        if da * db < 0:
            out.append(a + (b - a) * (da / (da - db)))
    return out if len(out) > 2 else []


def opening(hole):
    """The opening as a convex polygon in (arc, z)."""
    polygon = [np.array(p, float) for p in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for (x, y), reach in zip(DIRS, hole):
        polygon = clip(polygon, lambda p: reach - p[0] * x - p[1] * y)
    return polygon


def around(low, high, front, back, hole):
    """Simple polygons covering a cell without the opening, and the opening's edges inside it."""
    inside = clip(clip(opening(hole), lambda p: p[0] - low), lambda p: high - p[0])
    corner = lambda s, z: np.array((s, z))
    if not inside or max(p[0] for p in inside) - min(p[0] for p in inside) < 1e-6:
        return [[corner(low, front), corner(high, front), corner(high, back), corner(low, back)]], []
    left, right = min(p[0] for p in inside), max(p[0] for p in inside)
    at_low, at_high = left - low < 1e-6, high - right < 1e-6
    if not at_low and not at_high:
        middle = (left + right) / 2
        first, second = around(low, middle, front, back, hole), around(middle, high, front, back, hole)
        return first[0] + second[0], first[1] + second[1]
    # Walk the opening counter-clockwise from its lowest-arc, lowest-z corner.
    count = len(inside)
    start = min(range(count), key=lambda i: (round(inside[i][0], 6), inside[i][1]))
    ring = [inside[(start + i) % count] for i in range(count)]
    end = min(range(count), key=lambda i: (-round(ring[i][0], 6), ring[i][1]))
    under = ring[:end + 1]
    over = ring[end:] + ring[:1]
    while len(over) > 1 and abs(over[-1][0] - over[-2][0]) < 1e-6:
        over.pop()
    while len(over) > 1 and abs(over[0][0] - over[1][0]) < 1e-6:
        over.pop(0)
    # `under` runs low to high arc, `over` high to low.
    edges = [(a, b) for a, b in zip(ring, ring[1:] + ring[:1])
             if not (abs(a[0] - b[0]) < 1e-6 and (abs(a[0] - low) < 1e-6 or abs(a[0] - high) < 1e-6))]
    f0, f1, b1, b0 = corner(low, front), corner(high, front), corner(high, back), corner(low, back)
    if at_low and at_high:
        return [[f0, f1] + under[::-1], over[::-1] + [b1, b0]], edges
    if at_high:
        return [[f0, f1] + under[::-1] + over[::-1] + [b1, b0]], edges
    return [[f0, f1, b1, b0] + over[::-1] + under[::-1]], edges


def triangles(polygon):
    """Ear clipping of a simple counter-clockwise polygon."""
    def area(a, b, c):
        return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])

    points = []
    for p in polygon:
        if not points or not np.allclose(points[-1], p, atol=1e-7):
            points.append(p)
    if np.allclose(points[0], points[-1], atol=1e-7):
        points.pop()
    while len(points) > 2:
        count = len(points)
        for i in range(count):
            a, b, c = points[i - 1], points[i], points[(i + 1) % count]
            if area(a, b, c) <= 1e-10:
                continue
            others = [p for p in points if not any(np.allclose(p, q, atol=1e-7) for q in (a, b, c))]
            if any(area(a, b, p) >= -1e-10 and area(b, c, p) >= -1e-10 and area(c, a, p) >= -1e-10
                   for p in others):
                continue
            yield a, b, c
            points.pop(i)
            break
        else:
            # Only straight runs are left.
            flat = next((i for i in range(count)
                         if abs(area(points[i - 1], points[i], points[(i + 1) % count])) <= 1e-10), None)
            if flat is None:
                raise ValueError(f'cannot triangulate {points}')
            points.pop(flat)


def arch(piece, hole, sections, cloth, hem, band=None):
    """Hollow crown; with `hole` it has one snug opening for each ear."""
    degrees = [0, 24, 48, 80, 100, 132, 156, 180]

    def point(z, width, base, peak, shift, profile, degree):
        a = np.deg2rad(degree)
        rise = np.sign(sin(a)) * abs(sin(a)) ** profile
        return np.array((shift + width * cos(a), base + peak * rise, z))

    def inward(p, degree):
        a = np.deg2rad(degree)
        return p + np.array((-0.013 * cos(a), -0.014 * sin(a), 0))

    rings = [[point(*section, d) for d in degrees] for section in sections]
    inner = [[inward(p, d) for p, d in zip(ring, degrees)] for ring in rings]
    boundaries = set()
    for row in range(len(rings) - 1):
        for i in range(len(degrees) - 1):
            keys = [(row, i), (row, i + 1), (row + 1, i + 1), (row + 1, i)]
            angle = np.deg2rad((degrees[i] + degrees[i + 1]) / 2)
            out = np.array((cos(angle), sin(angle), 0.0))
            fabric = band if band and (i == 3 or row == 0) else cloth
            if hole is not None and row == 2 and i != 3:
                corners = [rings[r][j] for r, j in keys], [inner[r][j] for r, j in keys]
                cut(piece, hole, corners, degrees[i], degrees[i + 1], sections[row][0], sections[row + 1][0],
                    fabric, hem, out)
            else:
                piece.quad(*(rings[r][j] for r, j in keys), fabric, out)
                piece.quad(*(inner[r][j] for r, j in keys), hem, -out)
            for a, b in zip(keys, keys[1:] + keys[:1]):
                if (b, a) in boundaries:
                    boundaries.remove((b, a))
                else:
                    boundaries.add((a, b))
    for (r, i), (s, j) in sorted(boundaries):
        a, b = rings[r][i], rings[s][j]
        c, d = inner[s][j], inner[r][i]
        piece.quad(a, b, c, d, hem, np.cross(b - a, d - a))
    # The last arc tapers to a soft fold behind the head.
    z, _, base, _, shift, _ = sections[-1]
    tips = ((shift, base + .025, z + .025), (shift, base + .025, z + .009))
    for loop, tip, direction in ((rings[-1], tips[0], 1), (inner[-1], tips[1], -1)):
        for a, b in zip(loop, loop[1:]):
            piece.tri(a, b, tip, cloth if direction == 1 else hem, (0, 0, direction))


def cut(piece, hole, corners, from_degree, to_degree, front, back, fabric, hem, out):
    """One quad of the crown with the opening taken out of it, and the opening's rim."""
    mirrored = from_degree >= 90
    low, high = sorted(((180 - d if mirrored else d) * ARC for d in (from_degree, to_degree)))

    def at(p, quad):
        degree = 180 - p[0] / ARC if mirrored else p[0] / ARC
        u = (degree - from_degree) / (to_degree - from_degree)
        t = (p[1] - front) / (back - front)
        a, b, c, d = quad
        return (a * (1 - u) + b * u) * (1 - t) + (d * (1 - u) + c * u) * t

    parts, edges = around(low, high, front, back, hole)
    for part in parts:
        for face in triangles(part):
            for quad, tint, way in ((corners[0], fabric, out), (corners[1], hem, -out)):
                piece.tri(*(at(p, quad) for p in face), tint, way)
    centre = np.array(((-hole[4] + hole[0]) / 2, (-hole[6] + hole[2]) / 2))
    for a, b in edges:
        face = [at(a, corners[0]), at(b, corners[0]), at(b, corners[1]), at(a, corners[1])]
        piece.quad(*face, hem, at(centre, corners[0]) - (face[0] + face[1]) / 2)


def blade(piece, outline, ridge, color_one, color_two):
    centre = np.mean(outline, axis=0)
    bump = centre + np.array(ridge)
    for i, a in enumerate(outline):
        b = outline[(i + 1) % len(outline)]
        piece.tri(a, b, bump, color_one if i < len(outline) / 2 else color_two, ridge)
        piece.tri(a, b, centre - np.array(ridge) * .23, color_two, -np.array(ridge))


def forest_hood(piece, hole):
    arch(piece, hole, [(-.40, .35, .105, .205, 0, .72), (-.33, .415, .035, .315, 0, .76),
                 (-.15, .46, -.055, .423, 0, .86), (.19, .44, -.14, .479, 0, .85),
                 (.36, .355, -.165, .421, 0, .9), (.425, .17, -.135, .235, 0, .95)],
         color('789d40'), color('3a5027'), color('99b955'))
    feather = [(.244, .233, -.345), (.267, .408, -.345), (.411, .553, -.338),
               (.405, .428, -.359), (.350, .327, -.365)]
    blade(piece, feather, (0, 0, -.023), color('f2d693'), color('cf884b'))
    piece.tri((.325, .421, -.356), (.412, .558, -.34), (.405, .428, -.369),
              color('d8663f'), (0, 0, -1))


def hard_hat(piece, hole):
    arch(piece, hole, [(-.428, .31, .061, .045, 0, .75), (-.35, .394, .082, .084, 0, .77),
                 (-.145, .381, .04, .288, 0, .67), (.18, .369, .022, .298, 0, .69),
                 (.313, .31, .005, .239, 0, .75), (.365, .18, .009, .138, 0, .9)],
         color('f6c333'), color('a87520'), color('ffdd68'))
    visor = [(-.341, .077, -.352), (-.259, .066, -.448), (-.11, .064, -.485),
             (.11, .064, -.485), (.259, .066, -.448), (.341, .077, -.352), (.0, .09, -.359)]
    blade(piece, visor, (0, .021, 0), color('f8c52e'), color('dd9a1c'))


def rune_hood(piece, hole):
    arch(piece, hole, [(-.405, .345, .106, .185, 0, .74), (-.335, .409, .027, .302, 0, .75),
                 (-.15, .455, -.052, .417, 0, .84), (.19, .43, -.135, .645, .025, 1.9),
                 (.33, .358, -.145, .727, .055, 3.6), (.45, .225, -.11, .64, .095, 5.5)],
         color('298d93'), color('164f5d'), color('60c4b6'))


def collar(piece, upper, lower, palette, dip=0.0):
    def loop(rx, rz, y):
        return [np.array((rx * sin(a), y - dip * max(cos(a), 0), -rz * cos(a)))
                for a in np.arange(12) * pi / 6]

    a, b = loop(*upper), loop(*lower)
    inset = np.array((.91, 1.0, .91))
    inner_a, inner_b = [v * inset for v in a], [v * inset for v in b]
    piece.strip(a, b, palette, inside=(0, -.04, 0))
    for i in range(len(a)):
        j = (i + 1) % len(a)
        dark = tuple(c * .75 for c in palette(i))
        piece.quad(a[i], a[j], inner_a[j], inner_a[i], dark, (0, 1, 0))
        piece.quad(b[i], b[j], inner_b[j], inner_b[i], dark, (0, -1, 0))
        piece.quad(inner_a[i], inner_a[j], inner_b[j], inner_b[i], dark,
                   -(inner_a[i] + inner_a[j]) * np.array((1, 0, 1)))


def trail_wrap(piece):
    rust, fold = color('b95035'), color('85341f')
    collar(piece, (.228, .226, .022), (.249, .256, -.061), plain(rust), .018)
    blade(piece, [(-.10, -.032, -.233), (.158, -.027, -.205), (.116, -.156, -.269),
                  (.032, -.207, -.276), (-.069, -.101, -.268)], (0, 0, -.021), rust, fold)
    blade(piece, [(-.028, -.032, -.251), (.028, -.054, -.271), (-.029, -.106, -.285),
                  (-.077, -.076, -.274)], (0, 0, -.021), color('f4b758'), color('d28236'))


def survey_tie(piece):
    teal, seam = color('257f79'), color('194d59')
    collar(piece, (.226, .224, -.004), (.241, .247, -.048), plain(teal), .02)
    blade(piece, [(.076, -.029, -.241), (.141, -.039, -.224), (.153, -.112, -.259),
                  (.216, -.154, -.249), (.11, -.142, -.276)], (0, 0, -.016), teal, seam)
    blade(piece, [(.122, -.049, -.256), (.082, -.105, -.286), (.015, -.173, -.262),
                  (.037, -.08, -.273)], (0, 0, -.018), color('43ad98'), teal)
    block(piece, (.108, -.059, -.259), (.069, .061, .047), color('43ad98'), teal)


def signal_collar(piece):
    orange, silver = color('f27721'), color('ffefd2')
    collar(piece, (.224, .215, .023), (.256, .25, -.081),
           lambda i: silver if i in (1, 5, 6, 10) else orange, .014)


def ridge_collar(piece):
    blue, seam = color('4f6bb2'), color('2e4483')
    collar(piece, (.222, .216, .011), (.255, .257, -.078),
           lambda i: seam if i in (0, 11, 5, 6) else blue, .041)
    blade(piece, [(-.15, -.07, -.22), (0, -.083, -.258), (.15, -.07, -.22),
                  (.083, -.136, -.256), (0, -.17, -.271), (-.083, -.136, -.256)],
          (0, 0, -.014), blue, seam)


def star_pendant(piece):
    collar(piece, (.227, .218, .016), (.236, .233, -.022), plain(color('594470')), .03)
    centre = np.array((0, -.131, -.275))
    outline = [centre + np.array((sin(i * pi / 5) * r, cos(i * pi / 5) * r, 0))
               for i, r in enumerate([.084, .039] * 5)]
    blade(piece, outline, (0, 0, -.022), color('ffce54'), color('dd8b34'))
    block(piece, (0, -.064, -.259), (.038, .04, .025), color('ffce54'), color('bb7232'))


def block(piece, centre, size, body, face, cut=.027):
    """Box with clipped corners and a raised face on +Z."""
    x, y, z = np.asarray(size) / 2
    corner = min(cut, x * .45, y * .45, z * .65)

    def loop(dx, dy, depth):
        c = corner * .72
        return [np.array(centre) + (a, b, depth) for a, b in
                [(dx - c, dy), (-dx + c, dy), (-dx, dy - c), (-dx, -dy + c),
                 (-dx + c, -dy), (dx - c, -dy), (dx, -dy + c), (dx, dy - c)]]

    base, rim, lid = loop(x, y, -z), loop(x, y, z - corner), loop(x - corner, y - corner, z)
    piece.strip(base, rim, plain(body), inside=centre)
    piece.strip(rim, lid, plain(body), inside=centre)
    for points, tint, out in ((base, body, (0, 0, -1)), (lid, face, (0, 0, 1))):
        for i in range(1, len(points) - 1):
            piece.tri(points[0], points[i], points[i + 1], tint, out)


def panel(piece, outline, depth, tint, edge):
    outer = np.array(outline)
    inner = outer - (0, 0, depth)
    piece.strip(inner, outer, plain(edge), inside=np.mean([inner, outer], axis=(0, 1)))
    middle = np.mean(outer, axis=0)
    for i, a in enumerate(outer):
        piece.tri(a, outer[(i + 1) % len(outer)], middle, tint, (0, 0, 1))


def straps(piece, channel, tint, width=.041):
    for side in (-1, 1):
        for a, b in zip(channel, channel[1:]):
            a, b = np.array(a) * (side, 1, 1), np.array(b) * (side, 1, 1)
            across = np.array((width / 2, 0, 0))
            out = np.cross(b - a, across)
            piece.quad(a - across, b - across, b + across, a + across, tint, out)
            inset = np.array((0, -.005, .006))
            piece.quad(a - across + inset, b - across + inset, b + across + inset, a + across + inset,
                       tint, -out)


def roll(piece, start, end, radius, cloth, paper, hollow, sides=7):
    """A roll with visible layers at its ends."""
    start, end = np.array(start), np.array(end)
    axis = end - start
    axis /= np.linalg.norm(axis)
    across = np.cross(axis, (0, 0, 1))
    across /= np.linalg.norm(across)
    other = np.cross(axis, across)

    def ring(centre, r):
        return [centre + r * (cos(a) * across + sin(a) * other) for a in np.arange(sides) * 2 * pi / sides]

    piece.strip(ring(start, radius), ring(end, radius), plain(cloth), inside=(start + end) / 2)
    for centre, normal in ((start, -axis), (end, axis)):
        inside = ring(centre, radius * .53)
        piece.strip(ring(centre, radius), inside, plain(paper), out=normal)
        inset = centre - normal * radius * .28
        for i, a in enumerate(inside):
            piece.tri(a, inside[(i + 1) % len(inside)], inset, hollow, normal)


def forest_pack(piece):
    moss, olive, strap = color('586832'), color('7f873c'), color('674431')
    block(piece, (0, -.058, .376), (.418, .355, .252), moss, olive, .047)
    panel(piece, [(-.202, .1, .48), (.202, .1, .48), (.178, .007, .525),
                  (-.155, -.036, .525)], .024, color('8f9a45'), moss)
    roll(piece, (-.23, .155, .412), (.236, .177, .418), .077, color('cd9d58'),
         color('f0c789'), color('946735'))
    straps(piece, [(.118, -.17, .484), (.118, .098, .495), (.116, .231, .461), (.116, .249, .388),
                   (.14, .135, .147), (.172, .012, -.162), (.161, -.165, -.152), (.15, -.19, .269)], strap)
    for x, y, tip in ((-.165, .108, -.249), (-.103, .087, -.102), (.169, .103, .236)):
        blade(piece, [(x, y, .493), (x + .041, y - .036, .531), (tip, y - .152, .547),
                      (x - .034, y - .078, .532)], (0, 0, .021), color('9eb451'), color('728b3a'))


def satchel(piece):
    leather, honey, edge = color('9d5837'), color('c78251'), color('6c3e30')
    block(piece, (-.026, -.072, .373), (.409, .292, .23), edge, leather, .038)
    panel(piece, [(-.235, .081, .452), (.171, .075, .452), (.192, -.008, .499),
                  (-.072, -.126, .511), (-.22, -.056, .493)], .027, honey, edge)
    block(piece, (.173, -.091, .377), (.135, .196, .11), edge, leather, .018)
    block(piece, (-.057, -.105, .51), (.059, .056, .031), color('aa7336'), color('edbd69'))
    straps(piece, [(.123, .071, .421), (.13, .135, .277), (.144, .089, .066),
                   (.171, .009, -.163), (.161, -.165, -.157), (.15, -.181, .277)], edge, .037)


def tool_pack(piece):
    yolk, gold, rubber = color('e2a828'), color('ffce47'), color('5e5d58')
    block(piece, (0, -.085, .361), (.303, .293, .241), yolk, gold, .032)
    block(piece, (0, .023, .366), (.327, .116, .248), yolk, gold, .025)
    block(piece, (0, -.018, .498), (.068, .055, .032), rubber, color('a6a69a'))
    panel(piece, [(-.131, -.194, .482), (.131, -.194, .482), (.116, -.219, .457),
                  (-.116, -.219, .457)], .019, rubber, color('444644'))
    straps(piece, [(.045, .071, .405), (.045, .122, .402), (.024, .125, .324),
                   (.024, .064, .321)], rubber, .027)
    straps(piece, [(.106, .053, .391), (.139, .082, .15), (.172, .011, -.161),
                   (.16, -.155, -.155), (.122, -.173, .257)], rubber)


def ridge_pack(piece):
    pine, vine, bark = color('4b6540'), color('82914e'), color('62513d')
    block(piece, (0, -.082, .4), (.431, .37, .265), pine, color('617a47'), .041)
    block(piece, (0, .12, .398), (.453, .175, .266), pine, vine, .04)
    for side in (-1, 1):
        block(piece, (side * .209, -.113, .453), (.158, .193, .173), pine, vine, .023)
    straps(piece, [(.094, -.242, .519), (.094, .036, .543), (.094, .207, .493), (.094, .218, .361),
                   (.145, .102, .138), (.167, .003, -.166), (.15, -.175, -.157), (.15, -.201, .263)], bark)
    for side in (-1, 1):
        x = .094 * side
        panel(piece, [(x + dx, y, .553) for dx, y in
                      [(-.027, .047), (.027, .047), (.0, -.014)]],
              .01, color('efb957'), color('996638'))


def scroll_pack(piece):
    plum, brown, gold = color('744c52'), color('9d644b'), color('f1b854')
    block(piece, (-.042, -.076, .369), (.333, .323, .249), plum, brown, .03)
    panel(piece, [(-.203, .078, .45), (.104, .078, .45), (.137, -.015, .511),
                  (-.073, -.065, .521), (-.191, -.034, .511)], .021, brown, plum)
    block(piece, (.157, -.066, .427), (.19, .287, .127), color('772f4f'), color('ac5063'), .013)
    panel(piece, [(.091, .074, .407), (.235, .074, .407), (.234, .061, .478), (.092, .061, .478)],
          .01, color('f1d398'), gold)
    for y in (-.153, .016):
        panel(piece, [(.085, y + .013, .497), (.232, y + .013, .497),
                      (.232, y - .013, .497), (.085, y - .013, .497)], .01, gold, color('ad733e'))
    for start, end, radius in (((-.126, .055, .406), (-.15, .3, .418), .051),
                               ((-.013, .051, .378), (.021, .271, .401), .043)):
        roll(piece, start, end, radius, color('d9ae6b'), color('f4dc9d'), color('a67442'), 5)
    straps(piece, [(.101, .07, .37), (.116, .08, .191), (.15, .05, -.158),
                   (.162, -.138, -.165), (.133, -.185, .26)], plum, .036)


# Stable atlas indices, in the same order as the new catalog entries.
TRAVELLERS = (
    ('hat_forest_hood', forest_hood), ('acc_trail_wrap', trail_wrap), ('acc_forest_pack', forest_pack),
    ('acc_survey_tie', survey_tie), ('acc_survey_satchel', satchel),
    ('hat_work_helmet', hard_hat), ('acc_signal_collar', signal_collar), ('acc_tool_pack', tool_pack),
    ('acc_ridge_collar', ridge_collar), ('acc_ridge_pack', ridge_pack),
    ('hat_rune_hood', rune_hood), ('acc_star_pendant', star_pendant), ('acc_scroll_pack', scroll_pack),
)


def icon(points, normals, colors, back):
    """Orthographic tile with depth-tested flat shading and supersampled edges."""
    side = 192
    toward = np.array((.39, .23, 1)) if back else np.array((.26, .19, -1))
    toward /= np.linalg.norm(toward)
    right = np.cross((0, 1, 0), toward)
    right /= np.linalg.norm(right)
    up = np.cross(toward, right)
    view = points @ np.array((right, -up, toward)).T
    low, high = view.min(axis=0), view.max(axis=0)
    view[:, :2] = (view[:, :2] - (high + low)[:2] / 2) * (side * .83 / max((high - low)[:2])) + side / 2
    depth = np.full((side, side), -np.inf)
    rgba = np.zeros((side, side, 4), dtype=np.uint8)
    light = .72 * toward + .67 * up - .23 * right
    for i in range(0, len(points), 3):
        if normals[i] @ toward <= 0:
            continue
        a, b, c = view[i:i + 3]
        left, top = np.floor(np.minimum(np.minimum(a, b), c)[:2]).astype(int)
        right_edge, bottom = np.ceil(np.maximum(np.maximum(a, b), c)[:2]).astype(int) + 1
        ys, xs = np.mgrid[top:bottom, left:right_edge] + .5
        ba, ca = b - a, c - a
        cross = ba[0] * ca[1] - ba[1] * ca[0]
        if abs(cross) < 1e-7:
            continue
        u = ((xs - a[0]) * ca[1] - (ys - a[1]) * ca[0]) / cross
        v = (ba[0] * (ys - a[1]) - ba[1] * (xs - a[0])) / cross
        z = a[2] + ba[2] * u + ca[2] * v
        target = depth[top:bottom, left:right_edge]
        visible = (u >= 0) & (v >= 0) & (u + v <= 1) & (z > target)
        target[visible] = z[visible]
        brightness = .70 + .30 * max(0, normals[i] @ light)
        rgba[top:bottom, left:right_edge][visible] = np.r_[colors[i, :3] * brightness * 255, 255].astype(np.uint8)
    return Image.fromarray(rgba).resize((96, 96), Image.Resampling.LANCZOS)


def main():
    atlas_path = Path('textures/wear_icons.png')
    with Image.open(atlas_path) as previous:
        rows = (72 + len(TRAVELLERS) + 8) // 9
        atlas = Image.new('RGBA', (96 * 9, 96 * rows))
        atlas.paste(previous.crop((0, 0, 96 * 9, 96 * 8)))
    for index, (name, build) in enumerate(TRAVELLERS, 72):
        piece = Piece()
        if name.startswith('hat_'):
            # 'Hat' is the closed crown; 'Eared_<animal>' replaces it on an animal with ears.
            build(piece, None)
            parts = {'Hat': piece}
            for animal, hole in EARS[name].items():
                parts['Eared_' + animal] = Piece()
                build(parts['Eared_' + animal], hole)
        else:
            build(piece)
            parts = {'Acc': piece}
        drawn = [np.array(getattr(piece, attr)) for attr in ('points', 'normals', 'colors')]
        counts = {node: len(part.points) // 3 for node, part in parts.items()}
        if max(counts.values()) > 350:
            raise ValueError(f'{name}: {counts} exceeds 350 triangles')
        meshes = {}
        for node, part in parts.items():
            points, normals, colors = map(np.array, (part.points, part.normals, part.colors))
            faces = np.arange(len(points)).reshape(-1, 3)
            meshes[node] = [points, normals, to_linear(colors), faces]
        write(Path('models', name + '.glb'), meshes)
        atlas.paste(icon(*drawn, name.endswith(('pack', 'satchel'))),
                    ((index % 9) * 96, (index // 9) * 96))
        print(name, counts)
    atlas.save(atlas_path)


if __name__ == '__main__':
    main()
