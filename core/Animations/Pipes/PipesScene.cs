// The pipes in space, and the pass that turns them into characters.
//
// The pipes grow along the lines of a grid of joints, seen in perspective by a camera that
// stands still. Nothing that is drawn ever moves, so each piece is ray traced once, when
// it grows, into a buffer of samples (2 x 4 per cell, with depth); each frame the samples
// become characters. A cell the pipe covers gets a character as dense as its light, and a
// cell on the edge of a pipe gets one with the edge's shape, such as / or _.
using System;
using System.Collections.Generic;
using System.Text;

namespace AsciiSS.Pipes
{
    struct V
    {
        public float X, Y, Z;
        public V(float x, float y, float z) { X = x; Y = y; Z = z; }
        public static V operator +(V a, V b) => new V(a.X + b.X, a.Y + b.Y, a.Z + b.Z);
        public static V operator -(V a, V b) => new V(a.X - b.X, a.Y - b.Y, a.Z - b.Z);
        public static V operator *(V a, float k) => new V(a.X * k, a.Y * k, a.Z * k);
        public static V operator /(V a, V b) => new V(a.X / b.X, a.Y / b.Y, a.Z / b.Z);
        public static float Dot(V a, V b) => a.X * b.X + a.Y * b.Y + a.Z * b.Z;
        public float this[int i] => i == 0 ? X : i == 1 ? Y : Z;
        public V Norm() { float l = (float)Math.Sqrt(Dot(this, this)); return l > 0 ? this * (1 / l) : this; }
    }

    public sealed class PipesScene : IScene
    {
        const int SX = 2, SY = 4;
        static readonly int[] DX = { 1, -1, 0, 0, 0, 0 }, DY = { 0, 0, 1, -1, 0, 0 }, DZ = { 0, 0, 0, 0, 1, -1 };

        static readonly V[] Palette =
        {
            new V(0.95f, 0.16f, 0.12f), new V(0.18f, 0.85f, 0.22f), new V(0.22f, 0.38f, 1.00f),
            new V(1.00f, 0.84f, 0.12f), new V(0.12f, 0.85f, 0.95f), new V(0.92f, 0.22f, 0.85f),
            new V(1.00f, 0.50f, 0.10f), new V(0.88f, 0.88f, 0.90f), new V(0.60f, 0.30f, 1.00f),
        };

        static readonly V LightDir = new V(-0.45f, 0.65f, 0.62f).Norm();

        public readonly float Thickness;
        readonly int cols, rows, sw, sh;
        readonly float aspect, W, H, f;
        readonly V cam;
        readonly int nx, ny, nz;
        readonly float tNear, tFar;

        readonly V[] dirs;
        readonly float[] depth;
        readonly V[] color;
        readonly float[] lum;
        readonly bool[] taken;
        readonly byte[] glyphs;
        readonly V[] glowA, glowB;

        public byte[] Cells { get; }
        public byte[] Light { get; }
        public int Cols => cols;
        public int Rows => rows;
        public float Time { get; private set; }
        public int CharCount { get; private set; }

        sealed class Pipe
        {
            public int X, Y, Z, Dir;
            public float P;
            public V Color;
            public bool Alive;
        }

        readonly List<Pipe> pipes = new List<Pipe>();
        ulong rng;
        int started, lastColor = -1;
        float fade = 1;
        bool clearing;

        // settings
        string joints = "mixed";
        int count = 2, clearAfter = 18;
        float speed = 0.4f, turns = 0.35f;

        public PipesScene(int cols, int rows, float cellAspect, ulong seed, float thickness)
        {
            this.cols = Math.Max(cols, 8);
            this.rows = Math.Max(rows, 4);
            aspect = cellAspect;
            Thickness = thickness;
            rng = seed == 0 ? 0x9E3779B97F4A7C15UL : seed;
            sw = this.cols * SX;
            sh = this.rows * SY;
            W = this.cols;
            H = this.rows * aspect;

            // about ten joints from the top of the screen to the bottom
            ny = 10;
            nx = Math.Max(4, (int)Math.Round(ny * W / H));
            nz = 10;
            float camZ = ny * 1.5f;
            cam = new V(0, 0, camZ);
            f = H * camZ / (ny * 1.12f);
            tNear = camZ - nz / 2f;
            tFar = camZ + nz / 2f;

            dirs = new V[sw * sh];
            for (int gy = 0; gy < sh; gy++)
            {
                for (int gx = 0; gx < sw; gx++)
                {
                    float px = (gx + 0.5f) / SX, py = (gy + 0.5f) / SY * aspect;
                    dirs[gy * sw + gx] = new V((px - W / 2) / f, -(py - H / 2) / f, -1).Norm();
                }
            }
            depth = new float[sw * sh];
            color = new V[sw * sh];
            lum = new float[sw * sh];
            taken = new bool[nx * ny * nz];
            glyphs = new byte[this.cols * this.rows];
            glowA = new V[this.cols * this.rows];
            glowB = new V[this.cols * this.rows];
            Cells = new byte[this.cols * this.rows * 4];
            Light = new byte[this.cols * this.rows * 4];
            Clear();
        }

