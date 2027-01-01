using System;
using System.Collections.Generic;
using UnityEngine;

namespace BorkelRNVG.Controllers
{
// Optional hooks for other mods: an iris or clip-on in front of a tube, a display behind it, and the goggle's geometry.
// With no callers every value is neutral and nothing changes. Values are kept per owner and tube (Lenses order), and
// cleared when a goggle's settings are applied, just before LayoutChanged: resend them from that event.
public sealed partial class RealisticNightVisionRenderer
{
    // Raised when the API changes shape. Callers check it before using anything here.
    // 2: SetLensObjectiveOffset, SetLensSeeThrough.
    // 3: SetLensTube, SetLensMarks, SetLensEmpty.
    // 4: SetLensTubeImage, SetEmptyLight. A position without a tube shows the hollow housing, not the direct view.
    public const int ExternalApiVersion = 4;

    // Raised at the end of ConfigureRuntime, after values from other mods were cleared.
    public event Action<RealisticNightVisionRenderer> LayoutChanged;

    private sealed class ExternalLensInput
    {
        public Vector4 Transmission = Vector4.one;
        public Vector4 Aperture = Vector4.one;
        public Texture InjectionTexture;

        // Per tube: x radius as a fraction of the tube radius, y edge softness (optic texture
        // heights), z strength, w enabled.
        public readonly Vector4[] Injection = new Vector4[MaximumLensDefinitions];

        public Texture DisplayTexture;
        public Vector4 DisplayBrightness = Vector4.zero;
        public Vector4 DisplayCombiner = Vector4.one;

        // Per tube: xyz objective offset from the eye (metres, view space), w 1 when set.
        public readonly Vector4[] Objective = new Vector4[MaximumLensDefinitions];
        public Vector4 SeeThrough = Vector4.zero;
        public Vector4 BrightCutoff = Vector4.zero;
        public Color SeeThroughTint = Color.white;
        public Vector2 ViewOffset;

        public readonly ExternalTube[] Tubes = new ExternalTube[MaximumLensDefinitions];
        public readonly ExternalTubeImage[] TubeImages = new ExternalTubeImage[MaximumLensDefinitions];
        public Texture MarksTexture;
        public Vector4 Empty = Vector4.zero;
        public Vector4 EmptyLight = Vector4.zero;
    }

    // An image tube that isn't the one the goggle's settings describe.
    private struct ExternalTube
    {
        public bool Set;
        public Color Phosphor;
        public Vector2 ExposureEV;       // x lowest, y highest
        public Vector2 AdaptationSpeeds; // x bright, y dark
        public Vector3 Noise;            // x intensity, y fixed pattern, z scintillation
    }

    // How one image tube draws what it sees, next to an ideal one.
    private struct ExternalTubeImage
    {
        public bool Set;
        public float LinePairs;
        public float Halo;
        public float Glow;
    }

    // A blur of this share of a line pair leaves 3 % of its contrast, which is where resolution is read off a test chart.
    private const float BlurPerLinePair = 0.42f;

