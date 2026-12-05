<p align="center">
  <img src="docs/demo.gif" width="820"
       alt="A clownfish drawn in text characters swims up to a crab on the sand in front of its anemone; the crab raises its claws">
</p>

# ASCII Reef

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)

A macOS screen saver with two scenes, both drawn in text characters. On the
reef a clownfish lives in a sea anemone and a crab keeps to the sand around it.
In the aquarium the crab has a small sea-water tank to itself: sea grass, a
giant clam, a stone to climb on, air bubbling up. A slow underwater ambient
loop plays along.

```sh
brew install --cask a0s/ascii-reef/ascii-reef
```

Then turn it on. See [Turn it on](#turn-it-on) for the steps with pictures.

There is no video inside. The fish, the crab and the anemone are simulated on
every frame, drawn into a grid of character cells and put on screen with Metal,
so the fish never swims the same way twice. Sometimes it comes right up to the
glass, looks at you for a few seconds and goes back. The crab sits and picks at
the sand, runs sideways to another spot, and puts its claws up when the fish
comes too close. With several displays, each one gets its own fish and crab.

It was built with Claude Code. How that went:
[the post on r/ClaudeCode](https://www.reddit.com/r/ClaudeCode/comments/1yc1qs6/built_a_macos_screen_saver_in_ascii_with_claude/).

<p align="center">
  <img src="docs/screenshot.png" width="820" alt="The fish close to the screen, side on, over the crab, which has its claws up">
</p>

<p align="center">
  <img src="docs/crab.gif" width="820"
       alt="The crab close up: it picks at the sand, rears up with its claws raised and snapping, and settles again">
</p>

## Install

**Homebrew**

```sh
brew install --cask a0s/ascii-reef/ascii-reef
```

**Disk image.** Download `AsciiReef.dmg` from the
[latest release](https://github.com/a0s/ascii-reef/releases/latest) and open it.
Double-click **AsciiReef** in the window that appears: macOS installs it and
opens the Screen Saver settings with it selected. You can also drag it onto the
**Screen Savers** folder next to it, which installs it for every user on the Mac
and asks for your password.

The saver and the disk image are signed with a Developer ID and notarized by
Apple, so macOS opens them without warnings.

**From source.** You need the Xcode Command Line Tools
(`xcode-select --install`). Full Xcode is not required.

```sh
git clone https://github.com/a0s/ascii-reef.git
cd ascii-reef
make install
```

`make run` opens the saver in a window if you want a look before installing;
`make reef` and `make aquarium` open one scene by name.

It needs macOS 13 or later and runs on Apple silicon and Intel.

To remove it: `brew uninstall --cask ascii-reef`, or delete
`~/Library/Screen Savers/AsciiReef.saver`.

## Turn it on

On macOS 14 and later the screen saver lives inside the wallpaper settings.

1. Open **System Settings → Wallpaper** and click **Screen Saver…** under the
   wallpaper preview.

   <img src="docs/settings-wallpaper.png" width="400"
        alt="Wallpaper settings with the Screen Saver button under the preview">

2. Next to **Use Screen Saver** choose **Custom**.
3. Scroll the list all the way down to **Other**. **ASCII Reef** is usually the
   last one there. Click it, then **Done**.

   <img src="docs/settings-screensaver.png" width="480"
        alt="Screen saver settings: Custom selected and ASCII Reef picked in the Other row">

On macOS 13 it is **System Settings → Screen Saver**, then **Other** at the
bottom of the list.

To see it right away without waiting: `open -a ScreenSaverEngine`.

## Options

The **Options…** button in System Settings opens a window with a scene running
in it and the options beside it. What you change shows in the scene at once and
is saved as you change it. The window can be resized and zoomed.

- **Play ambient music.** On by default. It plays while the options are open,
  so the volume can be set by ear; the small preview in System Settings stays
  silent either way.
- **Volume.**
- **Show the status line.** That is the `tail 1.3 Hz  speed 0.46  chars 3995  30 fps`
  readout in the top left corner.
- **Character size.** For both scenes, down to 2 by 4 pixels and up to 200%
  of the default. Smaller characters draw the same scene on a finer grid: at
  50% a 14-inch MacBook gets about 380 by 120 characters instead of 190 by 62,
  and the fish and the anemone come out in finer detail. Larger ones draw it
  coarser. A character is a whole number of pixels wide, so the slider stops
  at each width there is and nowhere between: every stop is another grid, and
  100% is one of them. The range is wide on purpose, to play with: at 2 by 4
  pixels the characters are dots and the picture is all but a plain 3D one.
  Smaller characters cost more CPU, about in step with the number of cells:
  on an M2 the picture keeps up down to about a quarter of the default size
  at 30 frames a second, and down to about a third at 60.
- **Frame rate.** 30 or 60 frames a second. At 60 everything moves more
  smoothly, for twice the work; the default is 30.
- **Screen saver.** The scene the screen saver shows: **Reef**, **Aquarium** or
  **Random**, one of the two picked each time the screen saver starts and for
  each display on its own. The default is Random.
- **Shown here.** The scene in the window, **Reef** or **Aquarium**. The
  options under it belong to that scene: each scene keeps its own.
- **Fish.** Whether the fish lives in the scene. On for the reef, off for the
  aquarium by default: turn it on there and a small clownfish shares the tank.
- **How many.** One to five fish. The default is one.
- **Fish's lowest.** How far down the fish swims. At 0.00 it goes all the way
  down: on the reef in among the arms of the anemone and low over the sand, in
  the aquarium down to the grass and the stones. At 1.00 it stays near the top
  of its range. The default is 0.00.
- **Fish size** and **Crab size.** Larger or smaller than the scene makes them,
  from -95% to +200%.
- **Size spread.** With more than one fish, how far they are from one size.
- **Crab.** Whether the crab lives in the scene. On by default in both.
- **Crab's legs.** How the crab's legs are drawn: **Strokes**, as lines that
  run along them, or **Outlined**, with an outline and a filling like its
  claws. The default is Strokes.
- **Sizes to 0%** puts the sizes of the scene back; **Start over** begins the
  scene again; **Zoom** fills the screen with the window or puts it back.

## How it works

Everything is drawn into a small depth-buffered rasterizer whose pixels are text
cells. A 14-inch MacBook gets a grid of about 190 by 62 characters.

Each frame the fish, the crab, the anemone and the plants are built anew as
triangles, already bent and lit. The GPU fills the grid with them: for every
cell the nearest thing in it, with its material, its light and where on its
surface the cell is. The floor is marched column by column on the CPU and goes
under them. Then every cell gets its character.

Characters are chosen the way you would choose them by hand. A filled surface
takes a glyph from a ramp that goes from light to heavy: `-=+#@&%8BQ$` on the
fish, `.:;io08` on the anemone. Anything thin, such as a fin ray or the outline
of an arm, takes the stroke that runs in its direction: `|`, `/`, `\` or `-`.

| File | What is in it |
| --- | --- |
| `Sources/AsciiReef/CellBuffer.swift` | The grid of cells: what is drawn into it as triangles, threads and single characters, and the pass that finds the rim of each shape. |
| `Sources/AsciiReef/Raster.swift` | The Metal pass that fills the cells with those triangles, and reads them back. |
| `Sources/AsciiReef/Seabed.swift` | The floor: low dunes and the rise the anemone sits on, as a height map that everything stands on. A claw leaves a hollow in it that slowly fills in again. |
| `Sources/AsciiReef/Fish.swift` | The clownfish: where it wants to go, how the tail beat pushes it, the bending body, the face, and fins made of single rays. |
| `Sources/AsciiReef/Crab.swift` | The crab, a Sally Lightfoot that keeps to the background: it runs sideways in short bursts behind and beside the anemone on eight legs that each find their own footing, stops dead, picks at the sand with its claws, wipes an eye, climbs in among the arms, and puts its claws up and darts away when the fish comes close. Its eyes look about on their own, on stalks that bend. |
| `Sources/AsciiReef/Anemone.swift` | The anemone: a low body and the arms that grow from it. Each arm is a chain of points that sways in the surge, springs back and moves out of the way of the fish and the crab. |
| `Sources/AsciiReef/Scene.swift` | Light shafts, the sand with its lit crests and ripple marks, the silt the crab stirs up, drifting specks, bubbles and sea fans, plus the step that turns shaded cells into characters. |
| `Sources/AsciiReef/Renderer.swift` | One full-screen Metal pass that looks each pixel up in a glyph atlas and adds a soft glow. |
| `Sources/AsciiReef/AsciiReefView.swift` | The `ScreenSaverView`. |

Working a frame out takes about 2 ms on an M-series Mac. The saver draws 30 or
60 frames a second, each display on a thread of its own.

## The music

`Resources/ambient.m4a` is not a recording. `Tools/music/main.swift` generates
it: slow pads in D minor over a low drone, filtered noise for the water, a few
glassy notes, bubbles, and a distant call now and then, all in a large reverb.
The loop is 192 seconds long and periodic, so it repeats without a seam.

`make music` renders it again. Change the seed or the chords in the source to
get a different piece.

## Make targets

| Target | Result |
| --- | --- |
| `make` | `build/AsciiReef.saver`, universal (arm64 and x86_64) |
| `make install` | builds it, copies it to `~/Library/Screen Savers` and restarts the processes that host it |
| `make run` | opens the saver in a window, with sound |
| `make stage` | opens what **Options…** opens: a scene with its options beside it |
| `make crab` | opens the crab alone, close up: `1` switches how its legs are drawn, `2` its restless fits |
| `make check` | loads the bundle and draws 30 frames without showing anything |
| `make frame` | renders one frame to `build/frame.png` |
| `make promo` | renders 16:9 and 9:16 preview clips with sound into `promo/` (needs ffmpeg) |
| `make music` | regenerates the ambient loop |
| `make thumbnail` | regenerates the thumbnail shown in System Settings |
| `make zip` | `build/AsciiReef.saver.zip` |
| `make notarize SIGN_ID=…` | signs with a Developer ID, notarizes and staples |
| `make dmg` | `build/AsciiReef.dmg`, signed and notarized as well when `SIGN_ID` is set |

`build/reef-render --text` prints a frame as plain text.

## From the command line

`Tools/reefctl` does what System Settings does, without the clicking:

| Command | Result |
| --- | --- |
| `reefctl status` | what is chosen, the idle time, the options, the host processes |
| `reefctl use [path.saver]` | makes ASCII Reef the screen saver on every display |
| `reefctl idle 60` | starts the saver after 60 idle seconds (`0`: never) |
| `reefctl get` | the options, as the saver reads them |
| `reefctl set music=off volume=0.4 hud=on lowest=0.5 outline=off charsize=0.6 fps=60` | changes them; a running saver picks them up on the next frame |
| `reefctl start` / `reefctl stop` | starts the saver now / dismisses it with a press of shift (the lock screen comes up if a password is required) |
| `reefctl hosts` | the `legacyScreenSaver` processes, how long they have run, their CPU, what they loaded |
| `reefctl reset` | ends the hosts and restarts WallpaperAgent: the next run loads the bundle fresh |
| `reefctl options` | what **Options…** opens, without System Settings |
| `reefctl log [minutes]` | what the saver logged (it notes each start, stop and dismissal) |

After a new copy is installed, the hosts and WallpaperAgent keep the old code
until they are restarted. `make install` and the Homebrew cask restart them.

## Credits

The look follows the ASCII aquarium clips posted by @ascii.lab. The code and the
music here are written from scratch.

## License

[MIT](LICENSE)
