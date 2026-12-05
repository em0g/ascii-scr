import Foundation
import simd

enum Mat {
    static let empty: UInt8 = 0
    static let direct: UInt8 = 1  // glyph and colour already final
    static let body: UInt8 = 2    // fish skin, shaded later from local coordinates
    static let arm: UInt8 = 3     // anemone tentacle
    static let shell: UInt8 = 4   // crab shell and eyes, shaded later like the fish
    static let limb: UInt8 = 5    // crab legs and claws, outlined like the arms
    static let sand: UInt8 = 6    // the seabed, shaded later from where on it the cell is
    static let wall: UInt8 = 7    // the back of a tank
    static let stone: UInt8 = 9   // a stone that is part of the floor
    static let clam: UInt8 = 10   // a giant clam: its valves and the mantle between them
    static let weed: UInt8 = 11   // a blade of sea grass
}

struct Vtx {
    var s: V3      // column, row, depth
    var lum: Float
    var p: V3      // material parameters, interpolated across the triangle
}

/// Which character continues a stroke running in the given grid direction.
@inline(__always) func strokeGlyph(_ dx: Float, _ dy: Float) -> UInt8 {
    let ax = abs(dx), ay = abs(dy)
    if ay < 0.42 * ax { return ch("-") }
    if ax < 0.42 * ay { return ch("|") }
    return dx * dy < 0 ? ch("/") : ch("\\")
}

/// The character grid everything is drawn into: a depth-buffered
/// rasterizer whose pixels are text cells. Triangles, threads and single
/// characters go to the GPU when there is one (`Raster`) and are in the cells
/// after `flush`; what is written into the cells directly is the floor under them.
final class CellBuffer {
    let cols: Int
    let rows: Int
    let count: Int
    private var raster: Raster?
    /// characters that show only against the floor and the water, put in when everything else is
    private var faint: [(s: V3, g: UInt8, c: V3)] = []

    var depth: [Float]
    var mat: [UInt8]
    var oid: [UInt16]
    var lum: [Float]
    var par: [V3]
    var glyph: [UInt8]
    var color: [V3]

    init(cols: Int, rows: Int) {
        self.cols = cols
        self.rows = rows
        count = cols * rows
        depth = [Float](repeating: .greatestFiniteMagnitude, count: count)
        mat = [UInt8](repeating: 0, count: count)
        oid = [UInt16](repeating: 0, count: count)
        lum = [Float](repeating: 0, count: count)
        par = [V3](repeating: .zero, count: count)
        glyph = [UInt8](repeating: 0, count: count)
        color = [V3](repeating: .zero, count: count)
        raster = Raster(cols: cols, rows: rows)
    }

    func clear() {
        raster?.tris.count = 0
        raster?.points.count = 0
        faint.removeAll(keepingCapacity: true)
        for i in 0..<count {
            depth[i] = .greatestFiniteMagnitude
            mat[i] = 0
            oid[i] = 0
            glyph[i] = 0
            color[i] = .zero
        }
    }

    /// One cell for the GPU: the one the point is in, whatever it carries.
    @inline(__always) private func point(_ r: Raster, _ x: Float, _ y: Float, _ z: Float, _ tag: UInt32, _ lum: Float, _ p: V3) {
        guard r.points.make(room: 1) else { return }
        r.points.at[r.points.count] = RasterVtx(x: x.rounded(.down) + 0.5, y: y.rounded(.down) + 0.5, z: z, lum: lum,
                                                px: p.x, py: p.y, pz: p.z, tag: tag)
        r.points.count += 1
    }

    /// One finished character at a projected point.
    @inline(__always) func plot(_ s: V3, _ g: UInt8, _ c: V3) {
        guard s.x >= 0, s.y >= 0, s.x < Float(cols), s.y < Float(rows) else { return }
        if let r = raster {
            point(r, s.x, s.y, s.z, UInt32(Mat.direct), Float(g), c)
            return
        }
        put(Int(s.y) * cols + Int(s.x), s.z, g, c)
    }

    @inline(__always) private func put(_ i: Int, _ z: Float, _ g: UInt8, _ c: V3) {
        if z >= depth[i] { return }
        depth[i] = z
        mat[i] = Mat.direct
        oid[i] = 0
        glyph[i] = g
        color[i] = c
    }