    private static readonly int LensTransmissionId = Shader.PropertyToID("_LensTransmission");
    private static readonly int LensApertureId = Shader.PropertyToID("_LensAperture");
    private static readonly int LensApertureMinId = Shader.PropertyToID("_LensApertureMin");
    private static readonly int LensGainHeadroomId = Shader.PropertyToID("_LensGainHeadroom");
    private static readonly int ExposureTransmissionShiftId = Shader.PropertyToID("_ExposureTransmissionShift");
    private static readonly int LensInjectTexId = Shader.PropertyToID("_LensInjectTex");
    private static readonly int LensInjectEnabledId = Shader.PropertyToID("_LensInjectEnabled");
    private static readonly int LensDisplayTexId = Shader.PropertyToID("_LensDisplayTex");
    private static readonly int LensDisplayBrightnessId = Shader.PropertyToID("_LensDisplayBrightness");
    private static readonly int LensDisplayCombinerId = Shader.PropertyToID("_LensDisplayCombiner");
    private static readonly int LensDisplayEnabledId = Shader.PropertyToID("_LensDisplayEnabled");
    private static readonly int LensObjectiveEnabledId = Shader.PropertyToID("_LensObjectiveEnabled");
    private static readonly int LensProjectionId = Shader.PropertyToID("_LensProjection");
    private static readonly int LensSeeThroughId = Shader.PropertyToID("_LensSeeThrough");
    private static readonly int LensBrightCutoffId = Shader.PropertyToID("_LensBrightCutoff");
    private static readonly int LensSeeThroughTintId = Shader.PropertyToID("_LensSeeThroughTint");
    private static readonly int LensSeeThroughEnabledId = Shader.PropertyToID("_LensSeeThroughEnabled");
    private static readonly int LensTubesEnabledId = Shader.PropertyToID("_LensTubesEnabled");
    private static readonly int LensEVLimitId = Shader.PropertyToID("_LensEVLimit");
    private static readonly int LensNoiseScaleId = Shader.PropertyToID("_LensNoiseScale");
    private static readonly int LensFixedPatternId = Shader.PropertyToID("_LensFixedPattern");
    private static readonly int LensScintillationId = Shader.PropertyToID("_LensScintillation");
    private static readonly int LensImageEnabledId = Shader.PropertyToID("_LensImageEnabled");
    private static readonly int LensBlurPixelsId = Shader.PropertyToID("_LensBlurPixels");
    private static readonly int LensHaloId = Shader.PropertyToID("_LensHalo");
    private static readonly int LensGlowId = Shader.PropertyToID("_LensGlow");
    private static readonly int LensMarksTexId = Shader.PropertyToID("_LensMarksTex");
    private static readonly int LensMarksEnabledId = Shader.PropertyToID("_LensMarksEnabled");
    private static readonly int LensEmptyId = Shader.PropertyToID("_LensEmpty");
    private static readonly int LensEmptyLightId = Shader.PropertyToID("_LensEmptyLight");
    private static readonly int LensEmptyEnabledId = Shader.PropertyToID("_LensEmptyEnabled");
    private static readonly int ExposureEVMinMaxId = Shader.PropertyToID("_ExposureEVMinMax");
    private static readonly int AdaptationSpeedsId = Shader.PropertyToID("_AdaptationSpeeds");

    private static readonly int[] LensPhosphorIds =
    {
        Shader.PropertyToID("_LensPhosphor0"),
        Shader.PropertyToID("_LensPhosphor1"),
        Shader.PropertyToID("_LensPhosphor2"),
        Shader.PropertyToID("_LensPhosphor3")
    };

    private static readonly int[] LensObjectiveIds =
    {
        Shader.PropertyToID("_LensObjective0"),
        Shader.PropertyToID("_LensObjective1"),
        Shader.PropertyToID("_LensObjective2"),
        Shader.PropertyToID("_LensObjective3")
    };

    private static readonly int[] LensInjectParamsIds =
    {
        Shader.PropertyToID("_LensInjectParams0"),
        Shader.PropertyToID("_LensInjectParams1"),
        Shader.PropertyToID("_LensInjectParams2"),
        Shader.PropertyToID("_LensInjectParams3")
    };

    private readonly Dictionary<object, ExternalLensInput> externalInputs =
        new Dictionary<object, ExternalLensInput>();

    private readonly Vector4[] externalInjectionUpload = new Vector4[MaximumLensDefinitions];
    private readonly Vector4[] externalObjectiveUpload = new Vector4[MaximumLensDefinitions];

    // Gain a tube has in reserve above its normal maximum, used only to make up for light an accessory
    // takes away. Beyond it the picture darkens.
    private const float MaximumGainHeadroomEV = 4f;
    private const float LowestTransmission = 0.0001f;

    // This frame's combined transmission per tube, and the last one the exposure was worked out with.
    private Vector4 externalTransmission = Vector4.one;
    private Vector4 exposedTransmission = Vector4.one;

    // This frame's image tubes, where another mod fitted different ones.
    private readonly ExternalTube[] externalTubes = new ExternalTube[MaximumLensDefinitions];
    private bool externalTubesActive;

    // True while some tube has an objective offset: the parallax needs the depth texture.
    private bool externalObjectivesActive;

