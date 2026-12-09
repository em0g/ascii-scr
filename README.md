<p align="center">
  <img src="windows/docs/clips/revet.webp" width="960"
       alt="A clownfish drawn in text characters swims by its anemone while a crab walks the sand, on a glowing picture tube">
</p>

<h1 align="center">ASCII screen saver</h1>

<p align="center">
  A screen saver for Windows, Linux and macOS with animations drawn in text characters, shown on a simulated picture tube.<br>
  The coral reef from <a href="https://github.com/a0s/ascii-reef">ASCII Reef</a>, shaders from
  <a href="https://www.shadertoy.com">Shadertoy</a>, pipes that grow through space, and the picture tube's settings from
  <a href="https://github.com/Swordfish90/cool-retro-term">cool-retro-term</a>.
</p>

<p align="center">
  <a href="https://github.com/em0g/ascii-scr/releases/latest"><b>Download</b></a> for Windows, Linux and macOS
  &nbsp;·&nbsp; Install on <a href="#windows">Windows</a>, <a href="#linux">Linux</a>, <a href="#kde-plasma">KDE Plasma</a>, <a href="#macos">macOS</a>
  &nbsp;·&nbsp; <a href="windows/README.md">Full documentation</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6" alt="Windows 10 and 11">
  <img src="https://img.shields.io/badge/Linux-X11%20%7C%20XScreenSaver-FCC624" alt="Linux with X11 and XScreenSaver">
  <img src="https://img.shields.io/badge/macOS-13%2B-000000" alt="macOS 13 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow.svg" alt="MIT license"></a>
</p>

The animations, the picture tube and the settings are the same on all three systems; what
differs is where the settings are changed and how the screen saver is installed.

## Animations

### The reef

The coral reef from ASCII Reef by a0s. A clownfish lives in a sea anemone, a crab keeps to
the sand around it, and a slow underwater soundtrack plays. You can turn the fish, the
crab, the status line and the music on and off, choose how the crab's legs are drawn, and
set how low the fish swims.

### Shadertoy

A shader runs on the graphics card, and its picture is drawn in characters. Where the
picture has an edge or a line, the character whose shape matches it best is used, such as
`/`, `_`, `(` or `|`. Where the light is even, the character is as dense as the light is
bright, from `.` to `@`. Eight shaders come with it:

<table>
  <tr>
    <td width="50%"><img src="windows/docs/clips/former.webp" alt="A shape that changes between a ball, a box and a ring over a chequered floor, drawn in characters"><br>
      <b>Shapes</b>: a shape that changes between a ball, a box and a ring over a chequered floor.</td>
    <td width="50%"><img src="windows/docs/clips/tunnel.webp" alt="A winding chequered tunnel, drawn in characters"><br>
      <b>Tunnel</b>: an endless chequered tunnel that winds.</td>
  </tr>
  <tr>
    <td><img src="windows/docs/clips/plasma.webp" alt="Colored waves running through each other, drawn in characters"><br>
      <b>Plasma</b>: the demoscene's classic plasma, waves running through each other in every color.</td>
    <td><img src="windows/docs/clips/hav.webp" alt="Waves rolling toward a setting sun, drawn in characters"><br>
      <b>Sea at sunset</b>: waves rolling toward a setting sun.</td>
  </tr>
  <tr>
    <td><img src="windows/docs/clips/universe-within.webp" alt="A glittering web of points and lines, drawn in characters"><br>
      <b><a href="https://www.shadertoy.com/view/lscczl">The Universe Within</a></b> by Martijn Steinrucken (BigWings):
      layers of points and lines that glitter and drift toward you.</td>
    <td><img src="windows/docs/clips/star-nest.webp" alt="A journey through stars and nebulae, drawn in characters"><br>
      <b><a href="https://www.shadertoy.com/view/XlfGRj">Star Nest</a></b> by Pablo Roman Andrioli (Kali):
      a slow journey through a field of stars and nebulae.</td>
  </tr>
  <tr>
    <td><img src="windows/docs/clips/big-bang.webp" alt="A swirling galaxy, drawn in characters"><br>
      <b><a href="https://www.shadertoy.com/view/MdXSzS">The Big Bang</a></b>: a swirling galaxy.</td>
    <td><img src="windows/docs/clips/romanesco.webp" alt="A romanesco that zooms into itself, lit by a flickering lamp, drawn in characters"><br>
      <b><a href="https://www.shadertoy.com/view/sf2cRK">1202 B1 (Romanesco)</a></b> by metaglsl:
      a romanesco that zooms into itself without end, lit by a flickering lamp.</td>
  </tr>