    /// A character that is seen only where nothing stands behind it: against the floor, the water, or another such.
    func plotFaint(_ s: V3, _ g: UInt8, _ c: V3) {
        guard s.x >= 0, s.y >= 0, s.x < Float(cols), s.y < Float(rows) else { return }
        faint.append((s, g, c))
    }

    /// Everything drawn since `clear` is in the cells after this.
    func flush() {
        if let r = raster, r.tris.count + r.points.count > 0 {
            // a GPU that fails once is not asked again: this frame is without what was drawn, the next are filled here
            if r.draw() { take(r) } else { raster = nil }
        }
        for f in faint {
            let i = Int(f.s.y) * cols + Int(f.s.x)
            let m = mat[i]
            if m == Mat.empty || m == Mat.sand || m == Mat.direct { put(i, f.s.z, f.g, f.c) }
        }
        faint.removeAll(keepingCapacity: true)
    }

    /// What the GPU drew goes in wherever it is nearer than the floor.
    private func take(_ r: Raster) {
        let (attr, tag, far) = r.cells
        for i in 0..<count {
            let t = tag[i]
            if t == 0 { continue }
            let z = far[i] * Raster.far
            if z >= depth[i] { continue }
            let a = attr[i]
            let m = UInt8(truncatingIfNeeded: t)
            depth[i] = z
            mat[i] = m
            oid[i] = UInt16(truncatingIfNeeded: t >> 8)
            if m == Mat.direct {
                glyph[i] = UInt8(a.w)
                color[i] = V3(a.x, a.y, a.z)
            } else {
                lum[i] = a.w
                par[i] = V3(a.x, a.y, a.z)
            }
        }
    }

    /// A stroke between two projected points, drawn with the character that
    /// follows its direction.
    func stroke(_ a: V3, _ b: V3, _ c: V3, glyph g: UInt8 = 0) {
        let dx = b.x - a.x, dy = b.y - a.y
        if !(dx.isFinite && dy.isFinite) { return }
        let span = max(abs(dx), abs(dy))
        if span > 4000 { return }
        let n = max(Int(span.rounded(.up)), 1)
        let gl = g != 0 ? g : strokeGlyph(dx, dy)
        for k in 0...n {
            let t = Float(k) / Float(n)
            plot(V3(a.x + dx * t, a.y + dy * t, a.z + (b.z - a.z) * t), gl, c)
        }
    }

    /// A thin line that belongs to a shaded object (keeps tentacles that are
    /// narrower than one cell from breaking up).
    func thread(_ a: V3, _ b: V3, mat m: UInt8, oid id: UInt16, lumA: Float, lumB: Float, par p: V3) {
        let dx = b.x - a.x, dy = b.y - a.y
        if !(dx.isFinite && dy.isFinite) { return }
        let span = max(abs(dx), abs(dy))
        if span > 4000 { return }
        let n = max(Int(span.rounded(.up)), 1)
        let tag = UInt32(m) | UInt32(id) << 8
        for k in 0...n {
            let t = Float(k) / Float(n)
            let x = a.x + dx * t, y = a.y + dy * t
            guard x >= 0, y >= 0, x < Float(cols), y < Float(rows) else { continue }
            let z = a.z + (b.z - a.z) * t
            if let r = raster {
                point(r, x, y, z, tag, lumA + (lumB - lumA) * t, p)
                continue
            }
            let i = Int(y) * cols + Int(x)
            if z >= depth[i] { continue }
            depth[i] = z
            mat[i] = m
            oid[i] = id
            lum[i] = lumA + (lumB - lumA) * t
            par[i] = p
        }
    }

