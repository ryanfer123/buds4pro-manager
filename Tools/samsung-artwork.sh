#!/bin/bash
# Optional local cache of Samsung's product gallery. No network access at app launch.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
stage=$(mktemp -d "$PWD/.build/gallery.XXXXXXXX")
base=https://images.samsung.com/is/image/samsung/p6pim/us
fetch() {
  local id=$1 model=$2 color=$3 side=$4 photo=$5
  local sku="sm-r${model}nz${color}axar"
  local path="$stage/Buds-$id-$side.png"
  local url="$base/$sku/gallery/us-galaxy-buds4-r$model-$sku-$photo"
  # The US black Pro inner and case shots are opaque JPEGs.
  if [[ "$id" == 359 && "$side" != outer ]]; then
    url="https://images.samsung.com/is/image/samsung/p6pim/uk/s2602/gallery/uk-galaxy-buds4-r640-579822-sm-r640nzkaeub-$photo"
  fi
  echo "Fetching $id $side"
  curl --proto '=https' --fail --silent --show-error --retry 2 --max-time 25 \
    --max-filesize 3000000 "$url?wid=600&hei=450&fmt=png-alpha" -o "$path"
  sips -g format "$path" | grep -q 'format: png'
}
gallery() {
  fetch "$1" "$2" "$3" outer "$4"
  fetch "$1" "$2" "$3" inner "$5"
  fetch "$1" "$2" "$3" case "$6"
  fetch "$1" "$2" "$3" open "$7"
  fetch "$1" "$2" "$3" empty "$8"
}
gallery 355 540 k 555318007 555318009 555318013 555318018 555318027
gallery 356 540 w 555317980_10160096941646 555317984 555317988 555317993 555318001
gallery 359 640 k 555180147 551034351 551034353 551034355 551034358
gallery 360 640 w 555317935 555317937 555317941 555317945 555317951
gallery 361 640 d 555317955 555317957 555317963 555317967 555317973
mkdir -p .build/samsung-artwork
mv "$stage"/*.png .build/samsung-artwork/
rmdir "$stage"
echo "Samsung product photos cached for the next local build."
