// The engine as a library (dotnet publish -p:NativeLib=Shared), for a program that owns the
// view and its OpenGL context and calls these C functions to draw into it: the macOS .saver
// in ../mac, and the KDE Plasma wallpaper in ../kde, which also runs on the lock screen.
// Each call that draws is made with the view's context current, on the thread that draws
// it: the main thread on macOS, Qt's render thread in KDE.
//
//   int   asciiss_start(const char *settingsFolder)       once, before anything else; NULL for the usual folder
//   void *asciiss_create(int thumbnail)                    macOS: an engine for the current context
//   void *asciiss_create_gl(int thumbnail, void *(*proc)(const char *name), int core)
//                                                          an engine for the current context, whose
//                                                          entry points proc looks up; core: OpenGL 3.3 or later
//   int   asciiss_draw(void *engine, int width, int height)   a frame into framebuffer 0
//   int   asciiss_draw_to(void *engine, unsigned framebuffer, int width, int height)
//                                                          a frame into that framebuffer: 1 when drawn,
//                                                          0 when there is nothing to draw yet, -1 when it failed
//   int   asciiss_fps(void *engine)
//   void  asciiss_reload(void *engine)                     after the settings changed
//   void  asciiss_destroy(void *engine)                    with its context current
//   float asciiss_music(void)                              the music's volume, or -1 for none
//   int   asciiss_get(const char *key, char *buffer, int size)
//   int   asciiss_set(const char *key, const char *value)
#if SAVER_LIB
using System;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using AsciiSS.Shadertoy;

namespace AsciiSS
{
    public static unsafe class SaverLibrary
    {
        static bool started;
        static IntPtr openGl;
        static readonly MacMusic Music = new MacMusic();

        sealed class Saver
        {
            public GlRenderer Gl;
            public Engine Engine;
            public int Failures;
        }

        static string Text(byte* s) => s == null ? null : Marshal.PtrToStringUTF8((IntPtr)s);

        /// <summary>The text into the caller's buffer, ended by a zero; how long it is, to ask again with more room.</summary>
        static int Put(string s, byte* buffer, int size)
        {
            byte[] b = Encoding.UTF8.GetBytes(s ?? "");
            if (buffer != null && size > 0)
            {
                int n = Math.Min(b.Length, size - 1);
                Marshal.Copy(b, 0, (IntPtr)buffer, n);
                buffer[n] = 0;
            }
            return b.Length;
        }

        static Saver Of(IntPtr handle) => handle == IntPtr.Zero ? null : GCHandle.FromIntPtr(handle).Target as Saver;

        static IntPtr Proc(string name) => NativeLibrary.TryGetExport(openGl, name, out IntPtr p) ? p : IntPtr.Zero;

        [UnmanagedCallersOnly(EntryPoint = "asciiss_start")]
        public static int Start(byte* settingsFolder)
        {
            try
            {
                if (started) return 1;
                UnixPlatform.Install(Text(settingsFolder));
                if (UnixPlatform.Mac)
                {
                    Platform.Music = Music;
                    openGl = NativeLibrary.Load("/System/Library/Frameworks/OpenGL.framework/OpenGL");
                }
                else
                {
                    // in someone else's process, such as the lock screen's: no X11 context of its
                    // own, and the log on standard error as well, which ends up in the journal
                    Platform.HiddenGl = () => null;
                    Log.Echo = true;
                }
                started = true;
                Log.Write("started " + Platform.Version + " in " + Platform.DataFolder);
                return 1;
            }
            catch (Exception e)
            {
                Log.Write("start: " + e);
                return 0;
            }
        }

        [UnmanagedCallersOnly(EntryPoint = "asciiss_create")]
        public static IntPtr Create(int thumbnail)
        {
            try
            {
                return Make(new GlApi(Proc, true), thumbnail != 0);
            }
            catch (Exception e)
            {
                Log.Write("create: " + e);
                return IntPtr.Zero;
            }
        }

