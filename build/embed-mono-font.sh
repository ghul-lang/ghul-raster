#!/bin/bash

# Writes the monospaced faces in fonts/ into a ghūl source file, compressed
# and in base64. Run it when one of the .font files changes.
#
#   build/embed-mono-font.sh                writes src/mono-font-data.ghul
#   build/embed-mono-font.sh <folder>       makes the .font files again first,
#                                           from ghul-os's in that folder. It
#                                           keeps the sizes that aren't there

set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SIZES="8x16 10x20 12x24 16x32 20x40 24x48"

if [ $# -gt 0 ]; then
    (cd "$ROOT/build/subset-font" && dotnet ghul build --target native)

    for size in $SIZES; do
        [ -e "$1/fira-code-$size.font" ] || continue
        "$ROOT/build/subset-font/out/native/subset-font" "$1/fira-code-$size.font" "$ROOT/fonts/fira-code-$size.font"
    done
fi

{
    echo "// Copyright 2014-2021 The Fira Code Project Authors (https://github.com/tonsky/FiraCode)"
    echo "// Made from Fira Code, Version 6.002, and changed."
    echo "//"
    echo "// The font data in this file is licensed under the SIL Open Font License,"
    echo "// Version 1.1, which is in fonts/fira-code-OFL.txt, and not under this"
    echo "// repository's MIT license."
    echo "namespace Raster is"
    echo "    // The files fonts/fira-code-*.font, each as a raw deflate stream in"
    echo "    // base64. Written by build/embed-mono-font.sh."
    echo "    class MONO_FONT_DATA is"

    for size in $SIZES; do
        echo "        HEIGHT_${size#*x}: string static =>"

        # gzip puts 10 bytes before the deflate stream and 8 after it.
        gzip -9 -n < "$ROOT/fonts/fira-code-$size.font" |
            tail -c +11 | head -c -8 | base64 -w 100 |
            sed -e 's/^/            "/' -e 's/$/"/'

        echo
    done

    echo "    si"
    echo "si"
} > "$ROOT/src/mono-font-data.ghul"

echo "wrote src/mono-font-data.ghul"
