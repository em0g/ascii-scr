// 3D Pipes, after the OpenGL screen saver that came with Windows NT 3.5 and Windows 95:
// pipes in bright colours grow through a grid in space, turn at right angles, and when
// enough of them fill the screen it is cleared and they begin again.
using System;
using System.Collections.Generic;

namespace AsciiSS.Pipes
{
    public sealed class PipesAnimation : Animation
    {
        public override string Id => "pipes";
        public override string Name => "Pipes";
        public override string Description =>
            "Pipes in bright colours grow through space and turn at right angles, until the screen is full "
            + "and it starts over. After the 3D Pipes screen saver in Windows 95.";

        static readonly Option[] options =
        {
            new Choice
            {
                Key = "joints", Label = "Joints", Value = "mixed",
                Items = new[] { ("elbows", "Elbows"), ("balls", "Balls"), ("mixed", "Mixed") },
                Help = "What a pipe has where it turns: a smooth elbow, a ball, or either one at random. "
                    + "With Mixed, something else may now and then turn up in a joint.",
            },
            new Slider
            {
                Key = "count", Label = "Pipes at once", Min = 1, Max = 6, Step = 1, Value = 2,
                Show = v => Math.Round(v).ToString(),
                Help = "How many pipes grow at the same time.",
            },
            new Slider
            {
                Key = "speed", Label = "Speed", Value = 0.4f, Low = "slow", High = "fast",
                Help = "How fast the pipes grow.",
            },
            new Slider
            {
                Key = "turns", Label = "Turns", Value = 0.35f, Low = "mostly straight", High = "winding",
                Help = "How often a pipe turns when it could go on straight ahead.",
            },
            new Slider
            {
                Key = "thickness", Label = "Thickness", Min = 0.1f, Max = 0.35f, Value = 0.21f,
                Show = v => Math.Round(v / 0.21f * 100) + " %",
                Help = "How thick the pipes are, next to the distance between two joints. The screen starts over when it changes.",
            },
            new Slider
            {
                Key = "pipes", Label = "Clear after", Min = 4, Max = 60, Step = 1, Value = 18,
                Show = v => Math.Round(v) + " pipes",
                Help = "How many pipes are drawn before the screen is cleared and it begins again. "
                    + "It is also cleared when there is no more room.",
            },
        };

        public override IReadOnlyList<Option> Options => options;
        public override int MinCols => 128;
        public override int MinRows => 64;

        // black, as on the desktop of the time, with a soft light from the pipes
        public override Backdrop Backdrop { get; } = new Backdrop
        {
            Top = new Rgb(0.006f, 0.006f, 0.010f),
            Bottom = new Rgb(0.002f, 0.002f, 0.004f),
            Vignette = 0.3f,
            SquareLight = false, LightGain = 0.30f, LightVignetted = false,
        };

        public override IScene Create(int cols, int rows, float cellAspect, ulong seed, Values options) =>
            new PipesScene(cols, rows, cellAspect, seed, options.Float("thickness"));

        public override bool Outdated(IScene scene, Values options) =>
            scene is PipesScene p && Math.Abs(p.Thickness - options.Float("thickness")) > 1e-4f;
    }
}
