// The command line on Linux (and on macOS for the modes without a window).
#if !SAVER_LIB
using System;
using System.IO;
using System.Linq;

namespace AsciiSS
{
    static class Program
    {
        const string Help =
@"ASCII screen saver {0}: animations drawn in characters, on a picture tube.

  asciiss                          full screen, until a key, a click or the mouse moves
  asciiss -window [1280x720]       in a window; Esc or q closes it
  asciiss -root                    on the root window, as XScreenSaver runs it
  asciiss -window-id 0x2a00007     in someone else's window

On macOS the screen saver is ASCII Screen Saver.saver, and asciiss draws it with no
window, into a picture: asciiss -snap out.png 5 [1280x720] [-software]. That needs nobody
at the screen; -software asks for Apple's software renderer, as over ssh.

  asciiss frame out.png [1920x1080] [seconds]    a frame drawn on the CPU, to a PNG
  asciiss text [seconds]                         a frame as plain text
  asciiss list                                   every setting, its value and what it can be
  asciiss config                                 where the settings file is (made if missing)

With any of them:

  -anim reef|shadertoy|pipes|random|cycle    the animation
  -profile ""Green phosphor""                  a picture-tube profile (list shows them)
  -flat                                      the picture tube without its effects
  -set tube.bloom=0.8                        any setting, as list shows them; again for more
  -seed 42                                   the same scene each time
  -silent                                    no music
  -snap out.png [seconds]                    with -window (or on macOS): write the screen to a PNG and quit
  -record folder [from] [seconds]            the same, every frame for a while

The settings are in {1}
and the log in {2}.
";

        static int Main(string[] args)
        {
            UnixPlatform.Install();
            string mode = args.Length > 0 && !args[0].StartsWith("-") ? args[0].ToLowerInvariant() : null;
            try
            {
                switch (mode)
                {
                    case null:
                        var run = new[] { "run" }.Concat(args).ToArray();
                        return UnixPlatform.Mac ? Offscreen.Run(run) : X11Host.Run(run);
                    case "frame":
                        Log.Echo = true;
                        return CommandLine.Frame(args);
                    case "text":
                        return CommandLine.Text(args);
                    case "list":
                        return CommandLine.List(args);
                    case "config":
                        return Config(args);
                    case "help":
                        Console.Out.Write(string.Format(Help, Platform.Version, UnixPlatform.SettingsFile, Path.Combine(Platform.DataFolder, "AsciiSS.log")));
                        return 0;
                    default:
                        Console.Error.WriteLine("asciiss: no mode \"" + args[0] + "\"; see asciiss help");
                        return 2;
                }
            }
            catch (ArgumentException e)
            {
                Console.Error.WriteLine("asciiss: " + e.Message);
                return 2;
            }
        }

        /// <summary>The settings file's path, written with every setting first if it is not there.</summary>
        static int Config(string[] args)
        {
            string path = UnixPlatform.SettingsFile;
            if (!File.Exists(path))
            {
                AsciiSS.Config.Load().Save();
                Console.Error.WriteLine("wrote every setting to it");
            }
            Console.Out.WriteLine(path);
            return 0;
        }
    }
}
#endif