    // Each tube's circle on screen, as this renderer draws it: xy centre in screen UV (0-1),
    // z radius in screen heights, w 1 if the tube is enabled. fusionGroups (optional) gets each
    // tube's fusion group. Arrays should hold 4 entries. Returns how many tubes are enabled.
    public int GetLensScreenCircles(Camera cam, Vector4[] circles, int[] fusionGroups)
    {
        if (circles == null)
            return 0;

        EnsureLensDefinitionArray();

        Camera screenCamera = cam != null ? cam : GetComponent<Camera>();
        float screenAspect = screenCamera != null && screenCamera.pixelHeight > 0
            ? screenCamera.pixelWidth / (float)screenCamera.pixelHeight
            : 16f / 9f;
        float opticAspect = lensTexture != null && lensTexture.height > 0
            ? lensTexture.width / (float)lensTexture.height
            : 1f;
        float scale = Mathf.Max(opticTextureScale, 0.0001f);
        Vector2 center = opticTextureCenter + ExternalViewOffsetUV(screenAspect);
        int enabledCount = 0;

        for (int index = 0; index < MaximumLensDefinitions; index++)
        {
            LensDefinition definition = lensDefinitions[index];
            bool enabled = definition.enabled && definition.radiusInTextureHeights > 0.0001f;

            if (index < circles.Length)
            {
                // Inverse of OpticTextureUV in CustomNightVision.shader.
                circles[index] = enabled
                    ? new Vector4(
                        (definition.centerUV.x - 0.5f) * scale * opticAspect / screenAspect + center.x,
                        (definition.centerUV.y - 0.5f) * scale + center.y,
                        definition.radiusInTextureHeights * scale,
                        1f)
                    : Vector4.zero;
            }

            if (fusionGroups != null && index < fusionGroups.Length)
                fusionGroups[index] = definition.fusionGroup;

            if (enabled)
                enabledCount++;
        }

        return enabledCount;
    }

    // Light reaching one tube, 0-1 (1 = unchanged). Applied to the scene light only, before
    // exposure, bloom and noise. The tube's automatic gain follows a change in the same frame, and may go
    // up to 4 EV past its normal maximum (with more grain) to make up for the light lost; past that the
    // picture darkens. Values from several owners multiply.
    public void SetLensTransmission(object owner, int lensIndex, float transmission)
    {
        if (!ValidLensIndex(lensIndex))
            return;

        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null)
            return;

        input.Transmission[lensIndex] = Mathf.Clamp01(transmission);
    }

    // Aperture diameter relative to fully open (0-1). A smaller one keeps closer objects sharp. Needs the near-focus blur.
    // Several owners: smallest wins.
    public void SetLensRelativeAperture(object owner, int lensIndex, float diameterFraction)
    {
        if (!ValidLensIndex(lensIndex))
            return;

        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null)
            return;

