#if WebGPU
    extension Fixture {
        /// The JavaScript that runs the fixture in deno, to follow `Shader.WebGPU.script` in one file:
        /// `deno run --allow-read --unstable-webgpu fixture.mjs fixture.wasm`. It gives the module a WASI that writes
        /// what the module prints and refuses the rest, runs the fixture, waits for the GPU's pixels and ends with
        /// the count of pictures that did not agree.
        static let runner: Swift.String = #"""
            const adapter = await navigator.gpu.requestAdapter();
            if (!adapter) { console.log("no WebGPU adapter"); Deno.exit(2); }
            const device = await adapter.requestDevice({ requiredLimits: { maxStorageBufferBindingSize: adapter.limits.maxStorageBufferBindingSize, maxBufferSize: adapter.limits.maxBufferSize } });
            device.addEventListener("uncapturederror", (event) => { console.log("GPU error: " + event.error.message); });
            const module = await WebAssembly.compile(await Deno.readFile(Deno.args[0]));
            let instance = null;
            const memory = () => instance.exports.memory;
            const decoder = new TextDecoder();
            let line = "";
            const wasi = {};
            for (const wanted of WebAssembly.Module.imports(module)) {
              if (wanted.module === "wasi_snapshot_preview1") wasi[wanted.name] = () => 52;
            }
            Object.assign(wasi, {
              fd_write(fd, vectors, count, written) {
                const view = new DataView(memory().buffer);
                let total = 0;
                for (let index = 0; index < count; index++) {
                  const pointer = view.getUint32(vectors + index * 8, true), length = view.getUint32(vectors + index * 8 + 4, true);
                  line += decoder.decode(new Uint8Array(memory().buffer, pointer, length));
                  total += length;
                }
                const lines = line.split("\n");
                line = lines.pop();
                for (const whole of lines) console.log(whole);
                view.setUint32(written, total, true);
                return 0;
              },
              random_get(pointer, length) { crypto.getRandomValues(new Uint8Array(memory().buffer, pointer, length)); return 0; },
              clock_time_get(clock, precision, result) { new DataView(memory().buffer).setBigUint64(result, BigInt(Math.round(performance.now() * 1e6)), true); return 0; },
              environ_sizes_get(count, size) { const view = new DataView(memory().buffer); view.setUint32(count, 0, true); view.setUint32(size, 0, true); return 0; },
              environ_get() { return 0; },
              args_sizes_get(count, size) { const view = new DataView(memory().buffer); view.setUint32(count, 0, true); view.setUint32(size, 0, true); return 0; },
              args_get() { return 0; },
              fd_fdstat_get(fd, result) { if (fd > 2) return 8; new Uint8Array(memory().buffer, result, 24).fill(0); new DataView(memory().buffer).setUint8(result, 2); return 0; },
              fd_prestat_get() { return 8; },
              proc_exit(code) { Deno.exit(code); },
            });
            const gpu = webgpu(device, null, () => instance.exports);
            instance = await WebAssembly.instantiate(module, { wasi_snapshot_preview1: wasi, shader_webgpu: gpu.imports });
            instance.exports._initialize();
            const started = performance.now();
            if (!instance.exports.picture_webgpu_fixture_run()) { console.log("no context"); Deno.exit(2); }
            await gpu.ready();
            console.log("kernels compiled after " + Math.round(performance.now() - started) + " ms");
            while (instance.exports.picture_webgpu_fixture_waiting() > 0) await new Promise((resolve) => setTimeout(resolve, 20));
            const failed = instance.exports.picture_webgpu_fixture_failed();
            console.log("done after " + Math.round(performance.now() - started) + " ms");
            Deno.exit(failed === 0 ? 0 : 1);
            """#
    }
#endif
