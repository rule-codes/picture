#if WebGPU
    public import Picture

    extension Picture.Renderer {
        /// The working parts of the renderer on the browser's GPU through WebGPU, from WebAssembly: its kernels are
        /// Picture Shader's, written in WGSL.
        public enum WebGPU {}
    }
#endif