        public void Apply(Values o, bool thumbnail)
        {
            joints = o.Text("joints");
            count = (int)Math.Round(o.Float("count"));
            speed = o.Float("speed");
            turns = o.Float("turns");
            clearAfter = (int)Math.Round(o.Float("pipes"));
        }

        // ---------- growing ----------

        ulong Next()
        {
            rng ^= rng << 13;
            rng ^= rng >> 7;
            rng ^= rng << 17;
            return rng;
        }

        float Rand() => (Next() >> 40) / (float)(1UL << 24);
        int Rand(int n) => (int)(Next() % (ulong)n);

        bool Inside(int x, int y, int z) => x >= 0 && y >= 0 && z >= 0 && x < nx && y < ny && z < nz;
        int Index(int x, int y, int z) => (z * ny + y) * nx + x;
        bool Free(int x, int y, int z) => Inside(x, y, z) && !taken[Index(x, y, z)];

        V Pos(int x, int y, int z) => new V(x - (nx - 1) / 2f, y - (ny - 1) / 2f, z - (nz - 1) / 2f);

        void Clear()
        {
            for (int i = 0; i < depth.Length; i++) depth[i] = float.MaxValue;
            Array.Clear(taken, 0, taken.Length);
            pipes.Clear();
            started = 0;
            fade = 1;
            clearing = false;
        }

        readonly List<int> free = new List<int>(6);

        void FreeDirs(int x, int y, int z)
        {
            free.Clear();
            for (int d = 0; d < 6; d++)
            {
                if (Free(x + DX[d], y + DY[d], z + DZ[d])) free.Add(d);
            }
        }

        bool Start()
        {
            for (int tries = 0; tries < 60; tries++)
            {
                int x = Rand(nx), y = Rand(ny), z = Rand(nz);
                if (!Free(x, y, z)) continue;
                FreeDirs(x, y, z);
                if (free.Count == 0) continue;
                int d = free[Rand(free.Count)];
                int c;
                do c = Rand(Palette.Length); while (c == lastColor);
                lastColor = c;
                var p = new Pipe { X = x, Y = y, Z = z, Dir = d, Color = Palette[c], Alive = true };
                taken[Index(x, y, z)] = true;
                taken[Index(x + DX[d], y + DY[d], z + DZ[d])] = true;
                pipes.Add(p);
                started++;
                Sphere(Pos(x, y, z), Thickness, p.Color);
                return true;
            }
            return false;
        }

        void Grow(Pipe p, float d)
        {
            while (d > 0 && p.Alive)
            {
                float step = Math.Min(d, 1 - p.P);
                Cylinder(p, p.P, p.P + step);
                p.P += step;
                d -= step;
                if (p.P < 1) break;

                p.X += DX[p.Dir];
                p.Y += DY[p.Dir];
                p.Z += DZ[p.Dir];
                p.P = 0;
                FreeDirs(p.X, p.Y, p.Z);
                V at = Pos(p.X, p.Y, p.Z);
                if (free.Count == 0)
                {
                    Sphere(at, Thickness, p.Color);
                    p.Alive = false;
                    break;
                }
                bool straight = free.Contains(p.Dir);
                int nd = p.Dir;
                if (!straight || Rand() < turns * 0.6f)
                {
                    var turnsTo = new List<int>(free);
                    turnsTo.Remove(p.Dir);
                    if (turnsTo.Count > 0) nd = turnsTo[Rand(turnsTo.Count)];
                }
                if (nd != p.Dir) Joint(at, p.Color, p.Dir, nd);
                p.Dir = nd;
                taken[Index(p.X + DX[nd], p.Y + DY[nd], p.Z + DZ[nd])] = true;
            }
        }

