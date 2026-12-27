#!/bin/bash

# Writes the proportional faces in fonts/ into a ghūl source file, compressed
# and in base64. Run it when one of the fira-sans-*.font files changes.
#
#   build/embed-sans-font.sh           writes src/sans-font-data.ghul
#   build/embed-sans-font.sh --make    makes the .font files again first, from
#                                      Fira Sans, which this downloads

set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
HEIGHTS="16 20 24 32 40"
SOURCE=https://raw.githubusercontent.com/google/fonts/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl/firasans
SUMS="c29556a2719bf613ef3d5e070e40d903a8965d9c081beca1375dc1e6e0f93c23  FiraSans-Regular.ttf
cbc1842cbed8c1d1146ba7c9db97d8f28c9bedfd25f41c5b0e1259ca48622328  FiraSans-Medium.ttf"

if [ "${1:-}" = --make ]; then
    WORK=$(mktemp -d)
    trap 'rm -rf "${WORK:?}"' EXIT

    (cd "$ROOT/build/make-sans-font" && dotnet ghul build --target native)

    for weight in Regular Medium; do
        curl -fsSL --retry 5 -o "$WORK/FiraSans-$weight.ttf" "$SOURCE/FiraSans-$weight.ttf"
    done

    (cd "$WORK" && sha256sum --check --quiet <<< "$SUMS")

    for weight in Regular Medium; do
        for height in $HEIGHTS; do
            "$ROOT/build/make-sans-font/out/native/make-sans-font" \
                "$WORK/FiraSans-$weight.ttf" "$height" "$ROOT/fonts/fira-sans-${weight,}-$height.font"
        done
    done
fi

{
    echo "// Digitized data copyright 2012-2016, The Mozilla Foundation and Telefonica S.A."
    echo "// Made from Fira Sans, Version 4.203, and changed."
    echo "//"
    echo "// The font data in this file is licensed under the SIL Open Font License,"
    echo "// Version 1.1, which is in fonts/fira-sans-OFL.txt, and not under this"
    echo "// repository's MIT license."
    echo "namespace Raster is"
    echo "    // The files fonts/fira-sans-*.font, each as a raw deflate stream in"
    echo "    // base64. Written by build/embed-sans-font.sh."
    echo "    class SANS_FONT_DATA is"

    for weight in regular medium; do
        for height in $HEIGHTS; do
            echo "        ${weight^^}_$height: string static =>"

            # gzip puts 10 bytes before the deflate stream and 8 after it.
            gzip -9 -n < "$ROOT/fonts/fira-sans-$weight-$height.font" |
                tail -c +11 | head -c -8 | base64 -w 100 |
                sed -e 's/^/            "/' -e 's/$/"/'

            echo
        done
    done

    echo "    si"
    echo "si"
} > "$ROOT/src/sans-font-data.ghul"

echo "wrote src/sans-font-data.ghul"
