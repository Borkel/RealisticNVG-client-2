# RealisticNVG-client

My very humble attempt at modding the NVG mask textures without replacing the original bundle.
Many thanks Fontaine, Mirni, Cj, GrooveypenguinX, Choccster, kiobu-kouhai, GrakiaXYZ, kiki, Props (sorry if i forget
someone).
Link to the mod: https://hub.sp-tarkov.com/files/file/1303-borkel-s-realistic-night-vision-goggles-nvg/ .
This client mod will replace all mask textures of the NVGs to look more realistic.

# Documentation and examples i used

https://dev.sp-tarkov.com/SamSWAT/Deadass/src/branch/main/Projects/SamSWAT.WatchAnims

https://github.com/kobrakon/ClientModdingExamples/tree/main/C%23%20Mod%20Examples

https://hub.sp-tarkov.com/doc/entry/54-tutorial-intro-to-client-modding-and-mod-examples/

https://learn.microsoft.com/en-us/dotnet/api/system.reflection.methodinfo.returntype?view=net-7.0

https://learn.microsoft.com/en-us/dotnet/api/system.reflection.fieldinfo.setvalue?view=net-7.0

# External API (for other mods)

`RealisticNightVisionRenderer` has a small optional API for mods that add optics or displays to a tube: an iris or a
clip-on thermal in front of the objective, or a rear-projection thermal display behind the tube. With no callers it
changes nothing. See
`BorkelRNVG/Controllers/RealisticNightVisionRenderer.ExternalApi.cs` for the details.

- `ExternalApiVersion`: check it before calling anything.
- Find the renderer with `CameraManager.Instance.NightVision.GetComponent<RealisticNightVisionRenderer>()`.
- `GetLensScreenCircles(camera, circles, fusionGroups)`: each tube's centre and radius on screen.
- `SetLensTransmission(owner, lens, transmission)`: light reaching a tube, 0-1.
- `SetLensRelativeAperture(owner, lens, diameterFraction)`: smaller keeps near objects sharp.
- `SetInjectionTexture(owner, texture)` + `SetLensInjection(owner, lens, radiusFraction, edgeSoftness, strength)`:
  adds an image to a tube's input light inside a circle, before gain, noise and phosphor.
- `SetDisplayTexture(owner, texture)` + `SetLensDisplay(owner, lens, brightness, combinerTransmission)`:
  a rear-projection display (integrated fusion goggles) combined after the tube. It keeps its own colour, is never
  amplified, and shares the eyepiece's distortion, vignette, seams and mask overlay. The texture is RGBA (colour +
  coverage), so the caller draws the display's shape. `combinerTransmission` is how much of the tube image passes the
  beam combiner.
- `SetLensObjectiveOffset(owner, lens, offsetMetres)` (version 2): where a tube's objective sits relative to the eye, for
  goggles with folded optics. Near things shift the way they do through the real goggle.
- `SetLensSeeThrough(owner, lens, directTransmission, brightCutoff)` (version 2): a see-through eyepiece that adds the
  tube's image to the direct view, with an optional bright-light cutoff.
- `SetLensTube(owner, lens, phosphor, exposureEV, adaptationSpeeds, noise)` (version 3): a different image tube in one
  position, with its own colour, gain and noise.
- `SetLensTubeImage(owner, lens, linePairsAcross, halo, glow)` (version 4): how sharp the image tube in one position is, how
  big its halo is against the goggle's bloom, and how much it glows in total darkness (EBI).
- `SetLensMarks(owner, texture)` (version 3): blemishes, one colour channel per tube, 0.5 clean.
- `SetLensEmpty(owner, lens, empty)` (version 3): no tube there: a small blurred patch of the scene in a dark barrel (since
  version 4; before, the direct view).
- `SetEmptyLight(owner, linearLight, plainWindows)` (version 4): lamps inside housings without a tube, and plain windows
  instead of lenses, for toy goggles.
- `SetSeeThroughTint(owner, linearTint)` (version 2): colour of the see-through eyepieces' glass or filter.
- `SetViewOffset(owner, screenHeights)` (version 2): moves the whole goggle view (tubes, housing, mask) across the
  screen. The scene stays where it is.
- `ClearOwner(owner)` removes everything that owner set.
- `LayoutChanged` fires after a goggle's settings are applied. Values from other mods are cleared just before it,
  so resend them from the event.

Tube indices follow the layout's `Lenses` order: monocular 0; binocular 0 left, 1 right; quadnods 0 outer left to
3 outer right.
