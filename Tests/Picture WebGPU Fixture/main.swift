#if WebGPU && !os(WASI)
    import Shader
    import Shader_WebGPU

    print(Shader.WebGPU.script)
    print(Fixture.runner)
#endif
