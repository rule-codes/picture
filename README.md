# picture

Use this package when you describe a frame as a value and hand it to something that draws it: flat shapes with fills and strokes, plates with circular or continuous corners, gradients and images, text set in an ink, groups under a transform and a clip, a framing that pans and zooms a picture, layers with opacity, blend modes and...

Class: composition.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/picture", branch: "main")`
- `.product(name: "Picture", package: "picture")`
- `.product(name: "Picture CPU", package: "picture")`, which needs `traits: ["CPU"]` on the `.package` line
- `.product(name: "Picture Coder", package: "picture")`, which needs `traits: ["Coder"]` on the `.package` line
- `.product(name: "Picture Drawing", package: "picture")`, which needs `traits: ["Drawing"]` on the `.package` line
- `.product(name: "Picture Dependency", package: "picture")`
- `.product(name: "Picture Metal", package: "picture")`, which needs `traits: ["Metal"]` on the `.package` line
- `.product(name: "Picture WebGPU", package: "picture")`, which needs `traits: ["WebGPU"]` on the `.package` line
- `.product(name: "Picture PNG", package: "picture")`, which needs `traits: ["PNG"]` on the `.package` line
- `.product(name: "Picture ISO 18004", package: "picture")`, which needs `traits: ["ISO_18004"]` on the `.package` line
- `.product(name: "Picture Store", package: "picture")`
- `.product(name: "Picture Test Support", package: "picture")`

Module `Async` here has the same name as the one of vapor/core; to use both, write:

`.product(name: "Async", package: "core", moduleAliases: ["Async": "VaporAsync"])`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Lazy` here has the same name as the one of guillermomuntaner/Burritos; to use both, write:

`.product(name: "Burritos", package: "Burritos", moduleAliases: ["Lazy": "BurritosLazy"])`

Module `Path` here has the same name as the one of mxcl/path.swift; to use both, write:

`.product(name: "Path", package: "path.swift", moduleAliases: ["Path": "MXPath"])`

Module `Path` here has the same name as the one of mxcl/swift-sh, and no alias is known to build both into one app.

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Picture` (library)
- `Picture CPU` (library)
- `Picture Coder` (library)
- `Picture Drawing` (library)
- `Picture Dependency` (library)
- `Picture Metal` (library)
- `Picture WebGPU` (library)
- `Picture PNG` (library)
- `Picture ISO 18004` (library)
- `Picture Store` (library)
- `Picture Test Support` (library)

## Traits

- `CPU`
- `Coder`
- `Drawing`
- `Metal`
- `WebGPU`
- `PNG`
- `ISO_18004`
- `FileCache`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Picture

