"""Enable the simulator tour in a check build's project copy."""

import argparse
from pathlib import Path
import re
import sys


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", required=True)
    parser.add_argument("--tour", choices=("true", "false"), required=True)
    # Wall seconds on the title: longer than the workflow needs for its title picture.
    parser.add_argument("--title-seconds", type=int, default=360)
    args = parser.parse_args()
    enabled = args.tour == "true"
    if enabled and args.mode != "check":
        sys.exit("Tour requires check mode")

    project = Path("project.godot")
    source = project.read_bytes().decode("utf-8")
    section = re.search(r"(?m)^\[pofuduk\][ \t]*\r?$", source)
    if section:
        body = source[section.end():].split("\n[", 1)[0]
        if re.search(r"(?m)^\s*tour(_title_s|_view_s)?\s*=", body):
            sys.exit("Unexpected existing tour setting")
    if not enabled:
        return

    newline = "\r\n" if "\r\n" in source else "\n"
    setting = ("tour=true" + newline + "tour_title_s=%d" % args.title_seconds
               # A screenshot of a slow simulator takes up to half a minute.
               + newline + "tour_view_s=60")
    if section:
        pos = section.end() - int(section.group().endswith("\r"))
        source = source[:pos] + newline + setting + source[pos:]
    else:
        source += newline + "[pofuduk]" + newline + setting + newline
    # Game and Ads can write before the first scene is ready.
    game = re.search(r'(?m)^Game="\*res://scripts/game.gd"\r?$', source)
    if game:
        bootstrap = 'TourSave="*res://scripts/tour.gd"' + newline
        source = source[:game.start()] + bootstrap + source[game.start():]
    project.write_bytes(source.encode("utf-8"))


if __name__ == "__main__":
    main()
