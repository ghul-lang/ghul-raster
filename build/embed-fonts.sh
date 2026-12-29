#!/bin/bash

# Writes the outlines in fonts/ into ghūl source files, compressed and in
# base64. Run it when one of the .outlines files changes.
#
#   build/embed-fonts.sh           writes src/sans-font-data.ghul and
#                                  src/mono-font-data.ghul
#   build/embed-fonts.sh --make    makes the .outlines files again first, from
#                                  Fira Sans and Fira Code, which this downloads

set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SANS=https://raw.githubusercontent.com/google/fonts/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl/firasans
CODE=https://github.com/tonsky/FiraCode/releases/download/6.2/Fira_Code_v6.2.zip
SUMS="c29556a2719bf613ef3d5e070e40d903a8965d9c081beca1375dc1e6e0f93c23  FiraSans-Regular.ttf
cbc1842cbed8c1d1146ba7c9db97d8f28c9bedfd25f41c5b0e1259ca48622328  FiraSans-Medium.ttf
a4d8e149ecdd4874a0726eb0af894488b3b31c423d6b0017c8f415ed1b795b45  FiraSans-Bold.ttf
a4204f9a8029c1c55daa5385ac95936f74abea3e232770f1fb2862a19d1dfa13  FiraSans-Italic.ttf
0949915ba8eb24d89fd93d10a7ff623f42830d7c5ffc3ecbf960e4ecad3e3e79  fira-code.zip"

if [ "${1:-}" = --make ]; then
    WORK=$(mktemp -d)
    trap 'rm -rf "${WORK:?}"' EXIT

    (cd "$ROOT/build/make-outlines" && ghul build --target native)
    TOOL="$ROOT/build/make-outlines/out/native/make-outlines"

    for weight in Regular Medium Bold Italic; do
        curl -fsSL --retry 5 -o "$WORK/FiraSans-$weight.ttf" "$SANS/FiraSans-$weight.ttf"
    done

    curl -fsSL --retry 5 -o "$WORK/fira-code.zip" "$CODE"
    (cd "$WORK" && sha256sum --check --quiet <<< "$SUMS")

    for weight in Regular Bold; do
        unzip -p "$WORK/fira-code.zip" "ttf/FiraCode-$weight.ttf" > "$WORK/FiraCode-$weight.ttf"
        "$TOOL" mono "$WORK/FiraCode-$weight.ttf" "$ROOT/fonts/fira-code-${weight,}.outlines"
    done

    "$TOOL" sans "$WORK/FiraSans-Regular.ttf" "$WORK/FiraCode-Regular.ttf" "$ROOT/fonts/fira-sans-regular.outlines"
    "$TOOL" sans "$WORK/FiraSans-Medium.ttf" "$WORK/FiraCode-Regular.ttf" "$ROOT/fonts/fira-sans-medium.outlines"
    "$TOOL" sans "$WORK/FiraSans-Italic.ttf" "$WORK/FiraCode-Regular.ttf" "$ROOT/fonts/fira-sans-italic.outlines"
    "$TOOL" sans "$WORK/FiraSans-Bold.ttf" "$WORK/FiraCode-Bold.ttf" "$ROOT/fonts/fira-sans-bold.outlines"
fi

# Writes a class with a property for each weight or style.
#
#   embed <class> <face> <weight>...
embed() {
    echo "// The font data in this file is licensed under the SIL Open Font License,"
    echo "// Version 1.1, which is in fonts/fira-sans-OFL.txt and fonts/fira-code-OFL.txt,"
    echo "// and not under this repository's MIT license."
    echo "//"
    # The copyright and the versions, without the line about the license.
    head -c 600 "$ROOT/fonts/$2-$3.outlines" | tail -n +2 | LC_ALL=C sed -e '/^This Font Software/,$d' -e 's/^[^A-Z]*\([A-Z]\)/\/\/ \1/'
    echo "namespace Raster is"
    echo "    // The files fonts/$2-*.outlines, each as a raw deflate stream in"
    echo "    // base64. Written by build/embed-fonts.sh."
    echo "    class $1 is"

    for weight in "${@:3}"; do
        echo "        ${weight^^}: string static =>"

        # gzip puts 10 bytes before the deflate stream and 8 after it.
        gzip -9 -n < "$ROOT/fonts/$2-$weight.outlines" |
            tail -c +11 | head -c -8 | base64 -w 100 |
            sed -e 's/^/            "/' -e 's/$/"/'

        echo
    done

    echo "    si"
    echo "si"
}

embed SANS_FONT_DATA fira-sans regular medium bold italic > "$ROOT/src/sans-font-data.ghul"
embed MONO_FONT_DATA fira-code regular bold > "$ROOT/src/mono-font-data.ghul"

echo "wrote src/sans-font-data.ghul and src/mono-font-data.ghul"