    /// A filled triangle, sampled at cell centres.
    func tri(_ a: Vtx, _ b: Vtx, _ c: Vtx, mat m: UInt8, oid id: UInt16) {
        let x0 = a.s.x, y0 = a.s.y, x1 = b.s.x, y1 = b.s.y, x2 = c.s.x, y2 = c.s.y
        let area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if !(abs(area) > 1e-5) || !area.isFinite { return }
        let minX = min(x0, min(x1, x2)), maxX = max(x0, max(x1, x2))
        let minY = min(y0, min(y1, y2)), maxY = max(y0, max(y1, y2))
        if maxX < 0 || maxY < 0 || minX > Float(cols) || minY > Float(rows) { return }
        let c0 = max(0, Int((max(minX, -1) - 0.5).rounded(.up)))
        let c1 = min(cols - 1, Int((min(maxX, Float(cols) + 1) - 0.5).rounded(.down)))
        let r0 = max(0, Int((max(minY, -1) - 0.5).rounded(.up)))
        let r1 = min(rows - 1, Int((min(maxY, Float(rows) + 1) - 0.5).rounded(.down)))
        if c0 > c1 || r0 > r1 { return }
        if let g = raster {
            guard g.tris.make(room: 3) else { return }
            let tag = UInt32(m) | UInt32(id) << 8
            let v = g.tris.at + g.tris.count
            v[0] = RasterVtx(x: x0, y: y0, z: a.s.z, lum: a.lum, px: a.p.x, py: a.p.y, pz: a.p.z, tag: tag)
            v[1] = RasterVtx(x: x1, y: y1, z: b.s.z, lum: b.lum, px: b.p.x, py: b.p.y, pz: b.p.z, tag: tag)
            v[2] = RasterVtx(x: x2, y: y2, z: c.s.z, lum: c.lum, px: c.p.x, py: c.p.y, pz: c.p.z, tag: tag)
            g.tris.count += 3
            return
        }
        let inv = 1 / area
        let e: Float = -1e-4
        for r in r0...r1 {
            let py = Float(r) + 0.5
            for cc in c0...c1 {
                let px = Float(cc) + 0.5
                let w0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) * inv
                let w1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) * inv
                let w2 = 1 - w0 - w1
                if w0 < e || w1 < e || w2 < e { continue }
                let z = w0 * a.s.z + w1 * b.s.z + w2 * c.s.z
                let i = r * cols + cc
                if z >= depth[i] { continue }
                depth[i] = z
                mat[i] = m
                oid[i] = id
                lum[i] = w0 * a.lum + w1 * b.lum + w2 * c.lum
                par[i] = a.p * w0 + b.p * w1 + c.p * w2
            }
        }
    }

    /// Is this cell on the visible rim of its object, and which way does the
    /// rim run? The gradient points into the object.
    @inline(__always) func rim(_ c: Int, _ r: Int) -> (edge: Bool, gx: Float, gy: Float) {
        let i = r * cols + c
        let id = oid[i]
        let z = depth[i]

        @inline(__always) func inside(_ dc: Int, _ dr: Int) -> Float {
            let cc = c + dc, rr = r + dr
            if cc < 0 || rr < 0 || cc >= cols || rr >= rows { return 1 }
            let j = rr * cols + cc
            if oid[j] == id && mat[j] == mat[i] { return 1 }
            // something nearer covers that cell: the rim there is not ours
            if mat[j] != Mat.empty && depth[j] < z - 0.02 { return 1 }
            return 0
        }

        let l = inside(-1, 0), rt = inside(1, 0), u = inside(0, -1), d = inside(0, 1)
        var edge = l == 0 || rt == 0
        if !edge {
            // a flat rim only gets an outline if the shape is thick enough
            // to still have a filling under it
            if u == 0 && d == 0 { return (false, 0, 0) }
            if u == 0 { edge = inside(0, 2) == 1 && inside(0, 3) == 1 }
            if d == 0 { edge = inside(0, -2) == 1 && inside(0, -3) == 1 }
        }
        if !edge { return (false, 0, 0) }
        let ul = inside(-1, -1), ur = inside(1, -1), dl = inside(-1, 1), dr = inside(1, 1)
        let gx = (ur + 2 * rt + dr) - (ul + 2 * l + dl)
        let gy = (dl + 2 * d + dr) - (ul + 2 * u + ur)
        return (true, gx, gy)
    }
}

/// Character for a rim cell given the inward gradient.
@inline(__always) func rimGlyph(_ gx: Float, _ gy: Float, round: Bool) -> UInt8 {
    let tx = -gy, ty = gx
    let ax = abs(tx), ay = abs(ty)
    if ay < 0.42 * ax { return gy > 0 ? ch("-") : ch("_") }
    if ax < 0.42 * ay { return round ? (gx > 0 ? ch("(") : ch(")")) : ch("|") }
    return tx * ty < 0 ? ch("/") : ch("\\")
}