        void Joint(V at, V c, int from, int to)
        {
            string kind = joints;
            if (kind == "mixed")
            {
                if (Rand() < 1 / 40f)
                {
                    Teapot(at, c, from, to);
                    return;
                }
                kind = Rand() < 0.5f ? "balls" : "elbows";
            }
            Sphere(at, Thickness * (kind == "balls" ? 1.55f : 1.0f), c);
        }

        /// <summary>The one from Utah, made of a few round shapes, turned to face along the pipe.</summary>
        void Teapot(V at, V c, int from, int to)
        {
            float s = 0.5f;
            // the spout points the way the pipe goes on, when that is sideways
            int a = to / 2 == 1 ? from : to;
            float sign = a % 2 == 0 ? 1 : -1;
            bool alongX = a / 2 == 0;
            V Off(float u, float y) => alongX ? new V(u * sign, y, 0) : new V(0, y, u * sign);

            Ellipsoid(at, new V(s, s * 0.72f, s), c);
            Ellipsoid(at + Off(0, s * 0.68f), new V(s * 0.55f, s * 0.14f, s * 0.55f), c);
            Ellipsoid(at + Off(0, s * 0.86f), new V(s * 0.13f, s * 0.13f, s * 0.13f), c);
            for (int i = 0; i <= 6; i++)
            {
                float t = i / 6f;
                float r = s * (0.2f - 0.08f * t);
                Ellipsoid(at + Off(s * (0.8f + 0.55f * t), s * (-0.15f + 0.75f * t * t)), new V(r, r, r), c);
            }
            for (int i = 0; i <= 8; i++)
            {
                float ang = (float)(-Math.PI / 2 + Math.PI * i / 8);
                float r = s * 0.1f;
                Ellipsoid(at + Off(-s * (0.9f + 0.38f * (float)Math.Cos(ang)), s * 0.42f * (float)Math.Sin(ang)), new V(r, r, r), c);
            }
        }

        public void Advance(float dt)
        {
            dt = Math.Min(dt, 0.1f);
            Time += dt;
            if (clearing)
            {
                fade -= dt / 1.2f;
                if (fade <= 0) Clear();
                return;
            }
            pipes.RemoveAll(p => !p.Alive);
            while (pipes.Count < count && started < clearAfter && Start()) { }
            if (pipes.Count == 0)
            {
                clearing = true;
                return;
            }
            float nodes = (2 + 18 * speed * speed) * dt;
            foreach (var p in pipes) Grow(p, nodes);
        }

        // ---------- ray tracing into the samples ----------

        (float x, float y) Project(V p)
        {
            V r = p - cam;
            float k = f / -r.Z;
            return (W / 2 + r.X * k, H / 2 - r.Y * k);
        }

        bool Box(V lo, V hi, out int gx0, out int gx1, out int gy0, out int gy1)
        {
            float x0 = float.MaxValue, x1 = float.MinValue, y0 = float.MaxValue, y1 = float.MinValue;
            for (int i = 0; i < 8; i++)
            {
                var (x, y) = Project(new V((i & 1) != 0 ? hi.X : lo.X, (i & 2) != 0 ? hi.Y : lo.Y, (i & 4) != 0 ? hi.Z : lo.Z));
                x0 = Math.Min(x0, x); x1 = Math.Max(x1, x);
                y0 = Math.Min(y0, y); y1 = Math.Max(y1, y);
            }
            gx0 = Math.Max(0, (int)Math.Floor(x0 * SX - 0.5f));
            gx1 = Math.Min(sw - 1, (int)Math.Ceiling(x1 * SX - 0.5f));
            gy0 = Math.Max(0, (int)Math.Floor(y0 / aspect * SY - 0.5f));
            gy1 = Math.Min(sh - 1, (int)Math.Ceiling(y1 / aspect * SY - 0.5f));
            return gx0 <= gx1 && gy0 <= gy1;
        }