</table>

**And more:** on the panel's Shadertoy page you can fetch shaders from shadertoy.com with a
link and an API key of your own, paste the code, or import a file. Image, Common,
Buffer A–D and textures work. All the shaders can also take turns, and you can set the
speed, the contrast, the strength of the colors and how the characters are chosen.

### Pipes

<p align="center">
  <img src="windows/docs/clips/pipes.webp" width="720"
       alt="Red, green and orange pipes drawn in text characters, growing and turning at right angles on a black screen">
</p>

Pipes in bright colors grow through space and turn at right angles, after the 3D Pipes
screen saver of Windows NT and Windows 95. When enough of them fill the screen it fades,
and they begin again. Each piece is ray traced once, as it grows, and drawn in characters:
as dense as the light where the pipe covers a cell, and with the edge's shape, such as
`/`, `_` or `|`, along its edges. You can choose elbows or balls at the joints, or both,
and set how many pipes grow at once, how fast, how often they turn, how thick they are and
how many are drawn before it starts over. With both kinds of joints, something else may
turn up in a joint now and then. Pipes was written by [Kling4n](https://github.com/Kling4n).

On the **General** page you choose an animation, a random one on each screen, or
that they take turns every few minutes with a fade between them.

## The picture tube

Everything is shown on a simulated picture tube with the settings of
[cool-retro-term](https://github.com/Swordfish90/cool-retro-term) by Filippo Scognamiglio:
bloom, burn-in, static noise, jitter, glow line, flickering, horizontal sync, RGB shift,
ambient light, rasterization (scanlines, pixels or subpixels), frame, rounded corners,
colors and fonts. The curved screen is left out, and so is what only belongs to a terminal
window. The picture tube is drawn by the graphics card with OpenGL.

There are ready-made profiles: *Standard*, *Green phosphor*, *Amber*, *White phosphor*,
*Old color TV*, *Pixelated* and *Clean picture*. Your own profiles can be saved, exported
and imported as JSON. Up to version 1.2 the program was in Swedish; `-profile` still takes
the profiles' old names, such as *Grön fosfor*.

<table>
  <tr>
    <td width="50%"><img src="windows/docs/clips/gron-fosfor.webp" alt="The reef in green, as on an old green monitor"><br>
      The reef with the <b>Green phosphor</b> profile.</td>
    <td width="50%"><img src="windows/docs/clips/barnsten.webp" alt="Shapes in amber, as on an old amber monitor"><br>
      Shapes with the <b>Amber</b> profile.</td>
  </tr>
</table>

## Settings

![The settings panel, with its pages on the left, the settings in the middle and a preview on the right](windows/docs/panel.png)

On Windows every setting is in the settings panel. Its pages are on the left: General,
the picture tube with five pages under it, and a page for each animation. On the right,
every change shows at once in a preview, even before you save it. **Try full screen**
starts the screen saver with the settings as they stand.

On Linux, XScreenSaver's settings dialog has the most used ones, and on macOS **Options…**
in System Settings does. All of them are in a settings file there, which `asciiss list`
describes, and your own picture-tube profiles go in it too.

## Install

### Windows

1. Download `AsciiSS.scr` from [Releases](https://github.com/em0g/ascii-scr/releases/latest).
2. Right-click the file and choose **Install**. You can also copy it to
   `C:\Windows\System32` and choose *AsciiSS* under
   **Settings → Personalization → Lock screen → Screen saver**.
3. **Settings…** in the same dialog opens the settings panel.

The file is not signed, so Windows may warn about it the first time. Choose
**More info → Run anyway**.

It needs .NET Framework 4.8, which comes with Windows 10 and 11, and OpenGL 2.1 for the
picture tube. Shadertoy needs OpenGL 3.3. Without OpenGL the animations are drawn on the
processor, but without the picture tube's effects.

To build it yourself, run `dotnet build -c Release` in `windows`. The result is
`windows\bin\Release\net48\AsciiSS.exe`, which is copied to `windows\dist\AsciiSS.scr`.

### Linux

On Linux it is a program for X11, and a screen saver for
[XScreenSaver](https://www.jwz.org/xscreensaver/). It needs OpenGL 3.3, which Mesa has,
fontconfig, ICU, and glibc 2.35 or later.

Download `asciiss-…-linux-x64.tar.gz`, or `-linux-arm64`, from
[Releases](https://github.com/em0g/ascii-scr/releases/latest), and install it:

```sh
tar xzf asciiss-*-linux-x64.tar.gz
cd asciiss-*-linux-x64
sudo install -m755 asciiss /usr/local/bin/
sudo install -m644 asciiss.xml /usr/share/xscreensaver/config/   # XScreenSaver's settings for it
sh xscreensaver-add.sh                                          # puts it in your own list, in ~/.xscreensaver
```

To build it from source instead, you need the
[.NET 10 SDK](https://dotnet.microsoft.com/download) and gcc or clang, because the program
is compiled to native code:

```sh
git clone https://github.com/em0g/ascii-scr.git
cd ascii-scr/unix
make
sudo make install     # /usr/local/bin/asciiss, and XScreenSaver's settings for it
make xscreensaver     # puts it in your own list, in ~/.xscreensaver
```

Then choose *ASCII Screen Saver* in `xscreensaver-settings`. Its **Settings** dialog has
the animation, the picture-tube profile, the shader, a few settings for the reef and the
pipes, and the tube's main effects. Adding it to your list needs `~/.xscreensaver`, which
`xscreensaver-settings` writes once you have changed a setting in it.

It also runs on its own:

| Command | What it does |
|---|---|
| `asciiss` | full screen, until a key, a click or the mouse moves |
| `asciiss -window` | in a window; Esc or q closes it |
| `asciiss -root` | on the desktop's root window, as XScreenSaver runs it |
| `asciiss config` | writes every setting to `~/.config/asciiss/settings.ini` and says where it is |
| `asciiss list` | every setting, its value and what it can be |
| `asciiss help` | the rest, such as `-anim shadertoy`, `-profile "Green phosphor"` and `-set tube.bloom=0.8` |

There is no music on Linux. Without a C compiler, `make AOT=0` builds a program that
carries .NET with it instead.

### KDE Plasma

On KDE Plasma 6 the screen saver can run on the lock screen, the way the `.saver` runs in
macOS's screen saver: the screen locks, and the animation goes on behind the clock and the
password field until you unlock. This works on Wayland and on X11, and needs nothing from
XScreenSaver. It is a wallpaper for the lock screen, in which the same engine as `asciiss`
draws with Plasma's own OpenGL.

On the battery it shows a still image instead, because the animation keeps the processor
as busy as `asciiss` does. A box in its settings lets it draw on the battery too.

There is no download for it yet. To build it you need the
[.NET 10 SDK](https://dotnet.microsoft.com/download), clang, cmake and Qt 6's development
files (`qt6-base` and `qt6-declarative` on Arch, `qt6-base-dev` and `qt6-declarative-dev` on
Debian and Ubuntu):

```sh
git clone https://github.com/em0g/ascii-scr.git
cd ascii-scr/kde
make install       # into ~/.local/share/plasma/wallpapers
make lock-screen   # chooses it for the lock screen, keeping its image for the battery
```

Then lock the screen with Meta+L. You can also choose it yourself in **System Settings →
Screen Locking**, under **Appearance**, where it is the **Wallpaper type** *ASCII Screen
Saver*. Its settings are there, with a preview: the animation, the shader and the reef's
status line; the picture tube's profile and its effects, screen, colors and characters, as in
cool-retro-term, each with a tooltip that says what it does. These are saved at once to the
settings file that `asciiss` reads. The still image and whether to draw on the battery are
saved with **Apply**.

Plasma turns the screen off a minute after it locks. To watch the screen saver for longer,
raise **When locked, turn off screen after** in **System Settings → Power Management**.

If the screen saver ever crashes, the lock screen starts again with Qt's software renderer.
There the wallpaper does not start the screen saver and shows the still image, so the lock
screen keeps working and you can unlock as usual. It tries the screen saver again the next
time the screen locks.

Other things `make` can do in `kde`:

| Command | What it does |
|---|---|
| `make preview` | shows the wallpaper in a window, as the lock screen draws it; b pretends to be on the battery |
| `make check` | takes a picture of it drawing, on the battery and with software rendering, and checks each |
| `make greeter` | runs the lock screen itself in a window with it, without locking anything |
| `make uninstall` | removes it, and gives the lock screen back its image |

### macOS

On macOS it is a `.saver` for System Settings, for Apple silicon and Intel, on macOS 13
or later.

Download `AsciiSS.saver.zip` from
[Releases](https://github.com/em0g/ascii-scr/releases/latest) and unpack it. The `.saver`
is not notarized by Apple, so macOS will not open it as it comes from the web. Take away
the mark the download put on it first, in Terminal:

```sh
xattr -dr com.apple.quarantine ~/Downloads/AsciiSS.saver
```

Then double-click `AsciiSS.saver` to install it.

To build it from source instead, you need the Xcode Command Line Tools
(`xcode-select --install`) and the [.NET 10 SDK](https://dotnet.microsoft.com/download):

```sh
git clone https://github.com/em0g/ascii-scr.git
cd ascii-scr/mac
make install          # into ~/Library/Screen Savers
```

Either way, then open **System Settings → Wallpaper → Screen Saver…**, choose **Custom**, and pick
*ASCII Screen Saver* under **Other** at the bottom of the list. On macOS 13 it is
**System Settings → Screen Saver**.

**Options…** opens a small window. It has the animation, the picture-tube profile, the
shader, whether the shaders take turns, and the reef's music and status line. The rest is
in the settings file, which **Show the Settings File** shows in Finder. Because macOS runs
screen savers in a sandbox, the file is in its container, under `~/Library/Containers`.

The picture tube is drawn with OpenGL 4.1. Where the graphics card cannot be used, Apple's
software renderer draws it instead, more slowly.

The `.saver` is signed ad hoc and not notarized. A copy you build yourself opens without
a warning; a downloaded one needs the `xattr` command above.

Other things `make` can do in `mac`:

| Command | What it does |
|---|---|
| `make run` | opens the screen saver in a window |
| `make still` | builds the command line and writes a picture of the reef to `build/still-reef.png`, with no window (`ANIM=shadertoy` for a shader) |
| `make uninstall` | removes it again |

## The code

| Folder | What is in it |
|---|---|
| `core/` | the animations, the picture tube, the renderers and the settings, the same on every system |
| `windows/` | the Windows screen saver and its settings panel (.NET Framework 4.8) |
| `unix/` | the Linux program, which also serves as the engine of the macOS screen saver (.NET 10, compiled to native code) |
| `mac/` | the macOS `.saver`, in Swift, which draws with that engine |
| `kde/` | the KDE Plasma lock screen's wallpaper, in QML and C++, which draws with that engine too |
| `Sources/` | the original ASCII Reef for macOS, with its README in [README.macos.md](README.macos.md) |

[windows/README.md](windows/README.md) has the rest:
- every setting of the picture tube, and what it is called in cool-retro-term
- the command line for trying things out
- how shaders are fetched, and what works in them
- how to add an animation of your own. Every system's settings and command line then work
  for it without any more code.

The clips on this page were recorded with the screen saver's own `/record`. The characters
are at size 1.3, and the static noise, flickering and glow line are off to keep the files
smaller.

## Built on

- **[ASCII Reef](https://github.com/a0s/ascii-reef)** by a0s (MIT): the reef, the fish,
  the crab, the anemone and the music. This repository is a fork of ASCII Reef. The
  original for macOS is still in `Sources/`, and its README is in
  [README.macos.md](README.macos.md). The macOS version here plays the music with the
  original's player, and is run by macOS the way the original found out.
- **[cool-retro-term](https://github.com/Swordfish90/cool-retro-term)** by Filippo
  Scognamiglio (Swordfish90): the picture tube. Its settings and techniques come from
  there, but the code is written anew for this program, because cool-retro-term is GPL.
- **[Shadertoy](https://www.shadertoy.com)**: *The Universe Within* by Martijn Steinrucken
  (CC BY-NC-SA 3.0), *Star Nest* by Pablo Roman Andrioli (MIT), *The Big Bang*
  (CC BY-NC-SA 3.0, Shadertoy's default) and *1202 B1 (Romanesco)* by metaglsl
  (CC BY-NC-SA 4.0). They are kept in `core/Animations/Shadertoy/Shaders`, with
  their authors' own words at the top, or who made them and under what license. Shapes,
  Tunnel, Plasma and Sea at sunset were written for the screen saver.

## License

MIT, see [LICENSE](LICENSE). Four of the shaders have licenses of their own, see above.
Three of them are CC BY-NC-SA, which does not allow commercial use.