        /// <summary>For a program whose OpenGL is not the system's library, such as Qt's through EGL:
        /// <paramref name="proc"/> looks up each entry point in the context current now.</summary>
        [UnmanagedCallersOnly(EntryPoint = "asciiss_create_gl")]
        public static IntPtr CreateGl(int thumbnail, IntPtr proc, int core)
        {
            if (proc == IntPtr.Zero) return IntPtr.Zero;
            try
            {
                var lookup = (delegate* unmanaged<byte*, IntPtr>)proc;
                IntPtr Find(string name)
                {
                    byte[] z = Encoding.ASCII.GetBytes(name + "\0");
                    fixed (byte* p = z) return lookup(p);
                }
                return Make(new GlApi(Find, core != 0), thumbnail != 0);
            }
            catch (Exception e)
            {
                Log.Write("create: " + e);
                return IntPtr.Zero;
            }
        }

        static IntPtr Make(GlApi api, bool thumbnail)
        {
            var gl = GlRenderer.Create(api, out string why);
            if (gl == null)
            {
                Log.Write("OpenGL will not draw: " + why);
                return IntPtr.Zero;
            }
            var engine = new Engine(Config.Load(), gl) { Thumbnail = thumbnail, Live = !thumbnail };
            Log.Write((thumbnail ? "thumbnail, " : "") + gl.Description);
            // for trying it out (make snap in ../mac): an animation, a scene and a picture of it
            string pin = Environment.GetEnvironmentVariable("ASCIISS_ANIM");
            if (!string.IsNullOrEmpty(pin)) engine.Pin = pin;
            if (ulong.TryParse(Environment.GetEnvironmentVariable("ASCIISS_SEED"), out ulong seed)) engine.Seed = seed;
            string snap = Environment.GetEnvironmentVariable("ASCIISS_SNAP");
            if (!string.IsNullOrEmpty(snap) && !thumbnail)
            {
                engine.SnapPath = snap;
                engine.SnapAfter = 3;
                engine.Snapped = path => Log.Write("wrote " + path + ": " + engine.Showing + ", " + engine.RendererName);
            }
            return GCHandle.ToIntPtr(GCHandle.Alloc(new Saver { Gl = gl, Engine = engine }));
        }

        [UnmanagedCallersOnly(EntryPoint = "asciiss_draw")]
        public static int Draw(IntPtr handle, int width, int height) => Frame(handle, 0, width, height) > 0 ? 1 : 0;

        [UnmanagedCallersOnly(EntryPoint = "asciiss_draw_to")]
        public static int DrawTo(IntPtr handle, uint framebuffer, int width, int height) => Frame(handle, framebuffer, width, height);

        static int Frame(IntPtr handle, uint framebuffer, int width, int height)
        {
            var s = Of(handle);
            if (s == null) return -1;
            try
            {
                var api = s.Gl.Api;
                // the view's framebuffer may be a new one after a resize; and with a screen each
                // on one thread, the shader scenes must draw with this engine's context
                api.Screen = framebuffer;
                GlApi.Current = api;
                return s.Engine.Frame(width, height) ? 1 : 0;
            }
            catch (Exception e)
            {
                // once is enough in the log, not thirty times a second
                if (s.Failures++ < 3) Log.Write("draw: " + e);
                return -1;
            }
        }

        [UnmanagedCallersOnly(EntryPoint = "asciiss_fps")]
        public static int Fps(IntPtr handle) => Of(handle)?.Engine.Fps ?? 30;

        [UnmanagedCallersOnly(EntryPoint = "asciiss_reload")]
        public static void Reload(IntPtr handle)
        {
            var s = Of(handle);
            if (s == null) return;
            try
            {
                s.Engine.Config = Config.Load();
            }
            catch (Exception e)
            {
                Log.Write("reload: " + e.Message);
            }
        }

        [UnmanagedCallersOnly(EntryPoint = "asciiss_destroy")]
        public static void Destroy(IntPtr handle)
        {
            var s = Of(handle);
            if (s == null) return;
            try
            {
                s.Engine.Dispose();
                s.Gl.Dispose();
            }
            catch (Exception e)
            {
                Log.Write("destroy: " + e.Message);
            }
            GCHandle.FromIntPtr(handle).Free();
        }

        [UnmanagedCallersOnly(EntryPoint = "asciiss_music")]
        public static float MusicVolume() => Music.Wanted;