        void Shade(int s, float t, V d, V n, V baseColor)
        {
            if (t >= depth[s]) return;
            if (V.Dot(n, d) > 0) n = n * -1;
            float diff = Math.Max(0, V.Dot(n, LightDir));
            V h = (LightDir - d).Norm();
            float spec = (float)Math.Pow(Math.Max(0, V.Dot(n, h)), 28) * 0.75f;
            float fog = 1 - 0.45f * Math.Min(1, Math.Max(0, (t - tNear) / (tFar - tNear)));
            float i = (0.16f + 0.84f * diff) * fog;
            depth[s] = t;
            lum[s] = i + spec * fog;
            float k = 0.3f + 0.7f * i;
            float w = spec * fog;
            color[s] = new V(baseColor.X * k + w, baseColor.Y * k + w, baseColor.Z * k + w);
        }

        void Sphere(V c, float r, V col) => Ellipsoid(c, new V(r, r, r), col);

        void Ellipsoid(V c, V radii, V col)
        {
            if (!Box(c - radii, c + radii, out int gx0, out int gx1, out int gy0, out int gy1)) return;
            V o = (cam - c) / radii;
            V r2 = new V(radii.X * radii.X, radii.Y * radii.Y, radii.Z * radii.Z);
            for (int gy = gy0; gy <= gy1; gy++)
            {
                for (int gx = gx0; gx <= gx1; gx++)
                {
                    int s = gy * sw + gx;
                    V d = dirs[s];
                    V e = d / radii;
                    float a = V.Dot(e, e), b = 2 * V.Dot(o, e), cc = V.Dot(o, o) - 1;
                    float disc = b * b - 4 * a * cc;
                    if (disc < 0) continue;
                    float t = (-b - (float)Math.Sqrt(disc)) / (2 * a);
                    if (t <= 0 || t >= depth[s]) continue;
                    V p = cam + d * t;
                    V n = ((p - c) / r2).Norm();
                    Shade(s, t, d, n, col);
                }
            }
        }

        /// <summary>The part of the pipe's current length between p0 and p1, as an open cylinder along an axis.</summary>
        void Cylinder(Pipe pipe, float p0, float p1)
        {
            int axis = pipe.Dir / 2;
            float sign = pipe.Dir % 2 == 0 ? 1 : -1;
            V start = Pos(pipe.X, pipe.Y, pipe.Z);
            V step = new V(DX[pipe.Dir], DY[pipe.Dir], DZ[pipe.Dir]);
            V a = start + step * p0, b = start + step * p1;
            float r = Thickness;
            V lo = new V(Math.Min(a.X, b.X) - r, Math.Min(a.Y, b.Y) - r, Math.Min(a.Z, b.Z) - r);
            V hi = new V(Math.Max(a.X, b.X) + r, Math.Max(a.Y, b.Y) + r, Math.Max(a.Z, b.Z) + r);
            if (!Box(lo, hi, out int gx0, out int gx1, out int gy0, out int gy1)) return;
            int u = (axis + 1) % 3, v = (axis + 2) % 3;
            float lo1 = Math.Min(a[axis], b[axis]) - 0.002f, hi1 = Math.Max(a[axis], b[axis]) + 0.002f;
            float ou = cam[u] - start[u], ov = cam[v] - start[v];
            for (int gy = gy0; gy <= gy1; gy++)
            {
                for (int gx = gx0; gx <= gx1; gx++)
                {
                    int s = gy * sw + gx;
                    V d = dirs[s];
                    float du = d[u], dv = d[v];
                    float qa = du * du + dv * dv;
                    if (qa < 1e-9f) continue;
                    float qb = 2 * (ou * du + ov * dv), qc = ou * ou + ov * ov - r * r;
                    float disc = qb * qb - 4 * qa * qc;
                    if (disc < 0) continue;
                    float t = (-qb - (float)Math.Sqrt(disc)) / (2 * qa);
                    if (t <= 0 || t >= depth[s]) continue;
                    float along = cam[axis] + d[axis] * t;
                    if (along < lo1 || along > hi1) continue;
                    float nu = ou + du * t, nv = ov + dv * t;
                    V nrm = axis == 0 ? new V(0, nu, nv) : axis == 1 ? new V(nv, 0, nu) : new V(nu, nv, 0);
                    Shade(s, t, d, nrm.Norm(), pipe.Color);
                }
            }
        }

        // ---------- characters ----------

        const string Ramp = ".:-=+*#%@";

        static byte G(char c) => (byte)c;

