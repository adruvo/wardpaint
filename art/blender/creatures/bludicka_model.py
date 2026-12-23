"""The bludička (will-o'-wisp): a small cold light, 0.3 m, with torn pale ribbons that
stream behind it, and inside the light a pale face, almost not there. Read at 30 m as a
moving light with a trail. Faces +Y, origin at the bottom of the light (its centre 0.15 m
above), metres.
"""

import math

import bpy
import numpy as np

from . import textures as tex
from .motion import Chain
from .skeleton import Skeleton

GLOW = "bludicka_glow"
RIBBON = "bludicka_ribbon"
FACE = "bludicka_face"
CENTRE = (0.0, 0.0, 0.15)
CORE_RADIUS = 0.125
# Wisp #7FF2D0 in linear light.
WISP = (0.212, 0.888, 0.630)
RIBBON_TINT = (0.36, 0.92, 0.72)
# ribbon -> (azimuth round the back axis in degrees, bone lengths)
RIBBONS = (
    (90.0, (0.15, 0.15, 0.14, 0.13)),
    (162.0, (0.12, 0.12, 0.11, 0.1)),
    (234.0, (0.16, 0.15, 0.15, 0.14)),
    (306.0, (0.13, 0.13, 0.12, 0.11)),
    (18.0, (0.11, 0.1, 0.1, 0.09)),
)


def ribbon_bones(index):
    return [f"ribbon_{index + 1}_{k + 1}" for k in range(len(RIBBONS[index][1]))]


def ribbon_out(azimuth):
    """Unit vector across the back axis at an azimuth: 0 = right (+X), 90 = up (+Z)."""
    a = math.radians(azimuth)
    return math.cos(a), math.sin(a)


def ribbon_points(index):
    """Joint positions of a ribbon chain: from the back of the light, trailing back and a
    little down, flaring outward as it goes."""
    azimuth, lengths = RIBBONS[index]
    x, z = ribbon_out(azimuth)
    cx, cy, cz = CENTRE
    point = (cx + x * 0.075, cy - 0.085, cz + z * 0.075)
    points = [point]
    for k, length in enumerate(lengths):
        spread = 0.1 + 0.035 * k
        d = np.array((x * spread, -1.0, z * spread - 0.04 - 0.02 * k))
        d /= np.linalg.norm(d)
        point = tuple(np.array(point) + d * length)
        points.append(point)
    return points


def build_skeleton():
    s = Skeleton()
    s.add("root", None, (0, 0, 0), (0, 0.1, 0))
    s.add("chest", "root", CENTRE, (0.0, 0.0, 0.27))
    s.add("head", "chest", CENTRE, (0.0, 0.1, 0.15))
    for index in range(len(RIBBONS)):
        points = ribbon_points(index)
        names = ribbon_bones(index)
        for k, name in enumerate(names):
            s.add(name, "chest" if k == 0 else names[k - 1], points[k], points[k + 1])
    return s


def chains():
    bones = [name for index in range(len(RIBBONS)) for name in ribbon_bones(index)]
    return [Chain(bones, stiffness=95.0, damping=5.0, gravity=0.05, limit=32.0, air=0.9)]


def materials(scene):
    scene.material(GLOW, roughness=0.4, base=WISP, emission=WISP, strength=3.2)
    scene.material(RIBBON, scene.image("bludicka_ribbon", ribbon_picture(31)), roughness=0.6, base=RIBBON_TINT,
                   emission=RIBBON_TINT, strength=1.7, double_sided=True, alpha_clip=True)
    face_material(scene.image("bludicka_face", face_picture(32)))


def face_material(picture):
    """Pale skin whose faint light comes from its own picture, so the eye and mouth hollows
    stay dark instead of glowing with the rest (glTF emissive texture)."""
    made = bpy.data.materials.new(FACE)
    made.use_nodes = True
    nodes = made.node_tree.nodes
    links = made.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.8
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = picture
    links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    links.new(texture.outputs["Color"], shader.inputs["Emission Color"])
    shader.inputs["Emission Strength"].default_value = 3.2
    return made


def ribbon_picture(seed):
    """128 x 256 ribbon cloth: pale gauze with faint threads; alpha torn at the edges and
    eaten away towards the tip (v = 1 at the top row is the root, 0 the tip)."""
    rng = np.random.default_rng(seed)
    height, width = 256, 128
    along = (1.0 - np.arange(height) / height)[:, None].repeat(width, axis=1)
    across = (np.arange(width) / width)[None, :].repeat(height, axis=0)
    threads = 0.85 + 0.15 * np.sin(across * np.pi * 26.0) ** 2
    grain = tex.noise(rng, height, width, 24, 8)
    rgb = tex.mix(tex.colour("#9FD9C8"), tex.colour("#F2FFF9"), along * 0.6 + grain * 0.4) * threads[..., None]
    edge = np.minimum(across, 1.0 - across) * 2.0
    tear = tex.noise(rng, height, width, 40, 6)
    keep = edge + 0.35 * tear - 0.25 * (1.0 - along) ** 1.5 * (1.0 + tear)
    holes = tex.noise(rng, height, width, 20, 10)
    alpha = ((keep > 0.18) & ~((holes > 0.72) & (along < 0.55))).astype(float)
    return np.concatenate([np.clip(rgb, 0.0, 1.0), alpha[..., None]], axis=-1)


def face_mask(u, v):
    """0..1 depth of the hollows of the face at face coordinates u (-1 left .. 1 right)
    and v (-1 chin .. 1 brow): two long sunken eyes and an open, drawn-down mouth."""
    eyes = np.zeros_like(u)
    for side in (-1.0, 1.0):
        du = (u - 0.36 * side) / 0.27
        dv = (v - 0.2 + 0.35 * (np.abs(u) - 0.36)) / 0.2
        eyes = np.maximum(eyes, np.clip(1.0 - (du * du + dv * dv), 0.0, 1.0))
    mu = u / 0.19
    mv = (v + 0.42) / 0.27
    mouth = np.clip(1.0 - (mu * mu + mv * mv * (1.0 + 0.6 * mu * mu)), 0.0, 1.0)
    return np.clip(np.maximum(eyes, mouth) * 1.6, 0.0, 1.0)


def face_picture(seed):
    """128 x 128: at the rim exactly the light's own colour (so the cap melts into the glow),
    towards the middle a paler, dimmer ghost of a face, dark in the hollows."""
    rng = np.random.default_rng(seed)
    size = 128
    v, u = np.mgrid[0:size, 0:size]
    u = u / (size - 1) * 2.0 - 1.0
    v = 1.0 - v / (size - 1) * 2.0
    hollow = face_mask(u, v)
    mottle = tex.noise(rng, size, size, 6, 6)
    rim = np.clip((np.maximum(np.abs(u), np.abs(v)) - 0.55) / 0.4, 0.0, 1.0) ** 1.5
    skin = tex.mix(tex.colour("#4F9A86"), tex.colour("#8CCDBA"), mottle)
    skin = tex.mix(skin, tex.colour("#7FF2D0"), rim)
    rgb = tex.mix(skin, tex.colour("#082019"), hollow ** 0.8 * (1.0 - rim))
    return tex.rgba(rgb)
