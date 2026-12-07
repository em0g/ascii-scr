// What the screen saver knows about an animation: its name, its settings, what lies
// behind its characters and how to make a scene of it.
//
// To add an animation:
//   1. a folder under src\Animations with the scene in its own namespace,
//   2. a class there that derives from Animation and lists the scene's settings,
//   3. a line in Animation.All below.
// The settings panel, the registry, the command line (/anim, /set) and the
// picture tube then work for it without anything more.
using System;
using System.Collections.Generic;
using System.Linq;

namespace AsciiSS
{
    /// <summary>One running animation on one screen: a grid of characters with light behind them.</summary>
    public interface IScene
    {
        int Cols { get; }
        int Rows { get; }
        /// <summary>rgb and a glyph (0 for none, otherwise the ASCII code - 32), 4 bytes per cell, rows from the top</summary>
        byte[] Cells { get; }
        /// <summary>The light behind the characters, rgb in 4 bytes per cell (see <see cref="Backdrop.SquareLight"/>).</summary>
        byte[] Light { get; }
        /// <summary>Seconds since the scene began.</summary>
        float Time { get; }
        /// <summary>How many cells hold a character, for the command line.</summary>
        int CharCount { get; }
        /// <summary>Takes in the settings that may change while it runs; called before every <see cref="Advance"/>.</summary>
        /// <param name="thumbnail">drawn very small, in the preview of the Screen Saver Settings dialog</param>
        void Apply(Values options, bool thumbnail);
        void Advance(float dt);
        /// <summary>Fills <see cref="Cells"/> and <see cref="Light"/>.</summary>
        void Render();
        /// <summary>The characters as plain text.</summary>
        string Text();
    }

    /// <summary>A colour in 0...1.</summary>
    public struct Rgb
    {
        public float R, G, B;
        public Rgb(float r, float g, float b) { R = r; G = g; B = b; }
    }

    /// <summary>What lies behind the characters: a shade from the top of the screen down to
    /// nine tenths of the way, darkened toward the edge, and the scene's light over it.</summary>
    public sealed class Backdrop
    {
        public Rgb Top, Bottom;
        /// <summary>How much darker the edge is, and where the middle of that is, in 0...1 from the top left.</summary>
        public float Vignette = 0.32f, CenterX = 0.5f, CenterY = 0.5f;
        /// <summary>The light is kept as its square root, for more steps in the dark.</summary>
        public bool SquareLight = true;
        public float LightGain = 1;
        /// <summary>Whether the light darkens toward the edge with the rest.</summary>
        public bool LightVignetted = true;
    }

    /// <summary>A kind of animation, with its settings. One instance of each, in <see cref="All"/>.</summary>
    public abstract class Animation
    {
        /// <summary>Short and fixed: the registry key, and the name on the command line.</summary>
        public abstract string Id { get; }
        /// <summary>The name in the settings panel.</summary>
        public abstract string Name { get; }
        /// <summary>A sentence or two for the settings panel.</summary>
        public abstract string Description { get; }
        /// <summary>Its own settings, which the panel shows on its page.</summary>
        public virtual IReadOnlyList<Option> Options => Array.Empty<Option>();
        /// <summary>At least about this many columns and rows on a screen (cells of 1:2), whichever asks for smaller cells.</summary>
        public virtual int MinCols => 128;
        public virtual int MinRows => 72;
        public virtual Backdrop Backdrop { get; } = new Backdrop();

        public abstract IScene Create(int cols, int rows, float cellAspect, ulong seed, Values options);

        /// <summary>Whether the scene must be made anew for these settings, say because something
        /// is set up once when the scene starts.</summary>
        public virtual bool Outdated(IScene scene, Values options) => false;

        /// <summary>A screen of the real screen saver starts showing it (not a preview): for sound and such.</summary>
        public virtual void Started(Values options) { }
        /// <summary>That screen stops showing it, or goes away.</summary>
        public virtual void Stopped() { }
        /// <summary>The screen saver goes away, on the UI thread.</summary>
        public virtual void Leaving() { }

        Section section;
        public Section Section => section ?? (section = new Section(Id, Name, Options));

        public static readonly IReadOnlyList<Animation> All = new Animation[]
        {
            new Reef.ReefAnimation(),
            new Shadertoy.ShadertoyAnimation(),
            new Pipes.PipesAnimation(),
        };

        public static Animation Find(string id) =>
            All.FirstOrDefault(a => string.Equals(a.Id, id, StringComparison.OrdinalIgnoreCase));
    }
}
