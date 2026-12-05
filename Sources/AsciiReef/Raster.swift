import Foundation
import Metal
import simd

/// A corner of a triangle, or a single cell, as the GPU is given it.
struct RasterVtx {
    var x, y, z, lum: Float
    var px, py, pz: Float
    /// material in the low byte, the object above it
    var tag: UInt32
}

private let rasterSource = """
#include <metal_stdlib>
using namespace metal;

struct Vtx { float x, y, z, lum, px, py, pz; uint tag; };
struct Grid { float cols, rows; };

struct VOut {
    float4 pos [[position]];
    float4 attr;
    uint tag [[flat]];
};
struct POut {
    float4 pos [[position]];
    float size [[point_size]];
    float4 attr;
    uint tag [[flat]];
};
struct FOut {
    float4 attr [[color(0)]];
    uint tag [[color(1)]];
};

// w stays 1: what a triangle carries is spread evenly over the grid, not in perspective,
// and the depth is the distance from the eye itself
static float4 place(Vtx p, Grid g) {
    return float4(p.x / g.cols * 2.0 - 1.0, 1.0 - p.y / g.rows * 2.0, p.z / 1024.0, 1.0);
}

vertex VOut cell_tri(uint vid [[vertex_id]], const device Vtx *v [[buffer(0)]], constant Grid &g [[buffer(1)]]) {
    Vtx p = v[vid];
    VOut o;
    o.pos = place(p, g);
    o.attr = float4(p.px, p.py, p.pz, p.lum);
    o.tag = p.tag;
    return o;
}

vertex POut cell_point(uint vid [[vertex_id]], const device Vtx *v [[buffer(0)]], constant Grid &g [[buffer(1)]]) {
    Vtx p = v[vid];
    POut o;
    o.pos = place(p, g);
    o.size = 1.0;
    o.attr = float4(p.px, p.py, p.pz, p.lum);
    o.tag = p.tag;
    return o;
}

fragment FOut cell_fill(VOut in [[stage_in]]) {
    FOut o;
    o.attr = in.attr;
    o.tag = in.tag;
    return o;
}
"""

/// Fills the character grid on the GPU: triangles sampled at cell centres and single cells, depth-tested,
/// each cell keeping the material, the object, the light and the parameters of whatever is nearest in it.
final class Raster {
    /// What every grid shares: made once, the first time a scene is.
    private struct Kit {
        let device: MTLDevice
        let queue: MTLCommandQueue
        let tris: MTLRenderPipelineState
        let points: MTLRenderPipelineState
        let depth: MTLDepthStencilState
    }

    private static let kit: Kit? = {
        guard ProcessInfo.processInfo.environment["ASCII_REEF_RASTER"] != "cpu",
              let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        do {
            let lib = try device.makeLibrary(source: rasterSource, options: nil)
            let d = MTLRenderPipelineDescriptor()
            d.fragmentFunction = lib.makeFunction(name: "cell_fill")
            d.colorAttachments[0].pixelFormat = .rgba32Float
            d.colorAttachments[1].pixelFormat = .r32Uint
            d.depthAttachmentPixelFormat = .depth32Float
            d.vertexFunction = lib.makeFunction(name: "cell_tri")
            d.inputPrimitiveTopology = .triangle
            let tris = try device.makeRenderPipelineState(descriptor: d)
            d.vertexFunction = lib.makeFunction(name: "cell_point")
            d.inputPrimitiveTopology = .point
            let points = try device.makeRenderPipelineState(descriptor: d)
            let dd = MTLDepthStencilDescriptor()
            dd.depthCompareFunction = .less
            dd.isDepthWriteEnabled = true
            guard let depth = device.makeDepthStencilState(descriptor: dd) else { return nil }
            return Kit(device: device, queue: queue, tris: tris, points: points, depth: depth)
        } catch {
            NSLog("AsciiReef: no rasterizer on the GPU: \(error)")
            return nil
        }
    }()

    /// Distances are handed over divided by this: a power of two, so nothing of them is lost.
    static let far: Float = 1024

    /// Triangles and cells waiting to be drawn, in memory the GPU reads as it is.
    struct Pile {
        fileprivate var buffer: MTLBuffer
        private(set) var at: UnsafeMutablePointer<RasterVtx>
        private(set) var room: Int
        var count = 0

        fileprivate init?(_ device: MTLDevice, room: Int) {
            guard let b = device.makeBuffer(length: room * MemoryLayout<RasterVtx>.stride, options: .storageModeShared) else { return nil }
            buffer = b
            at = b.contents().bindMemory(to: RasterVtx.self, capacity: room)
            self.room = room
        }

        /// Makes sure `n` more fit. False when there is no memory for them.
        @inline(__always) mutating func make(room n: Int) -> Bool {
            if count + n <= room { return true }
            return grow(n)
        }