        public void Render()
        {
            int n = cols * rows;
            int chars = 0;
            float k = clearing ? Math.Max(0, fade) : 1;
            for (int r = 0; r < rows; r++)
            {
                for (int c = 0; c < cols; c++)
                {
                    int cell = r * cols + c;
                    int covered = 0;
                    float sl = 0, mx = 0, my = 0;
                    V sc = default;
                    for (int j = 0; j < SY; j++)
                    {
                        for (int i = 0; i < SX; i++)
                        {
                            int s = (r * SY + j) * sw + c * SX + i;
                            if (depth[s] == float.MaxValue) continue;
                            covered++;
                            sl += lum[s];
                            sc = sc + color[s];
                            mx += (i + 0.5f) / SX - 0.5f;
                            my += ((j + 0.5f) / SY - 0.5f) * aspect;
                        }
                    }
                    byte g = 0;
                    V col = default;
                    if (covered > 0)
                    {
                        float l = sl / covered;
                        col = sc * (1f / covered);
                        mx /= covered;
                        my /= covered;
                        if (covered >= SX * SY - 2)
                        {
                            int idx = (int)(Math.Min(1, Math.Max(0, (l - 0.12f) / 1.05f)) * (Ramp.Length - 1) + 0.5f);
                            g = G(Ramp[idx]);
                        }
                        else
                        {
                            float ax = Math.Abs(mx), ay = Math.Abs(my);
                            if (ax > ay * 1.4f) g = G('|');
                            else if (ay > ax * 1.4f) g = my > 0 ? (covered >= 3 ? G('_') : G('.')) : (covered >= 3 ? G('"') : G('\''));
                            else g = (mx < 0) == (my < 0) ? G('/') : G('\\');
                            col = col * 0.9f;
                        }
                        chars++;
                    }
                    col = col * k;
                    glyphs[cell] = g;
                    Cells[cell * 4] = B8(col.X);
                    Cells[cell * 4 + 1] = B8(col.Y);
                    Cells[cell * 4 + 2] = B8(col.Z);
                    Cells[cell * 4 + 3] = g > 32 ? (byte)(g - 32) : (byte)0;
                    glowA[cell] = col * (covered / (float)(SX * SY));
                }
            }
            CharCount = chars;
            BlurH(glowA, glowB, 3);
            BlurH(glowB, glowA, 2);
            BlurV(glowA, glowB, 1);
            BlurV(glowB, glowA, 1);
            for (int i = 0; i < n; i++)
            {
                Light[i * 4] = B8(glowA[i].X);
                Light[i * 4 + 1] = B8(glowA[i].Y);
                Light[i * 4 + 2] = B8(glowA[i].Z);
                Light[i * 4 + 3] = 255;
            }
        }

        static byte B8(float x) => (byte)(Math.Min(1, Math.Max(0, x)) * 255);

        void BlurH(V[] src, V[] dst, int rad)
        {
            float k = 1f / (2 * rad + 1);
            for (int r = 0; r < rows; r++)
            {
                int o = r * cols;
                V sum = default;
                for (int c = -rad; c <= rad; c++) sum = sum + src[o + Math.Min(Math.Max(c, 0), cols - 1)];
                for (int c = 0; c < cols; c++)
                {
                    dst[o + c] = sum * k;
                    sum = sum + src[o + Math.Min(c + rad + 1, cols - 1)] - src[o + Math.Max(c - rad, 0)];
                }
            }
        }

        void BlurV(V[] src, V[] dst, int rad)
        {
            float k = 1f / (2 * rad + 1);
            for (int c = 0; c < cols; c++)
            {
                V sum = default;
                for (int r = -rad; r <= rad; r++) sum = sum + src[Math.Min(Math.Max(r, 0), rows - 1) * cols + c];
                for (int r = 0; r < rows; r++)
                {
                    dst[r * cols + c] = sum * k;
                    sum = sum + src[Math.Min(r + rad + 1, rows - 1) * cols + c] - src[Math.Max(r - rad, 0) * cols + c];
                }
            }
        }

        public string Text()
        {
            var sb = new StringBuilder(rows * (cols + 1));
            for (int r = 0; r < rows; r++)
            {
                for (int c = 0; c < cols; c++)
                {
                    byte g = glyphs[r * cols + c];
                    sb.Append(g > 32 ? (char)g : ' ');
                }
                sb.Append('\n');
            }
            return sb.ToString();
        }
    }
}
