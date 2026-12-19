using System;
using System.Collections.Generic;
using UnityEngine;

namespace BorkelRNVG.Controllers
{
// Optional hooks for other mods that add optics or displays to a tube:
//   - in front of the objective, an iris (transmission, aperture) or a clip-on thermal that
//     projects its image into the objective (injection: amplified by the tube like scene light);
//   - behind the tube, a rear-projection display combined into the eyepiece path, as on
//     integrated fusion goggles (display: seen in its own colour, never amplified);
//   - the goggle's own geometry: an objective that is not in line with its eyepiece (folded optics,
//     as on low-profile goggles), and see-through eyepieces whose combiner also passes the direct
//     view, with the tube cutting out in bright light.
//
// Nothing here changes the image unless another mod calls it. With no callers every value is
// neutral (transmission 1, aperture 1, no injection, no display) and the effect renders exactly
// as before.
//
// Values are kept per caller ("owner", any object the caller keeps, usually itself) and per tube
// index. They are cleared every time ConfigureRuntime applies a goggle's settings, just before
// LayoutChanged is raised, so callers resend theirs from that event. They are also cleared when
// the renderer is destroyed.
//
// Tube indices follow the order of the layout's Lenses list: monocular 0; binocular 0 left,
// 1 right; quadnods 0 outer left to 3 outer right.
public sealed partial class RealisticNightVisionRenderer
{
    // Raised when the API changes shape. Callers check it before using anything here.
    // 2: SetLensObjectiveOffset, SetLensSeeThrough.
    public const int ExternalApiVersion = 2;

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
    }

    private static readonly int LensTransmissionId = Shader.PropertyToID("_LensTransmission");
    private static readonly int LensApertureId = Shader.PropertyToID("_LensAperture");
    private static readonly int LensApertureMinId = Shader.PropertyToID("_LensApertureMin");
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
    private static readonly int LensSeeThroughEnabledId = Shader.PropertyToID("_LensSeeThroughEnabled");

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
                        (definition.centerUV.x - 0.5f) * scale * opticAspect / screenAspect + opticTextureCenter.x,
                        (definition.centerUV.y - 0.5f) * scale + opticTextureCenter.y,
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
    // exposure, bloom and noise. Values from several owners multiply.
    public void SetLensTransmission(object owner, int lensIndex, float transmission)
    {
        if (!ValidLensIndex(lensIndex))
            return;

        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null)
            return;

        input.Transmission[lensIndex] = Mathf.Clamp01(transmission);
    }

    // Aperture diameter of one tube relative to fully open, 0-1 (1 = unchanged). Scales the
    // near-focus blur: a smaller aperture keeps closer objects sharp (the near limit of sharp focus
    // moves in with the diameter, as depth of field does), both at each pixel and in how far
    // blurred foreground spreads. Several owners: smallest wins. Fused tubes: the sharper wins.
    // Needs the near-focus blur on for the goggle.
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

    // Adds the owner's injection texture to one tube's input light, inside a circle centred on
    // that tube: radiusFraction of the tube radius, edgeSoftness in optic texture heights, scaled
    // by strength. It is added after the spectral conversion and the near-focus blur, so it stays
    // sharp, and counts toward the tube's exposure. strength 0 turns it off.
    // Only one injection is drawn at a time: the first owner that has a texture and an enabled tube.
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

    // A rear-projection display on one tube, combined after the tube and before the eyepiece.
    // It is seen in its own colour and is never amplified: no gain, noise, bloom or exposure
    // effect. It does get the eyepiece's distortion, vignette, seams and mask overlay.
    // brightness scales the display (0 = off). combinerTransmission is how much of the tube's own
    // image passes the beam combiner (1 = none lost); it applies even while the display is off,
    // because the combiner glass stays in the path. Several owners: combiners multiply. Only one
    // display image is drawn at a time: the first owner that has a texture and a lit tube.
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

    // Removes everything this owner set.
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

    // A see-through eyepiece: its combiner passes directTransmission (0-1) of the direct view,
    // straight and undistorted, and adds the tube's image on top. 0 = a conventional, opaque
    // eyepiece. brightCutoff (0 = none) shuts the tube off in bright light, leaving the direct view:
    // it is how far past the point where the tube reaches its lowest gain the scene may get (1 = right
    // there; the tube fades out between 1x and 1.5x of it). Needs auto exposure. Several owners: the
    // largest of each wins.
    public void SetLensSeeThrough(object owner, int lensIndex, float directTransmission, float brightCutoff)
    {
        ExternalLensInput input = ExternalInputFor(owner);
        if (input == null || !ValidLensIndex(lensIndex))
            return;

        input.SeeThrough[lensIndex] = Mathf.Clamp01(directTransmission);
        input.BrightCutoff[lensIndex] = Mathf.Max(brightCutoff, 0f);
    }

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
        Texture injectionTexture = null;
        Texture displayTexture = null;
        Array.Clear(externalInjectionUpload, 0, externalInjectionUpload.Length);
        Array.Clear(externalObjectiveUpload, 0, externalObjectiveUpload.Length);

        foreach (ExternalLensInput input in externalInputs.Values)
        {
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
        material.SetFloat(LensSeeThroughEnabledId, seeThrough != Vector4.zero ? 1f : 0f);

        if (objectives != externalObjectivesActive)
        {
            externalObjectivesActive = objectives;
            UpdateDepthTextureMode();
        }
    }
}
}
