# ASCII screen saver

A screen saver for Windows with animations drawn in text characters, shown on a simulated
picture tube in the style of [cool-retro-term](https://github.com/Swordfish90/cool-retro-term),
with bloom, burn-in, scanlines and static noise. It has a settings panel and is built so
that it is easy to add more animations, each with settings of its own.

## Built on

- **[ASCII Reef](https://github.com/a0s/ascii-reef)** by a0s (MIT): the reef with the
  fish, the crab and the anemone, and the music. This repository is a fork of ASCII Reef.
- **[cool-retro-term](https://github.com/Swordfish90/cool-retro-term)** by Filippo
  Scognamiglio (Swordfish90): the picture tube. Bloom, burn-in, static noise, jitter,
  glow line, flickering, sync, RGB shift, rasterization, frame, colors and profiles are
  cool-retro-term's settings, made after its techniques. The code is written anew for
  this program, because cool-retro-term is GPL. See [The picture tube](#the-picture-tube).
- **[Shadertoy](https://www.shadertoy.com)**: four of the shaders that come with it are
  by other people, see [Shadertoy](#shadertoy).

It replaces two earlier, separate screen savers: a Windows port of ASCII Reef, and
*Norrsken* (northern lights). On its first start it takes over the reef's settings and
the picture tube's from Norrsken, if there are any. Norrsken is no longer one of the
animations.

## Install

1. Download `AsciiSS.scr` from
   [Releases](https://github.com/em0g/ascii-scr/releases), or build it yourself (see
   below) and take `dist\AsciiSS.scr`. The file is not signed, so Windows may warn about
   it the first time; then choose **More info → Run anyway**.
2. Right-click `AsciiSS.scr` and choose **Install**. You can also copy the file to
   `C:\Windows\System32` and choose *AsciiSS* under
   **Settings → Personalization → Lock screen → Screen saver**.
3. **Settings…** in the same dialog opens the settings panel. You can also double-click
   `AsciiSS.scr` or run `AsciiSS.scr /c`.

It needs .NET Framework 4.8, which comes with Windows 10 and 11. The picture tube is drawn
by the graphics card with OpenGL 2.1. Without it, the animations are drawn on the
processor, but without the picture tube's effects.

## Animations

| Animation | Settings |
|---|---|
| **Reef**: the coral reef from [ASCII Reef](https://github.com/a0s/ascii-reef) by a0s, with a fish, a crab, an anemone and music | fish, crab, the crab's legs, the fish's lowest level, status line, music and volume |
| **Shadertoy**: any shader from [shadertoy.com](https://www.shadertoy.com), or one of the eight that come with it, drawn in characters (see below) | which shader, all of them in turn, speed, how the characters are chosen, contrast, strength of colors, background |
| **Pipes**: pipes in bright colors that grow through space and turn at right angles, after the 3D Pipes screen saver in Windows 95 | joints (elbows, balls or mixed), pipes at once, speed, turns, thickness, how many pipes before the screen is cleared |

On the **General** page you choose an animation, a random one on each screen,
or that they take turns every few minutes with a fade between them.

## Shadertoy

![A shader drawn in characters](docs/shadertoy.png)

The **Shadertoy** animation runs a shader on the graphics card and draws its picture in
characters, on the picture tube like everything else. Each cell of the grid covers about
4 × 8 pixels of the shader's picture:

- Where the picture has an edge or a line, it becomes the character whose shape is most
  like it, such as `/`, `_`, `(` or `|`. The character takes its color from the light
  part, and the dark part glows behind it.
- Where the light is even, it becomes a character that is as dense as the light is
  bright, from `.` to `@`.
- A character is only changed when another one is clearly better, so that the picture
  does not flicker.

Eight shaders come with it. Four were written for the screen saver: *Shapes* (a ball, a
box and a ring over a chequered floor), *Tunnel*, *Plasma* and *Sea at sunset*. Four are
by other people on Shadertoy and are kept as they
were, in `core/Animations/Shadertoy/Shaders`, with their authors' own words at the top,
or who made them and under what license:

| Shader | By | License |
|---|---|---|
| [The Universe Within](https://www.shadertoy.com/view/lscczl) | Martijn Steinrucken (BigWings) | CC BY-NC-SA 3.0 |
| [Star Nest](https://www.shadertoy.com/view/XlfGRj) | Pablo Roman Andrioli (Kali) | MIT |
| [The Big Bang](https://www.shadertoy.com/view/MdXSzS) | see Shadertoy | CC BY-NC-SA 3.0, Shadertoy's default |
| [1202 B1 (Romanesco)](https://www.shadertoy.com/view/sf2cRK) | metaglsl | CC BY-NC-SA 4.0 |

To add another one the same way: put its code in a `.glsl` file in that folder and a
`Borrowed(...)` line in `Builtin.cs`. A shader with a Buffer A gets a second file with
`-buffer-a` after the name, and `bufferA: true`; every pass reads Buffer A on
`iChannel0`.

### Adding shaders

The panel's **Shadertoy** page has three ways:

- **Fetch from Shadertoy …**: paste the link, for example
  `https://www.shadertoy.com/view/XsXXDn`. It needs an API key of your own, which you get
  at [shadertoy.com/myapps](https://www.shadertoy.com/myapps). The key is stored
  encrypted for your Windows user. The API only hands out shaders that their author has
  set to *Public + API*. Textures the shader reads are fetched with it. Shadertoy may
  also refuse programs like this one; the dialog then answers with 403.
- **Paste code …**: copy the code from the shader's tabs on Shadertoy
  (Image, and Common and Buffer A–D if it has them). The buffers are connected to
  `iChannel0`–`3` in the order A to D, in every pass. Channels without a buffer read
  noise. The shader is tried before it is added, so errors show at once with line
  numbers.
- **Import file …**: Shadertoy's JSON (as the API gives it) or a file
  with the code of the Image pass (`.glsl`, `.frag`, `.txt`).

Shaders are saved as JSON in `%LOCALAPPDATA%\AsciiSS\Shadertoy`, and textures in `media`
under it. **Open the folder** opens it. A texture that is missing is
replaced with noise; put the file in `media` under the same name as on Shadertoy and it is
used.

### What works

Image, Common and Buffer A–D work, and so do textures, all the usual uniforms (`iTime`,
`iResolution`, `iFrame`, `iDate`, `iChannelResolution` and so on; `iMouse` stays at 0) and
buffers that read themselves. Keyboard, sound, microphone, webcam, video, cubemaps and
volume textures are not there; those channels are black. A shader that cannot run shows
the error on the screen and under the list in the panel.

Shadertoy needs OpenGL 3.3. Without it, the animation shows a message instead.

## The settings panel

![The settings panel](docs/panel.png)

- **On the left** are the pages: General, Picture tube with five pages under it, and a
  page for each animation.
- **In the middle** are the settings. Hold the mouse pointer over a setting and it is
  explained at the bottom. Settings that do nothing with the others as they stand are
  grey, for example *Frame shininess* without a frame.
- **On the right** is a preview that shows each change at once, even before you save.
  *Show* chooses which animation it shows.
- **Try full screen** starts the screen saver with the settings in the panel, saved or
  not.
- **Defaults** resets the page you are on. **Apply** saves without closing the panel.

The panel builds itself from the list of settings. A new animation or a new setting thus
gets its page, its controls and its place in the registry without any code in the panel.

## The picture tube

The picture tube has the settings of
[cool-retro-term](https://github.com/Swordfish90/cool-retro-term), with the exceptions
listed below. They apply to every animation.

| Page | Setting | In cool-retro-term | What it does |
|---|---|---|---|
| Effects | Bloom | Bloom | a soft glow around everything that shines |
| | Burn-in | Burn-in | the light lingers in the phosphor after it has moved |
| | Static noise | Static noise | snow in the picture, most in the middle |
| | Jitter | Jitter | the picture trembles point by point |
| | Glow line | Glow line | a bright band that sweeps down the screen |
| | Flickering | Flickering | the brightness flutters |
| | Horizontal sync | Horizontal sync | the picture now and then jerks sideways |
| | RGB shift | RGB shift | red, green and blue slide apart |
| | Ambient light | Ambient light | the room's light reflects in the glass |
| | Frame shininess | Frame shininess | the screen's light reflects in the frame |
| Screen | Brightness | Brightness | |
| | Contrast | Contrast | lower makes the black lighter and the characters fainter |
| | Rasterization | Rasterization | none, scanlines, pixels or subpixels |
| | Frame | Frame size | a frame around the screen |
| | Margin | Frame margin | a dark border between frame and picture |
| | Corner radius | Screen radius | rounded corners |
| Colors | Color | Chroma color | from one color (a green or amber monitor) to the animation's own |
| | Bleaching | Saturation color | pulls the font color toward white |
| | Font color, Background, Frame color | Font, Background, Frame color | |
| Characters | Font | Font | every installed font with characters of equal width |
| | Pixel font | (the low-resolution fonts) | sharp characters of 8 × 16 points |
| | Size, Width, Line spacing | Font scaling, Font width, Line spacing | |
| Performance | Frames per second | Effects FPS | 20, 30 or 60 |
| | Texture quality | Texture quality | the resolution the picture is drawn in |
| | Bloom quality | Bloom quality | |
| | Burn-in quality | Burn-in quality | |

**Left out:**

- **Screen curvature**, as asked.
- **Opacity**: a see-through screen saver would show the desktop and whatever is open on
  it.
- **What only belongs to a terminal window**: a custom command, a blinking cursor, the
  menu bar, scrolling.

cool-retro-term has low-resolution fonts of its own, such as Apple ][ and IBM VGA. They
are not included here. *Pixel font* instead draws the chosen
font sharply at 8 × 16 points.

### Profiles

A profile is a set of picture-tube settings with a name. The ready-made profiles are:

- Standard
- Green phosphor
- Amber
- White phosphor
- Old color TV
- Pixelated
- Clean picture

Up to version 1.2 they had Swedish names, such as *Grön fosfor*; `/profile` still takes
those.

On the **Picture tube** page you choose a profile and then fine-tune it on the pages under
it. **Save as …** saves a profile of your own. **Export …** and **Import …** move a
profile as a JSON file, for example:

```json
{"format":"asciiss-profile","version":1,"name":"My profile",
 "settings":{"bloom":"0.75","fontColor":"#33FF66","chroma":"0","rasterization":"scanlines"}}
```

Settings missing from the file get their default values. What is under *Performance* is
not part of the profiles.

## Build

```powershell
dotnet build -c Release
```

The result is `bin\Release\net48\AsciiSS.exe`, which is copied to `dist\AsciiSS.scr`.

## The command line

The screen saver's own modes are `/s` (full screen), `/p <hwnd>` (the small picture in
the Windows dialog) and `/c` (the panel). `/c /page Effects` opens the panel on a given
page. For trying things out there is also:

```text
AsciiSS.exe /window [1280x800] [/snap out.png seconds] [/silent]    in an ordinary window
AsciiSS.exe /window [1280x800] /record folder from seconds          every frame as a PNG
AsciiSS.exe /frame out.png [1920x1080] [seconds]                    a picture drawn on the CPU
AsciiSS.exe /text [seconds]                                         a picture as text
AsciiSS.exe /list                                                   every setting and its value
```

These four also take the following, which goes on top of the saved settings (`/s` takes
them too):

```text
/anim shadertoy           the animation (reef, shadertoy, pipes), or random or cycle
/profile "Green phosphor" a picture-tube profile
/flat                     the picture tube without its effects
/set tube.bloom=0.8       any setting, as /list shows them; repeat for more
/seed 42                  the same scene every time
```

`/record` saves the frames from a point in time and some seconds on, at as many frames a
second as the picture tube is set to. The clock then goes one frame at a time, however
long drawing and saving take, so that the film runs evenly. With, for example,
`ffmpeg -framerate 30 -i folder\frame-%05d.png film.mp4` the frames become a film. The
clips in the [README at the top of the repository](../README.md) were made that way.

With the environment variable `ASCIISS_CPU=1` everything is drawn on the CPU, to try out
the fallback.

The settings are saved as text in `HKEY_CURRENT_USER\Software\AsciiSS\<section>`. Errors
are written to `%LOCALAPPDATA%\AsciiSS\AsciiSS.log`.

## Adding an animation

The animations are in `core\Animations` at the top of the repository, shared with the
Linux and macOS versions.

1. Make a folder under `core\Animations` with the scene in a namespace of its own. The
   scene draws a grid of characters and light. It implements `IScene`:
   - `Cells` and `Light`: four bytes per cell. `Cells` has the rgb and the character
     (ASCII − 32), `Light` has the light behind the characters.
   - `Apply`: takes in the settings that may change while the scene runs.
   - `Advance`: moves the scene forward in time.
   - `Render`: fills `Cells` and `Light`.
2. Make a class that derives from `Animation` and fills in:
   - `Id`, `Name` and `Description`.
   - `Options`: the settings, such as `Slider`, `Toggle`, `Choice`, `ColorOption` or
     `FontOption`, with `Label`, `Help` and, if needed, `Group` and `EnabledWhen`. A
     `CustomOption` has a control of its own in the panel, like the list of shaders.
   - `Backdrop`: the background behind the characters.
   - `Create`: makes a scene.
   - `Outdated`: says whether the scene must be made anew for new settings.
   - `Started` and `Stopped`: for sound, for example.
3. Add a line to `Animation.All` in `core\Animations\Animation.cs`.

The animation then gets a page of its own in the panel and shows in the preview. It is
saved in the registry, can be chosen with `/anim` and `/set`, and is shown on the picture
tube. On Linux and macOS it is in the settings file and on the command line in the same
way. `core\Animations\Reef\ReefAnimation.cs` is an example to start from.

Sound that is computed as it plays can derive from `SoundStream` in `src\Host`, on Windows
only. It takes
care of playback with fades in and out. The class only needs to fill a buffer with stereo
sound in `Render`. None of the animations uses it at the moment.

## License

MIT. The reef and the music come from ASCII Reef by a0s (MIT), see `LICENSE`. The picture
tube is made after the techniques and settings of cool-retro-term by Filippo Scognamiglio.
cool-retro-term is GPL, so no code is copied from it. Four of the shaders under Shadertoy
have licenses of their own, see the table there. Three of them are CC BY-NC-SA, which
does not allow commercial use.