        input.Aperture[lensIndex] = Mathf.Clamp(diameterFraction, 0.001f, 1f);
    }

    // Screen-space image (same view as the camera, sampled by UV) whose red channel is added to
    // the tube input by SetLensInjection. One texture per owner, shared by that owner's tubes.
    public void SetInjectionTexture(object owner, Texture image)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null)
            return;

        input.InjectionTexture = image;
    }

    // Adds a texture to one tube's input light, in a circle of radiusFraction of the tube radius. Amplified by the tube, and
    // a quarter of it counts toward exposure. strength 0 turns it off. Only the first owner's is drawn.
    public void SetLensInjection(object owner, int lensIndex, float radiusFraction,
        float edgeSoftness, float strength)
    {
        if (!ValidLensIndex(lensIndex))
            return;

        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null)
            return;

        input.Injection[lensIndex] = strength > 0f
            ? new Vector4(Mathf.Max(radiusFraction, 0f), Mathf.Max(edgeSoftness, 0f), strength, 1f)
            : Vector4.zero;
    }

    // Screen-space RGBA image (same view as the camera, sampled by UV) for a rear-projection
    // display: rgb its colour, alpha its coverage. The caller draws the display's own shape
    // (circle, rectangle) and any symbology into it. One texture per owner, shared by its tubes.
    public void SetDisplayTexture(object owner, Texture image)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null)
            return;

        input.DisplayTexture = image;
    }

    // A display combined after the tube: its own colour, never amplified. brightness 0 = off. combinerTransmission is the share
    // of the tube's image that passes the combiner, applied even while the display is off (several owners multiply).
    // Only the first owner's display is drawn.
    public void SetLensDisplay(object owner, int lensIndex, float brightness,
        float combinerTransmission)
    {
        if (!ValidLensIndex(lensIndex))
            return;

        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null)
            return;

        input.DisplayBrightness[lensIndex] = Mathf.Max(brightness, 0f);
        input.DisplayCombiner[lensIndex] = Mathf.Clamp01(combinerTransmission);
    }

    // Where one tube's objective sits relative to the eye it serves, in metres of view space:
    // x right, y up, z forward. The tube's image becomes the view from there, laid over the eye's
    // directions, so near things shift (parallax) the way they do on goggles whose objectives are
    // not in line with their eyepieces. Zero puts it back in line. Several owners: the first set wins.
    public void SetLensObjectiveOffset(object owner, int lensIndex, Vector3 offsetMetres)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null || !ValidLensIndex(lensIndex))
            return;

        input.Objective[lensIndex] = offsetMetres.sqrMagnitude > 1e-10f
            ? new Vector4(offsetMetres.x, offsetMetres.y, offsetMetres.z, 1f)
            : Vector4.zero;
    }

    // A see-through eyepiece: directTransmission (0-1) of the direct view with the tube's image added. brightCutoff (0 = none)
    // is how far past the tube's lowest gain the scene may get before the tube starts to fade, gone at 3x that; needs auto exposure.
    // Several owners: largest wins.
    public void SetLensSeeThrough(object owner, int lensIndex, float directTransmission, float brightCutoff)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null || !ValidLensIndex(lensIndex))
            return;

        input.SeeThrough[lensIndex] = Mathf.Clamp01(directTransmission);
        input.BrightCutoff[lensIndex] = Mathf.Max(brightCutoff, 0f);
    }

    // Colour of the see-through eyepieces' glass or filter, multiplied into the direct view (linear values, not
    // gamma). White = clear. Several owners multiply.
    public void SetSeeThroughTint(object owner, Color linearTint)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input != null)
            input.SeeThroughTint = linearTint;
    }

    // Moves the whole goggle view (tubes, housing, mask) across the screen, in screen heights: x right, y up. The
    // scene stays where it is. Several owners add up.
    public void SetViewOffset(object owner, Vector2 screenHeights)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input != null)
            input.ViewOffset = screenHeights;
    }

    // The image tube in one position, in place of the goggle's own: phosphor colour (as in the settings), lowest and
    // highest exposure EV, gain speed in bright and dark scenes, and noise (x intensity, y fixed pattern, z scintillation).
    // Same units as the goggle's settings. Overlapping tubes are seen averaged, each on its own gain. The optics and the
    // spectral response stay the goggle's. Several owners: the first set wins.
    public void SetLensTube(object owner, int lensIndex, Color phosphor, Vector2 exposureEV,
        Vector2 adaptationSpeeds, Vector3 noise)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null || !ValidLensIndex(lensIndex))
            return;

        input.Tubes[lensIndex] = new ExternalTube
        {
            Set = true,
            Phosphor = phosphor,
            ExposureEV = new Vector2(Mathf.Min(exposureEV.x, exposureEV.y), Mathf.Max(exposureEV.x, exposureEV.y)),
            AdaptationSpeeds = Vector2.Max(adaptationSpeeds, Vector2.zero),
            Noise = Vector3.Max(noise, Vector3.zero)
        };
    }

    // How sharp one position's image tube is, and what it adds of its own. linePairsAcross: line pairs it can tell apart
    // across its whole screen (lp/mm times its diameter in mm), 0 = no limit. halo: the glow around bright points against
    // the goggle's bloom setting, 1 = the same. glow: light the tube shows in total darkness, as scene luminance before its
    // gain, 0 = none. Works with or without SetLensTube. Overlapping tubes are averaged. Several owners: the first set wins.
    public void SetLensTubeImage(object owner, int lensIndex, float linePairsAcross, float halo, float glow)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null || !ValidLensIndex(lensIndex))
            return;

        input.TubeImages[lensIndex] = new ExternalTubeImage
        {
            Set = true,
            LinePairs = Mathf.Max(linePairsAcross, 0f),
            Halo = Mathf.Max(halo, 0f),
            Glow = Mathf.Max(glow, 0f)
        };
    }

    // Blemishes on the image tubes. Red, green, blue and alpha are tubes 0 to 3, the texture spans the tube's circle (v up).
    // 0.5 is clean, darker is a dark spot (0 = black), brighter a glowing one. Linear texture. Null = none. First owner wins.
    public void SetLensMarks(object owner, Texture marks)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input != null)
            input.MarksTexture = marks;
    }

    // A position with no image tube in it: a small blurred patch of the scene through what lenses are left, in a dark barrel.
    public void SetLensEmpty(object owner, int lensIndex, bool empty)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input != null && ValidLensIndex(lensIndex))
            input.Empty[lensIndex] = empty ? 1f : 0f;
    }

    // What is in the housings without a tube: lamps (linear colour, 1 is as bright as the screen gets), and plain windows
    // (1) instead of the goggle's lenses (0). For toy goggles. Several owners: lights add up, the plainest window wins.
    public void SetEmptyLight(object owner, Color linearLight, float plainWindows)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input != null)
            input.EmptyLight = new Vector4(linearLight.r, linearLight.g, linearLight.b, Mathf.Clamp01(plainWindows));
    }

    private Vector2 ExternalViewOffsetUV(float screenAspect)
    {
        Vector2 offset = Vector2.zero;
        foreach (ExternalLensInput input in externalInputs.Values)
            offset += input.ViewOffset;

        return new Vector2(offset.x / Mathf.Max(screenAspect, 0.0001f), offset.y);
    }

    // Removes everything this owner set.
    public void ClearOwner(object owner)
    {
        if (owner != null)
            externalInputs.Remove(owner);
    }

    private ExternalLensInput ExternalInputFor(object owner)
    {
        if (owner == null)
            return null;

        ExternalLensInput input;
        if (!externalInputs.TryGetValue(owner, out input))
        {
            input = new ExternalLensInput();
            externalInputs[owner] = input;
        }

        return input;
    }

    private static bool ValidLensIndex(int lensIndex)
    {
        return lensIndex >= 0 && lensIndex < MaximumLensDefinitions;
    }

    private void ClearExternalInputs()
    {
        externalInputs.Clear();
    }

    private void RaiseLayoutChanged()
    {
        Action<RealisticNightVisionRenderer> handlers = LayoutChanged;
        if (handlers == null)
            return;

        // One failing listener must not stop the others or this renderer.
        foreach (Delegate handler in handlers.GetInvocationList())
        {
            try
            {
                ((Action<RealisticNightVisionRenderer>)handler)(this);
            }
            catch (Exception exception)
            {
                Debug.LogException(exception, this);
            }
        }
    }

    // How far one tube's gain has to move for the change in its transmission since the last exposure.
    private float ExposureTransmissionShift(int lensIndex)
    {
        return Mathf.Log(Mathf.Max(exposedTransmission[lensIndex], LowestTransmission) /
            Mathf.Max(externalTransmission[lensIndex], LowestTransmission), 2f);
    }

    // The exposure limits and speeds of the tube about to be adapted.
    private void SetTubeExposureProperties(int lensIndex)
    {
        ExternalTube tube = externalTubes[lensIndex];
        material.SetVector(ExposureEVMinMaxId, tube.Set
            ? new Vector4(tube.ExposureEV.x, tube.ExposureEV.y, 0f, 0f)
            : new Vector4(minimumExposureEV, maximumExposureEV, 0f, 0f));
        material.SetVector(AdaptationSpeedsId, tube.Set
            ? new Vector4(tube.AdaptationSpeeds.x, tube.AdaptationSpeeds.y, 0f, 0f)
            : new Vector4(brightSceneSpeed, darkSceneSpeed, 0f, 0f));
    }

    private void SetExternalTubeProperties()
    {
        Texture marks = null;
        Vector4 empty = Vector4.zero;
        Vector4 emptyLight = Vector4.zero;
        externalTubesActive = false;
        Array.Clear(externalTubes, 0, externalTubes.Length);

        foreach (ExternalLensInput input in externalInputs.Values)
        {
            if (marks == null)
                marks = input.MarksTexture;

            float windows = Mathf.Max(emptyLight.w, input.EmptyLight.w);
            emptyLight += input.EmptyLight;
            emptyLight.w = windows;

            for (int index = 0; index < MaximumLensDefinitions; index++)
            {
                empty[index] = Mathf.Max(empty[index], input.Empty[index]);

                if (externalTubes[index].Set || !input.Tubes[index].Set)
                    continue;

                externalTubes[index] = input.Tubes[index];
                externalTubesActive = true;
            }
        }

        SetExternalTubeImages();

        // The gain keys turn every tube down by the same amount.
        float highest = Mathf.Max(minimumExposureEV, maximumExposureEV);
        float turnedDown = manualGainControl ? highest - manualExposureEV : 0f;
        Vector4 limit = Vector4.zero;
        Vector4 noise = Vector4.one;
        Vector4 fixedPattern = Vector4.zero;
        Vector4 glints = Vector4.zero;
        float ownNoise = runtimeSettings != null ? runtimeSettings.NoiseIntensity : 1f;

        for (int index = 0; index < MaximumLensDefinitions; index++)
        {
            ExternalTube tube = externalTubes[index];
            limit[index] = (tube.Set ? tube.ExposureEV.y : highest) - turnedDown;
            noise[index] = tube.Set ? tube.Noise.x / Mathf.Max(ownNoise, 0.001f) : 1f;
            fixedPattern[index] = tube.Set ? tube.Noise.y : fixedPatternNoise;
            glints[index] = tube.Set ? tube.Noise.z : scintillation;
            material.SetColor(LensPhosphorIds[index], tube.Set ? tube.Phosphor : phosphorTint);
        }

        material.SetFloat(LensTubesEnabledId, externalTubesActive ? 1f : 0f);
        material.SetVector(LensEVLimitId, limit);
        material.SetVector(LensNoiseScaleId, noise);
        material.SetVector(LensFixedPatternId, fixedPattern);
        material.SetVector(LensScintillationId, glints);
        material.SetTexture(LensMarksTexId, marks != null ? marks : Texture2D.grayTexture);
        material.SetFloat(LensMarksEnabledId, marks != null ? 1f : 0f);
        material.SetVector(LensEmptyId, empty);
        material.SetVector(LensEmptyLightId, emptyLight);
        material.SetFloat(LensEmptyEnabledId, empty != Vector4.zero ? 1f : 0f);
    }

    private void SetExternalTubeImages()
    {
        Vector4 blur = Vector4.zero;
        Vector4 halo = Vector4.one;
        Vector4 glow = Vector4.zero;
        bool any = false;
        float screenHeight = targetCamera != null ? targetCamera.pixelHeight : Screen.height;

        for (int index = 0; index < MaximumLensDefinitions; index++)
        {
            foreach (ExternalLensInput input in externalInputs.Values)
            {
                ExternalTubeImage image = input.TubeImages[index];
                if (!image.Set)
                    continue;

                any = true;
                halo[index] = image.Halo;
                glow[index] = image.Glow;
                if (image.LinePairs > 0f)
                {
                    float diameter = 2f * lensDefinitions[index].radiusInTextureHeights * opticTextureScale * screenHeight;
                    blur[index] = Mathf.Min(BlurPerLinePair * diameter / image.LinePairs, 12f);
                }

                break;
            }
        }

        material.SetFloat(LensImageEnabledId, any ? 1f : 0f);
        material.SetVector(LensBlurPixelsId, blur);
        material.SetVector(LensHaloId, halo);
        material.SetVector(LensGlowId, glow);
    }

    // Called from SetFrameProperties every frame, so the material always holds neutral values
    // when no one has set anything.
    private void SetExternalLensProperties()
    {
        Vector4 transmission = Vector4.one;
        Vector4 aperture = Vector4.one;
        Vector4 displayCombiner = Vector4.one;
        Vector4 displayBrightness = Vector4.zero;
        Vector4 seeThrough = Vector4.zero;
        Vector4 brightCutoff = Vector4.zero;
        Color seeThroughTint = Color.white;
        Texture injectionTexture = null;
        Texture displayTexture = null;
        Array.Clear(externalInjectionUpload, 0, externalInjectionUpload.Length);
        Array.Clear(externalObjectiveUpload, 0, externalObjectiveUpload.Length);

        foreach (ExternalLensInput input in externalInputs.Values)
        {
            seeThroughTint *= input.SeeThroughTint;

            for (int index = 0; index < MaximumLensDefinitions; index++)
            {
                transmission[index] *= input.Transmission[index];
                aperture[index] = Mathf.Min(aperture[index], input.Aperture[index]);
                displayCombiner[index] *= input.DisplayCombiner[index];
                seeThrough[index] = Mathf.Max(seeThrough[index], input.SeeThrough[index]);
                brightCutoff[index] = Mathf.Max(brightCutoff[index], input.BrightCutoff[index]);

                if (externalObjectiveUpload[index].w < 0.5f && input.Objective[index].w > 0.5f)
                    externalObjectiveUpload[index] = input.Objective[index];
            }

            if (displayTexture == null && input.DisplayTexture != null)
            {
                bool anyLit = false;
                for (int index = 0; index < MaximumLensDefinitions; index++)
                    anyLit |= input.DisplayBrightness[index] > 0f;

                if (anyLit)
                {
                    displayTexture = input.DisplayTexture;
                    displayBrightness = input.DisplayBrightness;
                }
            }

            if (injectionTexture != null || input.InjectionTexture == null)
                continue;

            bool anyTube = false;
            for (int index = 0; index < MaximumLensDefinitions; index++)
                anyTube |= input.Injection[index].w > 0.5f;

            if (!anyTube)
                continue;

            injectionTexture = input.InjectionTexture;
            Array.Copy(input.Injection, externalInjectionUpload, MaximumLensDefinitions);
        }

        SetExternalTubeProperties();

        externalTransmission = transmission;
        Vector4 headroom = Vector4.zero;
        for (int index = 0; index < MaximumLensDefinitions; index++)
            headroom[index] = Mathf.Clamp(-Mathf.Log(Mathf.Max(transmission[index], LowestTransmission), 2f),
                0f, MaximumGainHeadroomEV);

        material.SetVector(LensGainHeadroomId, headroom);
        material.SetVector(LensTransmissionId, transmission);
        material.SetVector(LensApertureId, aperture);
        material.SetFloat(LensApertureMinId,
            Mathf.Min(Mathf.Min(aperture.x, aperture.y), Mathf.Min(aperture.z, aperture.w)));
        material.SetTexture(LensInjectTexId, injectionTexture != null ? injectionTexture : Texture2D.blackTexture);
        material.SetFloat(LensInjectEnabledId, injectionTexture != null ? 1f : 0f);

        for (int index = 0; index < MaximumLensDefinitions; index++)
            material.SetVector(LensInjectParamsIds[index], externalInjectionUpload[index]);

        material.SetTexture(LensDisplayTexId, displayTexture != null ? displayTexture : Texture2D.blackTexture);
        material.SetVector(LensDisplayBrightnessId, displayBrightness);
        material.SetVector(LensDisplayCombinerId, displayCombiner);
        material.SetFloat(LensDisplayEnabledId,
            displayTexture != null || displayCombiner != Vector4.one ? 1f : 0f);

        bool objectives = false;
        for (int index = 0; index < MaximumLensDefinitions; index++)
        {
            material.SetVector(LensObjectiveIds[index], externalObjectiveUpload[index]);
            objectives |= externalObjectiveUpload[index].w > 0.5f;
        }

        material.SetFloat(LensObjectiveEnabledId, objectives ? 1f : 0f);

        // In the form ndc = scale * (x / forward) + offset (Unity's view space looks down -z, so the
        // off-centre terms change sign).
        Matrix4x4 projection = targetCamera != null ? targetCamera.projectionMatrix : Matrix4x4.identity;
        material.SetVector(LensProjectionId,
            new Vector4(projection.m00, projection.m11, -projection.m02, -projection.m12));

        material.SetVector(LensSeeThroughId, seeThrough);
        material.SetVector(LensBrightCutoffId, brightCutoff);
        material.SetVector(LensSeeThroughTintId, seeThroughTint);
        material.SetFloat(LensSeeThroughEnabledId, seeThrough != Vector4.zero ? 1f : 0f);

        if (objectives != externalObjectivesActive)
        {
            externalObjectivesActive = objectives;
            UpdateDepthTextureMode();
        }
    }
}
}
