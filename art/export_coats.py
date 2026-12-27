"""Rebuild the six colour coats from the original animal sources."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent.parent
SCULTA = Path("C:/Tools/sculta/node_modules/sculta-3d/bin/sculta.mjs")
PALETTES = {
    "chick": {"(1.0, 0.84, 0.16)": "(1.0, 0.68, 0.49)", "(1.0, 0.93, 0.72)": "(1.0, 0.91, 0.76)"},
    "cat": {"(1.0, 0.57, 0.22)": "(0.22, 0.22, 0.39)", "(0.72, 0.28, 0.075)": "(0.38, 0.37, 0.61)",
            "(1.0, 0.94, 0.82)": "(0.44, 0.43, 0.65)", "(1.0, 0.66, 0.62)": "(0.81, 0.44, 0.54)"},
    "rabbit": {"(0.99, 0.96, 0.985)": "(0.99, 0.59, 0.72)", "(1.0, 0.65, 0.74)": "(1.0, 0.81, 0.85)",
               "(1.0, 0.66, 0.70)": "(0.91, 0.37, 0.50)", "(1.0, 0.72, 0.76)": "(1.0, 0.74, 0.82)"},
    "frog": {"(0.48, 0.82, 0.16)": "(0.40, 0.66, 0.96)", "(0.28, 0.62, 0.18)": "(0.28, 0.50, 0.82)",
             "(0.42, 0.74, 0.20)": "(0.34, 0.60, 0.93)", "(1.0, 0.62, 0.42)": "(0.68, 0.84, 0.99)",
             "(0.22, 0.30, 0.10)": "(0.16, 0.24, 0.41)", "(0.22, 0.42, 0.12)": "(0.18, 0.29, 0.50)"},
    "fox": {"(1.0, 0.47, 0.13)": "(0.95, 0.95, 0.99)", "(1.0, 0.91, 0.78)": "(1.0, 0.97, 0.91)",
            "(0.33, 0.17, 0.14)": "(0.60, 0.73, 0.86)"},
    "penguin": {"(0.23, 0.29, 0.64)": "(0.46, 0.46, 0.54)", "(1.0, 0.68, 0.70)": "(1.0, 0.68, 0.58)"},
}


def recolour(animal, source):
    for colour, new_colour in PALETTES[animal].items():
        if colour not in source:
            raise ValueError(f"Missing {animal} colour {colour}")
        source = source.replace(colour, new_colour)
    if animal == "cat":
        source = source.replace(
            'mat("ink", color=_ink) | smooth(60)',
            'mat("gold", color=(1.0, 0.82, 0.22)) | smooth(60)',
        )
        source += (
            '\ndef night_pupil(s) = spot(0.235, 0, 0, 0.68, 1.12, 0.19, 0.233, 8)'
            ' | put(s * 0.2, 0.309, _hz - 0.01, s * 23, 8) | mat("ink", color=_ink) | smooth(45)\n'
            'Head_pupils = night_pupil(1) | add(night_pupil(-1))\n'
        )
    return source


def main():
    work = ROOT / "build" / "art"
    work.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=work) as folder:
        scratch = Path(folder)
        for animal in PALETTES:
            source = ROOT / "art" / f"animal_{animal}.sculta"
            temporary_source = scratch / source.name
            temporary_source.write_text(recolour(animal, source.read_text(encoding="utf-8")), encoding="utf-8")
            raw = scratch / "raw.glb"
            subprocess.run(["node", SCULTA, "eval", "--strict", "--scene", "--out", raw, temporary_source],
                           cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
            subprocess.run(["node", "art/bake_characters.mjs", raw, f"models/coat_{animal}.glb", "--linear"],
                           cwd=ROOT, check=True)


if __name__ == "__main__":
    main()
