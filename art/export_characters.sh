#!/bin/bash
# Exports the animals, hats, wearables, beetles and the boss: art/NAME.sculta -> models/NAME.glb.
# Usage (from the project folder): bash art/export_characters.sh animal_cat hat_cap beetle ...
# Animals also give models/friend_<id>.glb, a one-piece version with fewer triangles for the caged
# friends and the villagers. Afterwards: bash tools_g.sh --headless --import
SCULTA=C:/Tools/sculta/node_modules/sculta-3d/bin/sculta.mjs
cd "$(dirname "$0")/.." || exit 1
mkdir -p build/art
work=build/art/_raw.glb
for name in "$@"; do
  node $SCULTA eval --strict --scene --out $work "art/$name.sculta" > build/art/_raw.log 2>&1 || { echo "$name failed:"; cat build/art/_raw.log; exit 1; }
  node art/bake_characters.mjs $work "models/$name.glb" || exit 1
  if [[ $name == animal_* ]]; then
    friend=friend_${name#animal_}
    # Blobs of the far friend: fewer for these two keeps them as cheap as the others.
    case $name in animal_chick) far=10;; animal_frog) far=8;; *) far=12;; esac
    sed 's/^Q = .*/Q = 0.42/' "art/$name.sculta" > build/art/_friend.sculta
    node $SCULTA eval --strict --scene --out $work build/art/_friend.sculta > build/art/_raw.log 2>&1 || { echo "$friend failed:"; cat build/art/_raw.log; exit 1; }
    node art/bake_characters.mjs $work "models/$friend.glb" --one Near --far "$far" || exit 1
  fi
done
rm -f $work build/art/_friend.sculta build/art/_raw.log