        private mutating func grow(_ n: Int) -> Bool {
            let wider = max(room * 2, count + n)
            guard let b = buffer.device.makeBuffer(length: wider * MemoryLayout<RasterVtx>.stride, options: .storageModeShared) else { return false }
            let to = b.contents().bindMemory(to: RasterVtx.self, capacity: wider)
            to.update(from: at, count: count)
            buffer = b
            at = to
            room = wider
            return true
        }
    }

    var tris: Pile
    var points: Pile

    private let kit: Kit
    private let cols: Int
    private let rows: Int
    private let pass = MTLRenderPassDescriptor()
    private let attrTex: MTLTexture
    private let tagTex: MTLTexture
    private let depthTex: MTLTexture
    private let attrOut: MTLBuffer
    private let tagOut: MTLBuffer
    private let depthOut: MTLBuffer

    /// Nil where there is no GPU to do it; the cells are then filled here.
    init?(cols: Int, rows: Int) {
        guard let kit = Raster.kit else { return nil }
        self.kit = kit
        self.cols = cols
        self.rows = rows
        let device = kit.device
        func target(_ format: MTLPixelFormat) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: cols, height: rows, mipmapped: false)
            d.usage = .renderTarget
            d.storageMode = .private
            return device.makeTexture(descriptor: d)
        }
        let n = cols * rows
        guard let a = target(.rgba32Float), let t = target(.r32Uint), let z = target(.depth32Float),
              let ao = device.makeBuffer(length: n * 16, options: .storageModeShared),
              let to = device.makeBuffer(length: n * 4, options: .storageModeShared),
              let zo = device.makeBuffer(length: n * 4, options: .storageModeShared),
              let tris = Pile(device, room: 48 * 1024), let points = Pile(device, room: 8 * 1024)
        else { return nil }
        attrTex = a
        tagTex = t
        depthTex = z
        attrOut = ao
        tagOut = to
        depthOut = zo
        self.tris = tris
        self.points = points
        pass.colorAttachments[0].texture = a
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[1].texture = t
        pass.colorAttachments[1].loadAction = .clear
        pass.colorAttachments[1].storeAction = .store
        pass.depthAttachment.texture = z
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .store
        pass.depthAttachment.clearDepth = 1
    }

    /// Draws what has been piled up and waits for it. What each cell came to is then in `cells`. False if it could not be drawn.
    func draw() -> Bool {
        defer {
            tris.count = 0
            points.count = 0
        }
        guard let cmd = kit.queue.makeCommandBuffer(), let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return false }
        var grid = (Float(cols), Float(rows))
        enc.setDepthStencilState(kit.depth)
        enc.setVertexBytes(&grid, length: 8, index: 1)
        if tris.count > 0 {
            enc.setRenderPipelineState(kit.tris)
            enc.setVertexBuffer(tris.buffer, offset: 0, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: tris.count)
        }
        if points.count > 0 {
            enc.setRenderPipelineState(kit.points)
            enc.setVertexBuffer(points.buffer, offset: 0, index: 0)
            enc.drawPrimitives(type: .point, vertexStart: 0, vertexCount: points.count)
        }
        enc.endEncoding()
        guard let blit = cmd.makeBlitCommandEncoder() else { return false }
        let all = MTLSize(width: cols, height: rows, depth: 1), from = MTLOrigin(x: 0, y: 0, z: 0), n = cols * rows
        blit.copy(from: attrTex, sourceSlice: 0, sourceLevel: 0, sourceOrigin: from, sourceSize: all,
                  to: attrOut, destinationOffset: 0, destinationBytesPerRow: cols * 16, destinationBytesPerImage: n * 16)
        blit.copy(from: tagTex, sourceSlice: 0, sourceLevel: 0, sourceOrigin: from, sourceSize: all,
                  to: tagOut, destinationOffset: 0, destinationBytesPerRow: cols * 4, destinationBytesPerImage: n * 4)
        blit.copy(from: depthTex, sourceSlice: 0, sourceLevel: 0, sourceOrigin: from, sourceSize: all,
                  to: depthOut, destinationOffset: 0, destinationBytesPerRow: cols * 4, destinationBytesPerImage: n * 4)
        blit.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        return cmd.status == .completed
    }

    /// One entry a cell: parameters and light, the tag (0 where nothing was drawn), the distance over `far`.
    var cells: (attr: UnsafePointer<SIMD4<Float>>, tag: UnsafePointer<UInt32>, depth: UnsafePointer<Float>) {
        let n = cols * rows
        return (UnsafePointer(attrOut.contents().bindMemory(to: SIMD4<Float>.self, capacity: n)),
                UnsafePointer(tagOut.contents().bindMemory(to: UInt32.self, capacity: n)),
                UnsafePointer(depthOut.contents().bindMemory(to: Float.self, capacity: n)))
    }
}