- `Picture` (struct)
- `Picture.Clip` (struct)
- `Picture.Color` (struct)
- `Picture.Corners` (enum)
- `Picture.Effect` (enum)
- `Picture.Effect.Blur` (struct)
- `Picture.Effect.Chromatic` (struct)
- `Picture.Effect.Displacement` (struct)
- `Picture.Effect.Displacement.Caches` (struct)
- `Picture.Effect.Grain` (struct)
- `Picture.Effect.Grain.Cell` (typealias)
- `Picture.Effect.Kaleidoscope` (struct)
- `Picture.Effect.Kaleidoscope.Seam` (struct)
- `Picture.Effect.Pixelation` (struct)
- `Picture.Effect.Swirl` (struct)
- `Picture.Effect.Threshold` (struct)
- `Picture.Effect.Zoom` (struct)
- `Picture.Element` (enum)
- `Picture.Exposure` (enum)
- `Picture.Framing` (struct)
- `Picture.Glass` (struct)
- `Picture.Glass.Adaptation` (struct)
- `Picture.Glass.Body` (struct)
- `Picture.Glass.Pane` (struct)
- `Picture.Glass.Pane.Passage` (struct)
- `Picture.Glass.Shading` (struct)
- `Picture.Glass.Shadow` (struct)
- `Picture.Glass.Surface` (enum)
- `Picture.Glass.Trace` (enum)
- `Picture.Glass.Trace.Interface` (struct)
- `Picture.Glass.Trace.Leaf` (struct)
- `Picture.Glass.Trace.Side` (enum)
- `Picture.Glow` (struct)
- `Picture.Gradient` (struct)
- `Picture.Gradient.Ramp` (struct)
- `Picture.Gradient.Stop` (struct)
- `Picture.Group` (struct)
- `Picture.Image` (struct)
- `Picture.Image.Content` (enum)
- `Picture.Image.Drawing` (protocol)
- `Picture.Image.Failure` (struct)
- `Picture.Image.Part` (struct)
- `Picture.Image.Sampler` (struct)
- `Picture.Image.Source` (struct)
- `Picture.Ink` (struct)
- `Picture.Kept` (class)
- `Picture.Layer` (struct)
- `Picture.Making` (struct)
- `Picture.Paint` (enum)
- `Picture.Paint.Linear` (struct)
- `Picture.Paint.Radial` (struct)
- `Picture.Pixel` (typealias)
- `Picture.Plane` (typealias)
- `Picture.Plate` (struct)
- `Picture.Plate.Edge` (struct)
- `Picture.Renderer` (struct)
- `Picture.Renderer.Context` (typealias)
- `Picture.Renderer.Error` (enum)
- `Picture.Renderer.Error.Device` (struct)
- `Picture.Renderer.Failure` (typealias)
- `Picture.Renderer.Input` (typealias)
- `Picture.Renderer.Interface` (protocol)
- `Picture.Reveal` (struct)
- `Picture.Reveal.Seed` (struct)
- `Picture.Rough` (enum)
- `Picture.Scene` (struct)
- `Picture.Scene.Camera` (struct)
- `Picture.Scene.Camera.Focus` (struct)
- `Picture.Scene.Camera.Orbit` (struct)
- `Picture.Scene.Camera.Pose` (struct)
- `Picture.Scene.Camera.Sight` (struct)
- `Picture.Scene.Haze` (struct)
- `Picture.Scene.Material` (enum)
- `Picture.Scene.Material.Shade` (struct)
- `Picture.Scene.Model` (struct)
- `Picture.Scene.Position` (struct)
- `Picture.Shape` (struct)
- `Picture.Shape.Fill` (struct)
- `Picture.Shape.Stroke` (struct)
- `Picture.Smear` (struct)
- `Picture.Space` (enum)
- `Picture.Sprites` (struct)
- `Picture.Sprites.Profile` (enum)
- `Picture.Sprites.Sprite` (struct)
- `Picture.Studio` (typealias)
- `Picture.Surface` (enum)
- `Picture.Transform` (typealias)

### Picture_Coder

- `Picture.Coder` (struct)
- `Picture.Coder.Buffer` (typealias)
- `Picture.Coder.Coded` (protocol)
- `Picture.Coder.Drawing` (protocol)
- `Picture.Coder.Error` (enum)
- `Picture.Coder.Failure` (typealias)
- `Picture.Coder.Input` (typealias)
- `Picture.Coder.Output` (typealias)
- `Picture.Coder.Part` (struct)
- `Picture.Coder.Part.Buffer` (typealias)
- `Picture.Coder.Part.Failure` (typealias)
- `Picture.Coder.Part.Input` (typealias)
- `Picture.Coder.Part.Output` (typealias)
- `Picture.Coder.Reader` (struct)
- `Picture.Coder.Writer` (struct)

### Picture_Drawing

- `Picture.Drawing` (struct)
- `Picture.Drawing.Fallback` (enum)
- `Picture.Drawing.Form` (enum)
- `Picture.Drawing.Frame` (struct)
- `Picture.Drawing.Interface` (protocol)
- `Picture.Drawing.Pixels` (enum)

### Picture_PNG

- `Picture.PNG` (enum)
- `Picture.PNG.Error` (enum)

### Picture_Sample

- `Picture.Sample` (enum)

### Picture_Store

- `Picture.Store` (struct)

### Picture_Test_Support

- `Picture.Reading` (struct)

### Picture_WebGPU

- `Picture.Renderer.WebGPU` (enum)
- `Picture.Renderer.WebGPU.Context` (struct)

## Operations

### `Picture.Drawing`

- `make(_:)`
- `draw(_:width:height:over:as:)`

### `Picture.Renderer`

- `render(_:into:)`
- `encode(_:_:)`