        /// <summary>For the options sheet. A setting as section.key; choices:section.key, its
        /// choices as key TAB label lines; about:section.key, what it is, as name TAB value
        /// lines (kind, label, help, enabled; and min, max and step for a slider);
        /// text:section.key=value, a slider's value as it is shown beside it; profiles, the
        /// picture-tube profiles; shaders, the shaders as id TAB name lines; file, where the
        /// settings are.</summary>
        [UnmanagedCallersOnly(EntryPoint = "asciiss_get")]
        public static int Get(byte* key, byte* buffer, int size)
        {
            try
            {
                return Put(Lookup(Text(key)), buffer, size);
            }
            catch (Exception e)
            {
                Log.Write("get " + Text(key) + ": " + e.Message);
                return -1;
            }
        }

        static string Lookup(string key)
        {
            switch (key)
            {
                case "file":
                    // with every setting in it, to be changed there
                    if (!(Platform.Store is FileStore f)) return "";
                    if (!System.IO.File.Exists(f.Path)) Config.Load().Save();
                    return f.Path;
                case "profiles":
                    return string.Join("\n", Profile.All().Select(p => p.Name));
                case "shaders":
                    return string.Join("\n", Library.All().Select(s => s.Id + "\t" + s.Name));
            }
            int colon = key.IndexOf(':');
            string what = colon > 0 ? key.Substring(0, colon) : "";
            string name = key.Substring(colon + 1), value = null;
            if (what == "text")
            {
                int eq = name.IndexOf('=');
                if (eq < 0) throw new ArgumentException("no value in " + key);
                value = name.Substring(eq + 1);
                name = name.Substring(0, eq);
            }
            var c = Config.Load();
            int dot = name.IndexOf('.');
            Values v = dot > 0 ? c.Find(name.Substring(0, dot)) : null;
            Option o = v?.Section.Find(name.Substring(dot + 1));
            if (o == null) throw new ArgumentException("no setting " + name);
            switch (what)
            {
                case "":
                    return o.Write(v.Get(o.Key));
                case "choices":
                    return o is Choice ch ? string.Join("\n", ch.Items.Select(i => i.Key + "\t" + i.Label)) : "";
                case "about":
                    return About(v, o);
                case "text":
                    return o is Slider s && o.Read(value) is float f ? s.Text(f) : value;
            }
            throw new ArgumentException("no " + what + ": in " + key);
        }

        static string About(Values v, Option o)
        {
            string kind = o switch
            {
                Slider _ => "slider", Toggle _ => "toggle", Choice _ => "choice",
                ColorOption _ => "color", FontOption _ => "font", _ => "text",
            };
            var lines = new System.Collections.Generic.List<string>
            {
                "kind\t" + kind,
                "label\t" + o.Label,
                "help\t" + (o.Help ?? "").Replace('\n', ' ').Replace('\t', ' '),
                "enabled\t" + (o.EnabledWhen == null || o.EnabledWhen(v) ? "1" : "0"),
            };
            if (o is Slider s)
            {
                var inv = System.Globalization.CultureInfo.InvariantCulture;
                lines.Add("min\t" + s.Min.ToString(inv));
                lines.Add("max\t" + s.Max.ToString(inv));
                lines.Add("step\t" + s.Step.ToString(inv));
            }
            return string.Join("\n", lines);
        }

        /// <summary>A setting as section.key, or profile, which sets the picture tube's settings
        /// from the profile with that name. Saved at once.</summary>
        [UnmanagedCallersOnly(EntryPoint = "asciiss_set")]
        public static int Set(byte* key, byte* value)
        {
            string k = Text(key), v = Text(value);
            try
            {
                var c = Config.Load();
                if (k == "profile")
                {
                    var p = Profile.Find(v);
                    if (p == null) return 0;
                    p.ApplyTo(c.Tube);
                }
                else
                {
                    CommandLine.Set(c, k + "=" + v);
                }
                c.Save();
                return 1;
            }
            catch (Exception e)
            {
                Log.Write("set " + k + "=" + v + ": " + e.Message);
                return 0;
            }
        }
    }

    /// <summary>The reef's music is played by the .saver, which asks for the volume wanted on
    /// every frame and fades it in or out itself.</summary>
    sealed class MacMusic : IMusic
    {
        volatile float wanted = -1;

        public float Wanted => wanted;

        public void Start(float volume) => wanted = Math.Max(volume, 0);

        public void Stop(float seconds) => wanted = -1;
    }
}
#endif
