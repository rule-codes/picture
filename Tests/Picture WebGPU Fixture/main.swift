// Built for WebAssembly as a reactor, this file's code never runs: the page calls the exports of `Fixture`. Built for
// anything else, it writes the script that runs the fixture in deno: `Shader.WebGPU.script` and the runner after it.
#if WebGPU && !os(WASI)
    import Shader
    import Shader_WebGPU

    print(Shader.WebGPU.script)
    print(Fixture.runner)
#endif
