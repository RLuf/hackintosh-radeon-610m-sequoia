// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
// Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
// metal-bench: compute load to measure the GPU clock by timing.
// Usage: metal-bench [repetitions=20] [iterations per element=2048]
// Each element does `iter` chained FMAs (2 FLOPs each) over 1M floats; measures the GPU time of each dispatch.
import Metal
import Foundation

let args = CommandLine.arguments
let reps = args.count > 1 ? Int(args[1]) ?? 20 : 20
let iter = args.count > 2 ? Int(args[2]) ?? 2048 : 2048
let n = 1 << 20

guard let dev = MTLCreateSystemDefaultDevice() else { print("ERROR: no Metal device (boot without acceleration?)"); exit(1) }
print("device: \(dev.name)")
let src = """
#include <metal_stdlib>
using namespace metal;
kernel void fma_loop(device float *b [[buffer(0)]], constant uint &iter [[buffer(1)]], uint i [[thread_position_in_grid]]) {
    float x = b[i], y = 1.0001f, z = 0.9999f;
    for (uint k = 0; k < iter; k++) { x = fma(x, y, z); y = fma(y, z, x * 1e-7f); }
    b[i] = x + y;
}
"""
do {
    let lib = try dev.makeLibrary(source: src, options: nil)
    let pso = try dev.makeComputePipelineState(function: lib.makeFunction(name: "fma_loop")!)
    guard let q = dev.makeCommandQueue(),
          let buf = dev.makeBuffer(length: n * 4, options: .storageModeShared) else { print("ERROR: queue/buffer"); exit(1) }
    var it = UInt32(iter)
    let flops = Double(n) * Double(iter) * 4.0  // 2 FMAs per loop = 4 FLOPs
    var tempos: [Double] = []
    for r in 0..<reps {
        guard let cb = q.makeCommandBuffer(), let enc = cb.makeComputeCommandEncoder() else { print("ERROR: cb"); exit(1) }
        enc.setComputePipelineState(pso)
        enc.setBuffer(buf, offset: 0, index: 0)
        enc.setBytes(&it, length: 4, index: 1)
        let tg = min(pso.maxTotalThreadsPerThreadgroup, 256)
        enc.dispatchThreads(MTLSize(width: n, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: tg, height: 1, depth: 1))
        enc.endEncoding()
        let t0 = Date()
        cb.commit()
        cb.waitUntilCompleted()
        let parede = Date().timeIntervalSince(t0) * 1000
        let gpu = (cb.gpuEndTime - cb.gpuStartTime) * 1000
        if cb.status != .completed { print("ERROR: status \(cb.status.rawValue) \(String(describing: cb.error))"); exit(2) }
        let ms = gpu > 0 ? gpu : parede
        tempos.append(ms)
        print(String(format: "rep %2d: gpu %.2f ms (wall %.2f ms), %.2f GFLOPS", r + 1, gpu, parede, flops / (ms / 1000) / 1e9))
    }
    let ord = tempos.sorted()
    let med = ord[ord.count / 2]
    print(String(format: "SUMMARY: %d reps, %d iter, median %.2f ms = %.2f GFLOPS, best %.2f ms", reps, iter, med, flops / (med / 1000) / 1e9, ord[0]))
} catch { print("ERROR: \(error)"); exit(1) }
