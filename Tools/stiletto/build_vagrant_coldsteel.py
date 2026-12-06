"""Build Vagrant's Cold Steel Knife from CSO's female default v_knife_w.

python Tools/stiletto/build_vagrant_coldsteel.py KNIFE.mdl HEGRENADE.mdl --textures TEXTURE_FOLDER

Embeds its external hand texture, preserves all eight original clips and
appends the primary grenade throw and a steady ready idle. Use the original
framing by default; --lower optionally lowers all poses together.
"""
import argparse
from pathlib import Path

from import_vagrant_viewmodel import ROOT, import_model
from add_vagrant_throw import add_throw, lower_viewmodel


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("knife", type=Path)
    parser.add_argument("grenade", type=Path)
    parser.add_argument("--textures", type=Path)
    parser.add_argument("--lower", type=float, default=0.)
    parser.add_argument("--output", type=Path, default=ROOT / "base/models/v_coldsteel.mdl")
    args = parser.parse_args()
    data = import_model(args.knife, args.textures or args.knife.parent / "texture")
    data = add_throw(data, args.grenade.read_bytes(), knife_hand="right", blade_bone="Woman_knife01")
    if args.lower:
        data = lower_viewmodel(data, args.lower)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(data)
    print("Created %s (%s bytes)" % (args.output, len(data)))


if __name__ == "__main__":
    main()
