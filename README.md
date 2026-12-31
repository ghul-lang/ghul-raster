# ghul-raster

[![CI](https://img.shields.io/github/actions/workflow/status/ghul-lang/ghul-raster/cicd.yml?branch=main)](https://github.com/ghul-lang/ghul-raster/actions/workflows/cicd.yml?query=branch%3Amain)
[![NuGet version (ghul.raster)](https://img.shields.io/nuget/v/ghul.raster.svg)](https://www.nuget.org/packages/ghul.raster/)
[![License](https://img.shields.io/github/license/ghul-lang/ghul-raster)](https://github.com/ghul-lang/ghul-raster/blob/main/LICENSE)
[![ghūl](https://img.shields.io/badge/gh%C5%ABl-100%25!-information)](https://ghul.dev)

Drawing into a PNG, from ghūl, with no dependency on a graphics stack.

`System.Drawing.Common` is GDI+ and throws on Linux; SkiaSharp needs a native
library; neither runs under WebAssembly. This library allocates a buffer,
draws strokes into it, and writes a PNG, all in managed code, so it runs
wherever ghūl does.

```ghul
use Raster.IMAGE
use Ghul.Math.sin

let image = IMAGE(640, 400)

image.view(-0.5, -1.4, 6.8, 1.4)

image.color(20ub, 60ub, 200ub)
image.stroke(2.0)

for i in 0..63 do
    let x = double(i) / 10.0
    let next = x + 0.1

    image.line(x, sin(x), next, sin(next))
od

image.text(0.1, 1.15, 18.0, "sin x")

image.write("plot.png")
```

## Adding the library

For a native or WebAssembly program that you build with
[ghul-cli](https://github.com/ghul-lang/ghul-cli), add ghul-raster to the
dependencies in `ghul-project.json`:

```json
{
    "name": "plot",
    "targets": ["native"],
    "sources": ["*.ghul"],
    "dependencies": {
        "ghul-runtime": { "version": ">=64.8.0" },
        "ghul-raster": {
            "git": "https://github.com/ghul-lang/ghul-raster",
            "version": "^2.0.0"
        }
    }
}
```

For a .NET project, add the [NuGet package](https://www.nuget.org/packages/ghul.raster/):

```sh
dotnet add package ghul.raster
```

## Coordinates

`view` maps a rectangle of your own coordinates onto the whole image, with y
increasing upwards as it does in mathematics rather than downwards as it does
in an image. A program then works in the space its problem is stated in - the
complex plane, a unit square, the range its data covers - and says nothing
about pixels.

The rectangle is mapped exactly, so it stretches where its proportions differ
from the image's: a circle drawn in a square rectangle on a 640 by 320 image
comes out an ellipse. Choose proportions that match, or accept the stretch.

Without a `view`, positions are already pixels.

Given a fifth number, `view` maps the rectangle onto the image less that many
pixels on every side, which leaves room outside it for axes. `bounds` is the
rectangle the last `view` was given, and `to_user` undoes `to_pixel`.

Sizes are always in pixels, whatever the view. A label is as tall as it is
asked to be and a stroke as wide, because a label that stretched with the
axes would be unreadable on any plot whose axes differ in scale.

## Strokes

Everything is drawn as a stroke, and coverage is computed from the distance to
the line segment. Ends and joins are round, and the edges are antialiased.
`stroke` sets the width in pixels; `color` sets what is laid down.

## Shapes

`line` takes a sequence of points as well as two, and draws through each in
turn with the joins rounded the way a single stroke's ends are. It leaves the
shape open, so to close one, repeat the first point.

`fill` takes the same sequence and fills the polygon it encloses, joining the
last point to the first. Edges are antialiased by sampling within each row, and
a boundary crossed twice leaves a hole rather than a second layer.

`circle`, `disc` and `arc` take a center and a radius in user coordinates.
`disc` is filled; the other two are strokes, antialiased the same way. An arc
goes counter-clockwise from its first angle to its second, in degrees from the
x axis, so 270 to 90 is the right half. A view that scales x and y differently
draws each of them as an ellipse, as it would any other shape.

`dot` and `ring` mark a point in user coordinates with a radius in pixels, so
they stay round on a view that scales x and y differently: the marker for a
point on a plot. `fill_rectangle` fills between two corners.

Shapes filled one at a time each only partly cover the pixels along an edge
they share, so the background shows through as a pale seam between them.
`SHAPES` collects polygons, each with its own color, and `fill` given a
`SHAPES` fills them together, adding up what each covers of a pixel first, so
a tiling or a row of bars meets without a seam. Where shapes overlap, their
colors mix.

That mixing is why a surface drawn as depth-sorted quadrilaterals cannot use
`SHAPES`: there the later shape has to cover the earlier one rather than blend
with it. Fill those one at a time, and close the seam by stroking each shape's
own outline in its own color straight after filling it.

`flood_fill` recolors every pixel joined to the one it is given and the color
that one is. It takes pixels rather than user coordinates, as `set_pixel` does:
the region is a property of the image rather than of what the view describes.

## Color maps

`COLOR_MAP` turns a number from 0 to 1 into a color, and `color` accepts what
it gives back, so a heat map is `image.color(COLOR_MAP.viridis(value))` for
each cell. `viridis` runs dark to light for a value that only grows;
`cool_warm` runs blue through gray to red for one either side of a middle at
0.5; `hue` goes once round the color wheel for one that wraps, and wraps with
it. The first two clamp a value beyond either end.

## Axes

`AXES` draws a frame round the rectangle the view was given, with ticks at round
numbers along the bottom and left, each labeled, and a title for either axis if
`x_title` or `y_title` is set. It draws outside the rectangle, in the current
color and stroke, so give the view a margin:

```ghul
image.view(0.0D, -1.0D, 10.0D, 6.0D, 50.0D)

let axes = AXES(image)

axes.x_title = "n"
axes.draw()
```

`fit` sets the view itself, with each margin sized to what `draw` will put
there, so a long or negative label is never cut off:

```ghul
let axes = AXES(image)

axes.y_title = "height"
axes.fit(0.0D, -12500.0D, 10.0D, 2500.0D)
axes.draw()
```

`x_ticks` and `y_ticks` put ticks at given values with given labels in place
of round numbers, one for each category of a bar chart, say. `key` adds a row
to a key in the top right corner inside the frame: a swatch of a color and a
label.

Text widths are in pixels; `to_user` turns a pixel position into user
coordinates for placing anything else by them.

The scales are linear.

## Pixels

`clear` sets every pixel back to white, so a program drawing frame after frame
can reuse one image rather than allocating another for each.

`clear` can also paint every pixel one color, for a background. To paint only
part of the image, give it an `AREA` too: `image.clear(0ub, 0ub, 0ub, AREA(10, 20,
100, 50))` paints 100 by 50 pixels, starting 10 from the left and 20 from the top.
`set_pixel` with no color writes the current one.

To draw on only a part of the image, call `clip` with an `AREA` and a function that
draws. Whatever the function draws outside the area is cut off:

```ghul
image.clip(AREA(10, 20, 100, 50), () is
    image.sans_text(0.0, 40.0, 24, "This is cut off at both ends")
si)
```

If you call `clip` inside another `clip`, you can draw only on what is in both areas.

Each pixel also has an alpha, from 0 for transparent to 255 for opaque. `alpha` sets
the alpha to draw and clear with, as `color` sets the color. It is 255 at first. This
draws a red disc on a transparent background, for a program that shows the image over
something else:

```ghul
image.alpha(0ub)
image.clear(200ub, 0ub, 0ub)
image.alpha(255ub)
image.color(200ub, 0ub, 0ub)
image.disc(50.0, 50.0, 50.0)
```

The image is cleared to the disc's color, so that the pixels at its edge have only
that color too. What you draw replaces the alpha that is there, so drawing with an
alpha of 0 makes a hole. `alpha_at` gives a pixel's alpha. The files that `ghul.raster`
writes don't have an alpha.

`set_pixel` writes a pixel outright and `pixel` reads one back. `blend` lays
part of the current color over what is already there. A program that draws its
own shapes needs it to antialias them. A position outside the image is
ignored by both writers.

`pixels` gives the image's pixels without copying them, a row at a time from the
top. Each one is a `uint`, `0xAARRGGBB`, so `cast ubyte(image.pixels[0] >>> 16)` is
the red of the first. The highest byte is the alpha. What you draw later shows in them. `rgb` gives a copy as
separate bytes: red, green and blue for each pixel. `IMAGE.from_rgb` makes an
image from those, and `copy` makes another image with the same pixels.

In a native program, `copy_to` copies the image to memory that holds four bytes
for each pixel, the way a screen's memory usually does. You give it the
memory's address, the number of bytes from the start of one row to the start of
the next, and whether red or blue comes first. It's much quicker than reading
`pixels` one at a time.

If you give `copy_to` an `AREA` as well, it only copies those pixels, to the same
places as before. When you move something, `old.with(new)` gives the smallest area
that holds both the place it was in and the place it is in now.

`take_changes` works that out for you. It returns the areas that have changed since
you last called it, so an animation on a screen only has to copy those:

```ghul
for area in image.take_changes(screen) do
    image.copy_to(address, line, false, area)
od
```

Pass the same object each time: here, `screen` is whatever keeps the copy. If
another object has called `take_changes` in between, you get the whole image.

## Writing a PNG

`write` puts the image in a file, and `encode` gives the same bytes to a program
with somewhere else to send them. The output is deterministic: the same pixels
always encode to the same bytes.

## Animation

`ANIMATION` collects frames and writes them as one animated PNG, which a browser
plays and loops by itself. `add` copies an image as it stands, with how long to
show it in milliseconds, so a program can clear and redraw the same image for
each frame:

```ghul
let image = IMAGE(160, 120)
let animation = ANIMATION(160, 120)

for index in 0..12 do
    image.clear()
    draw(image, index)
    animation.add(image, 80)
od

animation.write("swing.png")
animation.show("swing.png")
```

It loops forever unless `loops` says how many times to play. Every frame is
the whole image, compressed on its own when it is added, and the output is
deterministic. A reader that does not know about animation, `IMAGE.read`
among them, sees the first frame.

`ANIMATION.read` and `ANIMATION.decode` read every frame back, with `frame`
giving each as an image and `delay` how long it shows. Each frame is drawn onto
what the ones before it left, as a browser would show it, so an animation that
updates part of the image reads correctly too. A PNG with no animation reads as
one frame.

### As a GIF

`write_gif` and `encode_gif` write the same frames as an animated GIF, for
somewhere that plays a GIF but not an animated PNG. A GIF holds at most 256
colors, shared here by every frame: if the frames use no more than 256
between them the GIF is exact, and otherwise 256 are chosen by median cut and
each pixel takes the nearest, without dithering. A GIF counts delays in
hundredths of a second, so they are rounded to the nearest hundredth, and
browsers show anything under two hundredths for a tenth, so a shorter delay
becomes two hundredths. `loops` carries over as the looping extension, which
counts repeats after the first play; an animation that plays once leaves it
out. The output is deterministic.

## Reading a PNG

`IMAGE.read` decodes a PNG file into an image, and `IMAGE.decode` does the
same from bytes already in hand. Eight bits a channel and not interlaced,
which is what anything writing a PNG for a program to read produces: gray,
truecolor and indexed, each with or without alpha. An image carries no alpha
of its own, so a transparent pixel is composited onto the white it starts as.

## A turtle

`TURTLE` is a pen on an image, at a position and a heading, told how far to go
rather than where to go: `forward`, `turn`, `face`, `move_to`, `pen_up` and
`pen_down`. A curve stated as a sequence of turns and steps is written that way
directly.

Angles are in degrees and follow the image's coordinates, so with a `view` set
a positive turn is counter-clockwise and without one it is the other way about.

## Text

`text` draws with its baseline at the position given and the height in pixels
from baseline to the top of a capital. An `Anchor` says whether the text starts,
is centered, or ends at its position, and `upward_text` reads bottom to top, as a
label beside a vertical axis does. `text_width` says how wide that text
will be, for placing it. The weight follows the height unless it is given.

The face is a Hershey stroke font, so text is drawn with the same strokes as
everything else, and scales without a rasterizer.

### Monospaced text

`mono_text` draws a line of text in Fira Code, a monospaced font, for source
code, tables and anything else whose columns have to line up:

```ghul
image.mono_text(10.0, 40.0, 24, "xs |> map(x => x * 2)")
```

The position is the left end of the baseline. The number after it is the height
of a character's cell, in pixels. It can be any even number from 8 to 256. For any
other height, `mono_text` throws `Ghul.ArgumentException`. A cell is half as wide
as it is high, so `mono_text_width` returns half the height for each character.
Draw lines of text one height apart. A quarter of the cell is below the baseline.

The text is always upright, isn't scaled by the view, and starts at a whole
pixel. For text that reads upwards, use `upward_text`. The font has ASCII, the
letters of most European languages that use the Latin alphabet, punctuation,
arrows, some mathematical signs, and lines and boxes such as `├──`. A character
that it doesn't have is drawn as an empty box.

Runs of characters such as `->`, `|>` and `!=` are drawn joined, as ligatures. To
choose which, give an `Anchor` and one of `Ligatures.OFF`, `Ligatures.USUAL` and
`Ligatures.ALL`. `ALL` adds `=~`, `!~`, `/\` and `\/`, which look like ≈, ≉, ∧ and
∨ when they are joined:

```ghul
image.mono_text(10.0, 40.0, 24, "a /\\ b", Anchor.LEFT, Ligatures.ALL)
```

For thicker letters, add `Weight.BOLD`:

```ghul
image.mono_text(10.0, 40.0, 24, "let x = 1", Anchor.LEFT, Ligatures.USUAL, Weight.BOLD)
```

### Proportional text

`sans_text` draws a line of text in Fira Sans, a font whose letters have
different widths, for labels, buttons and sentences:

```ghul
image.sans_text(10.0, 40.0, 24, "Extra cheese")
image.sans_text(200.0, 40.0, 24, "Order", Anchor.CENTER, Weight.MEDIUM)
```

The number after the position is how far apart to draw lines of the text, in
pixels, and can be any whole number from 8 to 256. For any other height,
`sans_text` throws `Ghul.ArgumentException`. At the same height, `sans_text`
letters are the same size as `mono_text` letters, so you can use both in one line.
`sans_text_width` returns how wide some text is, for a height and a weight.

`Weight.MEDIUM` is slightly thicker than `Weight.REGULAR`, and `Weight.BOLD` is
thicker again. `italic_text` draws in Fira Sans Italic, and `italic_text_width`
returns how wide that text is.

The digits have different widths, so use `mono_text` for a number that changes or
a column of numbers. As with `mono_text`, the text is upright, isn't scaled and
starts at a whole pixel. The font has the same characters, except for lines and
boxes. It also has marks such as •, ☐ and ✓.

## Saying where an image belongs

A program that draws has two outputs, and nothing in its text says where the
pictures go.

```ghul
image.write("plot.png")
image.show("plot.png")
```

`show` writes a line naming the image:

```
<<image plot.png>>
```

That is a contract with whatever displays the output, not an instruction to
anything in particular. A publisher can turn it into a reference its
destination understands and put the file where that reference points; a
console that can display images can display it in place; a terminal shows the
line, which names a file the reader was told about anyway.

Nothing here knows where the output is going, and nothing that reads the
marker needs to know how the image was drawn.

A host that shows values - a notebook, a REPL - needs no file at all. An
`IMAGE` implements `Ghul.Renderable`, offering itself as `image/png`, so a
cell that ends on an image, or passes one to `display`, shows the picture
where the host honors that type:

```ghul
let image = IMAGE(200, 100)

image.line(10.0, 10.0, 190.0, 90.0)

display(image)
```

A host that does not honor it shows the image's text instead, as it would
for any other value.


## The fonts

### Hershey

The Hershey Fonts were originally created by Dr. A. V. Hershey while working
at the U. S. National Bureau of Standards. The format of the font data was
originally created by James Hurt, Cognition, Inc.

`fonts/futural.jhf` is the face and `fonts/hershey.txt` is the notice its
distribution terms require to accompany it. `build/embed-font.sh` writes the
face into `src/font-data.ghul`, which is what the library reads: the compiler
emits no embedded resources (ghul-lang/ghul#2477), and a source string works
under WebAssembly and single-file publish, where a file beside the assembly
does not.

### Fira Code

`mono_text` uses [Fira Code](https://github.com/tonsky/FiraCode) Regular and Bold
6.002, with only some of the characters and ligatures. It is copyright 2014-2021
The Fira Code Project Authors, who don't endorse this version.

### Fira Sans

`sans_text` and `italic_text` use [Fira Sans](https://github.com/mozilla/Fira)
Regular, Medium, Bold and Italic 4.203, with only some of the characters. It is
copyright 2012-2016 The Mozilla Foundation and Telefonica S.A., who don't endorse
this version. A few symbols that Fira Sans doesn't have, such as ■ and ↔, are from
Fira Code. In both fonts, ☐, ☑, ☒ and ✓ are drawn for this library.

### License

The data of both is under the SIL Open Font License, Version 1.1, and not this
repository's MIT license. That covers `fonts/*.outlines`,
`src/mono-font-data.ghul` and `src/sans-font-data.ghul`. The licenses are in
`fonts/fira-code-OFL.txt` and `fonts/fira-sans-OFL.txt`, and in `fonts/` in the
package. If you distribute the library, or a program that has one of the fonts in
it, include its license. For Fira Sans, include both. The licenses don't apply to
pictures that you draw with the fonts.

### How they are stored

The library has the outlines of the characters, and draws a character at a size
the first time you use it. So another size doesn't make a program larger, but
another font or weight does. In a WebAssembly or native program:

- `mono_text` and `sans_text` without a `Weight` add only the regular font
- `mono_text` with a `Weight` adds the regular and the bold, and `sans_text` with
  a `Weight` adds all three weights
- `italic_text` adds the italic

`build/embed-fonts.sh --make` downloads the fonts, copies the outlines into the
`.outlines` files, and compresses those into the source files.
`build/make-outlines/main.ghul` describes the format of the `.outlines` files.

## Tests

```sh
dotnet build
dotnet test unit-tests
dotnet ghul-test integration-tests                 # .NET, with MSBuild
dotnet ghul-test --config wasm integration-tests   # WebAssembly, under Node
dotnet ghul-test --config llvm integration-tests   # native executables
```

The wasm and llvm runs build each test's `ghul-project.json` with ghul-cli; a
test runs on the targets its manifest lists. On those targets, which have no
.NET library, the library uses the code marked `@IF.source_core()` in place of
what `@IF.dotnet()` marks.

The integration tests use the library as `dotnet build` last left it, rather
than each building it, since they run in parallel and would race on its
outputs.

The unit tests cover the font and the geometry. The integration test draws a
plot and compares it against `plot.png.expected`, which is the assertion that
matters: it is the whole picture, and it notices a stroke a fifth of a pixel
too thin.
