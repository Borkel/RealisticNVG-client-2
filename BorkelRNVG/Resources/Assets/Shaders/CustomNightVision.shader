// Texture-driven image-intensifier simulation for Unity's Built-in Render Pipeline.
// RealisticNightVisionEffect.cs owns every parameter and render pass.
Shader "Hidden/CustomNightVision"
{
    Properties
    {
        [HideInInspector] _MainTex ("Source", 2D) = "white" {}
        [HideInInspector] [NoScaleOffset] _OpticalHazeTex ("Optical haze", 2D) = "black" {}
        [NoScaleOffset] _LensTexture ("Lens alpha texture", 2D) = "white" {}
        [NoScaleOffset] _MaskOverlay ("Final RGBA mask overlay", 2D) = "black" {}
        // External lens inputs (RealisticNightVisionRenderer.ExternalApi.cs). Neutral by default.
        [HideInInspector] _LensTransmission ("Lens transmission", Vector) = (1, 1, 1, 1)
        [HideInInspector] _LensAperture ("Lens relative aperture", Vector) = (1, 1, 1, 1)
        [HideInInspector] _LensApertureMin ("Smallest lens relative aperture", Float) = 1
        [HideInInspector] _LensObjective0 ("Lens 0 objective offset", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensObjective1 ("Lens 1 objective offset", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensObjective2 ("Lens 2 objective offset", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensObjective3 ("Lens 3 objective offset", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensObjectiveEnabled ("Objective offsets enabled", Float) = 0
        [HideInInspector] _LensProjection ("Camera projection scale", Vector) = (1, 1, 0, 0)
        [HideInInspector] _LensSeeThrough ("Lens see-through transmission", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensBrightCutoff ("Lens bright-light cutoff", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensSeeThroughTint ("See-through tint", Vector) = (1, 1, 1, 1)
        [HideInInspector] _LensSeeThroughEnabled ("See-through enabled", Float) = 0
        [HideInInspector] [NoScaleOffset] _LensInjectTex ("Lens injection", 2D) = "black" {}
        [HideInInspector] [NoScaleOffset] _LensDisplayTex ("Lens rear display", 2D) = "black" {}
        [HideInInspector] _LensDisplayCombiner ("Lens display combiner", Vector) = (1, 1, 1, 1)
        [HideInInspector] _LensTubesEnabled ("Different image tubes", Float) = 0
        [HideInInspector] _LensImageEnabled ("Image tube sharpness, halo and glow", Float) = 0
        [HideInInspector] _LensBlurPixels ("Image tube blur", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensHalo ("Image tube halo", Vector) = (1, 1, 1, 1)
        [HideInInspector] _LensGlow ("Image tube glow", Vector) = (0, 0, 0, 0)
        [HideInInspector] [NoScaleOffset] _LensMarksTex ("Image tube blemishes", 2D) = "gray" {}
        [HideInInspector] _LensMarksEnabled ("Blemishes enabled", Float) = 0
        [HideInInspector] _LensEmpty ("Missing image tubes", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensEmptyLight ("Light inside missing tubes", Vector) = (0, 0, 0, 0)
        [HideInInspector] _LensEmptyEnabled ("Missing tubes enabled", Float) = 0
    }

    CGINCLUDE
    #include "UnityCG.cginc"

    sampler2D _MainTex;
    float4 _MainTex_TexelSize;

    UNITY_DECLARE_DEPTH_TEXTURE(_CameraDepthTexture);
    float4 _CameraDepthTexture_TexelSize;

    sampler2D _NearBlurTex;
    sampler2D _OpticalHazeTex;
    float4 _OpticalHazeTex_TexelSize;
    sampler2D _BloomTex;
    sampler2D _BloomWideTex;
    sampler2D _ExposureTex0;
    sampler2D _ExposureTex1;
    sampler2D _ExposureTex2;
    sampler2D _ExposureTex3;
    sampler2D _ExposureHistory;
    sampler2D _LensTexture;
    sampler2D _MaskOverlay;

    float4 _SourceSize;
    float2 _SourceToTargetScale;
    float2 _BlurDirection;
    float _BlurDomainIsolation;
    float _BlurPackFusionChannels;
    float _OpticalHazeEnabled;
    float _OpticalHazeTextureAvailable;
    float _OpticalHazeCenterStrength;
    float _OpticalHazeEdgeStrength;
    float _OpticalHazeEdgeWidthPixels;
    float _OpticalHazeFalloff;
    float _OpticalHazeVeilStrength;
    float _ChromaticAberrationPixels;

    float2 _LensCenter;
    float _OpticTextureAspect;
    float _OpticTextureScale;
    float _LensAlphaCutoff;
    float _LensAlphaFeather;

    float4 _LensDefinition0;
    float4 _LensDefinition1;
    float4 _LensDefinition2;
    float4 _LensDefinition3;
    float4 _LensDefinitionEnabled;
    float4 _LensFusionGroups;
    float4 _LensVignetteMultipliers;
    float _LensEdgeDistortionEnabled;
    float _MultiLensDistortionStrengthPixels;
    float _MultiLensDistortionWidthPixels;
    float _MultiLensDistortionFalloff;
    float _LensSeamMode;
    float _LensSeamWidth;
    float _LensSeamOpacity;
    float4 _LensSeamColor;
    float _MultiLensVignetteEnabled;
    float _MultiLensOuterVignetteWidth;
    float _MultiLensOuterVignetteStrength;
    float _MultiLensVignetteFalloff;

    float _NearBlurEnabled;
    float _NearBlurStart;
    float _NearBlurEnd;
    float _NearBlurStrength;
    float _ForegroundExpansion;

    float _BloomEnabled;
    float _BloomThreshold;
    float _BloomSoftKnee;
    float _BloomIntensity;

    float3 _SpectralSensitivity;
    float4 _PhosphorTint;
    float _GlobalGainMultiplier;
    float _ManualExposureEV;
    float _ManualExposureEVLimit;

    float _AutoExposure;
    float _ExposureTarget;
    float2 _ExposureEVMinMax;
    float2 _AdaptationSpeeds;
    float _HighlightProtection;
    float _ExposureHistoryValid;
    float _ExposureLensIndex;
    float _DeltaTime;

    float _ReadNoise;
    float _ShotNoise;
    float _CoarseNoise;
    float _FixedPatternNoise;
    float _Scintillation;
    float _ScintillationDensity;
    float _NoiseFadeStartLuminance;
    float _NoiseFadeEndLuminance;
    float _GrainPixelSize;
    float _NoiseRefreshRate;
    float _EffectTime;

    // External lens inputs, set by RealisticNightVisionRenderer.ExternalApi.cs. Neutral unless
    // another mod sets them: transmission and aperture 1 per tube, no injection.
    float4 _LensTransmission;
    float4 _LensAperture;
    // Extra EV each tube may turn its gain up by to make up for light an accessory takes away.
    float4 _LensGainHeadroom;
    // EV this tube's gain moves at once this frame because an accessory's transmission changed.
    float _ExposureTransmissionShift;
    float _LensApertureMin;   // smallest of _LensAperture's tubes: the near-blur prepass uses it
    sampler2D _LensInjectTex;
    float4 _LensInjectTex_TexelSize;
    float4 _LensInjectParams0;
    float4 _LensInjectParams1;
    float4 _LensInjectParams2;
    float4 _LensInjectParams3;
    float _LensInjectEnabled;
    sampler2D _LensDisplayTex;
    float4 _LensDisplayTex_TexelSize;
    float4 _LensDisplayBrightness;
    float4 _LensDisplayCombiner;
    float _LensDisplayEnabled;

    // Objective offsets (external API): per tube, xyz where its objective sits relative to the eye
    // it serves, in metres of view space (x right, y up, z forward); w 1 when set.
    float4 _LensObjective0;
    float4 _LensObjective1;
    float4 _LensObjective2;
    float4 _LensObjective3;
    float _LensObjectiveEnabled;
    // x, y: the camera projection's scale (m00, m11); z, w: its off-centre terms (m02, m12).
    float4 _LensProjection;

    // See-through eyepieces (external API): per tube, the share of the direct view the eyepiece's
    // combiner passes (0 = a conventional, opaque eyepiece), and the bright-light cutoff (0 = none;
    // otherwise how far past the point where the tube can no longer turn its gain down the scene
    // may get before the tube shuts off).
    float4 _LensSeeThrough;
    float4 _LensBrightCutoff;
    float4 _LensSeeThroughTint;
    float _LensSeeThroughEnabled;

    // Image tubes (external API), per tube: where one differs from the goggle's settings, its phosphor, gain limit
    // and noise. Marks: one channel per tube, 0.5 clean. Empty: no tube there, 1 = the direct view.
    float _LensTubesEnabled;
    float4 _LensPhosphor0;
    float4 _LensPhosphor1;
    float4 _LensPhosphor2;
    float4 _LensPhosphor3;
    float4 _LensEVLimit;
    float4 _LensNoiseScale;
    float4 _LensFixedPattern;
    float4 _LensScintillation;
    // Per tube: blur in pixels (standard deviation), bloom against the goggle's, and light added before the gain.
    float _LensImageEnabled;
    float4 _LensBlurPixels;
    float4 _LensHalo;
    float4 _LensGlow;
    sampler2D _LensMarksTex;
    float _LensMarksEnabled;
    float4 _LensEmpty;
    float _LensEmptyEnabled;
    // rgb: lamps inside the housing. a: 0 the goggle's own two lenses, 1 plain windows.
    float4 _LensEmptyLight;

    struct v2f
    {
        float4 position : SV_POSITION;
        float2 uv : TEXCOORD0;
    };

    struct LensDomainData
    {
        float valid;
        float ownerIndex;
        float distortionWeight;
        float seamWeight;
        float outerEdgeDistance;
        float2 outwardNormal;
        float distortionMultiplier;
        float outerVignetteMultiplier;
    };

    v2f Vert(appdata_img v)
    {
        v2f o;
        o.position = UnityObjectToClipPos(v.vertex);
        o.uv = v.texcoord;
        return o;
    }

    float2 OrientedUV(float2 uv, float4 texelSize)
    {
        #if UNITY_UV_STARTS_AT_TOP
        if (texelSize.y < 0.0)
            uv.y = 1.0 - uv.y;
        #endif
        return uv;
    }

    float2 NearestTexelCenter(float2 screenUV, float4 texelSize)
    {
        float2 textureSize = max(abs(texelSize.zw), 1.0);
        float2 pixel = floor(saturate(screenUV) * textureSize);
        pixel = min(pixel, textureSize - 1.0);
        return (pixel + 0.5) / textureSize;
    }

    float4 SampleSource(float2 screenUV)
    {
        return tex2D(
            _MainTex,
            OrientedUV(screenUV, _MainTex_TexelSize)
        );
    }

    float SampleRawDepth(float2 screenUV)
    {
        float2 depthUV = OrientedUV(screenUV, _CameraDepthTexture_TexelSize);
        return SAMPLE_DEPTH_TEXTURE(_CameraDepthTexture, depthUV);
    }

    float EyeDepth(float2 screenUV)
    {
        return LinearEyeDepth(SampleRawDepth(screenUV));
    }

    float NearCoC(float2 screenUV)
    {
        float depth = EyeDepth(screenUV);
        return 1.0 - smoothstep(
            _NearBlurStart,
            max(_NearBlurEnd, _NearBlurStart + 0.001),
            depth);
    }

    // NearCoC for a tube stopped down to a relative aperture (1 = fully open, same as NearCoC).
    // The near edge of sharp focus moves in with the aperture diameter.
    float NearCoCForAperture(float2 screenUV, float aperture)
    {
        float depth = EyeDepth(screenUV);
        float blurStart = _NearBlurStart * aperture;
        float blurEnd = _NearBlurEnd * aperture;
        return 1.0 - smoothstep(
            blurStart,
            max(blurEnd, blurStart + 0.001),
            depth);
    }

    float Luminance(float3 color)
    {
        float3 sensitivity = max(_SpectralSensitivity, 0.0);
        sensitivity /= max(dot(sensitivity, float3(1.0, 1.0, 1.0)), 0.0001);
        return dot(max(color, 0.0), sensitivity);
    }

    float Hash12(float2 p)
    {
        float3 p3 = frac(float3(p.xyx) * 0.1031);
        p3 += dot(p3, p3.yzx + 33.33);
        return frac((p3.x + p3.y) * p3.z);
    }

    float Hash13(float3 p3)
    {
        p3 = frac(p3 * 0.1031);
        p3 += dot(p3, p3.zyx + 31.32);
        return frac((p3.x + p3.y) * p3.z);
    }

    float ValueNoise(float2 p)
    {
        float2 cell = floor(p);
        float2 f = frac(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = Hash12(cell);
        float b = Hash12(cell + float2(1.0, 0.0));
        float c = Hash12(cell + float2(0.0, 1.0));
        float d = Hash12(cell + 1.0);
        return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
    }

    float SamePixel(float2 a, float2 b)
    {
        float2 difference = abs(a - b);
        return 1.0 - step(0.5, max(difference.x, difference.y));
    }

    float2 CardinalDirection(float randomValue)
    {
        float choice = floor(saturate(randomValue) * 3.9999);
        if (choice < 0.5)
            return float2(1.0, 0.0);
        if (choice < 1.5)
            return float2(-1.0, 0.0);
        if (choice < 2.5)
            return float2(0.0, 1.0);
        return float2(0.0, -1.0);
    }

    float2 KeepStepInsideTile(float2 position, float2 direction)
    {
        float2 nextPosition = position + direction;
        if (nextPosition.x < 0.0 || nextPosition.x > 2.0 ||
            nextPosition.y < 0.0 || nextPosition.y > 2.0)
            return -direction;
        return direction;
    }

    float GaussianHash(float2 cell, float frame)
    {
        float h0 = Hash12(cell + float2(frame * 0.071, frame * 0.113));
        float h1 = Hash12(cell.yx + float2(frame * 0.173, frame * 0.197) + 19.19);
        float h2 = Hash12(cell * 1.731 + float2(frame * 0.233, frame * 0.269) + 47.47);
        float h3 = Hash12(cell.yx * 2.113 + float2(frame * 0.307, frame * 0.331) + 73.73);
        return (h0 + h1 + h2 + h3 - 2.0) * 1.7320508;
    }

    float2 OpticTextureUV(float2 screenUV)
    {
        float screenAspect = _SourceSize.x / max(_SourceSize.y, 1.0);
        float2 centered = screenUV - _LensCenter;
        centered.x *= screenAspect / max(_OpticTextureAspect, 0.0001);
        return centered / max(_OpticTextureScale, 0.0001) + 0.5;
    }

    float TextureUVBounds(float2 uv)
    {
        float2 aboveMinimum = step(float2(0.0, 0.0), uv);
        float2 belowMaximum = step(uv, float2(1.0, 1.0));
        return aboveMinimum.x * aboveMinimum.y * belowMaximum.x * belowMaximum.y;
    }

    float EffectLensMask(float2 screenUV)
    {
        float2 lensUV = OpticTextureUV(screenUV);
        float alpha = tex2D(_LensTexture, saturate(lensUV)).a;
        float feather = max(_LensAlphaFeather, 0.00001);
        float transparentArea = 1.0 - smoothstep(
            _LensAlphaCutoff - feather,
            _LensAlphaCutoff + feather,
            alpha);
        return saturate(transparentArea) * TextureUVBounds(lensUV);
    }

    float3 ApplyMaskOverlay(float3 baseColor, float2 screenUV)
    {
        float2 overlayUV = OpticTextureUV(screenUV);
        // Clamping deliberately extends an authored opaque housing to the sides.
        float4 overlay = tex2D(_MaskOverlay, saturate(overlayUV));
        return lerp(baseColor, overlay.rgb, saturate(overlay.a));
    }

    float4 LensDefinitionAt(float index)
    {
        float4 result = _LensDefinition0;
        if (index > 0.5)
            result = _LensDefinition1;
        if (index > 1.5)
            result = _LensDefinition2;
        if (index > 2.5)
            result = _LensDefinition3;
        return result;
    }

    float LensDefinitionEnabledAt(float index)
    {
        float result = _LensDefinitionEnabled.x;
        if (index > 0.5)
            result = _LensDefinitionEnabled.y;
        if (index > 1.5)
            result = _LensDefinitionEnabled.z;
        if (index > 2.5)
            result = _LensDefinitionEnabled.w;
        return step(0.5, result);
    }

    float LensFusionGroupAt(float index)
    {
        float result = _LensFusionGroups.x;
        if (index > 0.5)
            result = _LensFusionGroups.y;
        if (index > 1.5)
            result = _LensFusionGroups.z;
        if (index > 2.5)
            result = _LensFusionGroups.w;
        return result;
    }

    float LensDividerEnabled(float firstIndex, float secondIndex)
    {
        float groupsDiffer = step(
            0.25,
            abs(LensFusionGroupAt(firstIndex) -
                LensFusionGroupAt(secondIndex)));
        float bothEnabled = LensDefinitionEnabledAt(firstIndex) *
            LensDefinitionEnabledAt(secondIndex);
        return groupsDiffer * bothEnabled;
    }

    float LensVignetteMultiplierAt(float index)
    {
        float result = _LensVignetteMultipliers.x;
        if (index > 0.5)
            result = _LensVignetteMultipliers.y;
        if (index > 1.5)
            result = _LensVignetteMultipliers.z;
        if (index > 2.5)
            result = _LensVignetteMultipliers.w;
        return max(result, 0.0);
    }

    float2 LensPhysicalOffset(float2 opticUV, float2 centerUV)
    {
        float2 offset = opticUV - centerUV;
        offset.x *= max(_OpticTextureAspect, 0.0001);
        return offset;
    }

    float LensPower(float2 opticUV, float4 definition)
    {
        float2 offset = LensPhysicalOffset(opticUV, definition.xy);
        return dot(offset, offset) - definition.z * definition.z;
    }

    // ---- External lens inputs (RealisticNightVisionRenderer.ExternalApi.cs) ----

    float ExternalLensComponent(float4 values, float index)
    {
        float result = values.x;
        if (index > 0.5)
            result = values.y;
        if (index > 1.5)
            result = values.z;
        if (index > 2.5)
            result = values.w;
        return result;
    }

    // How much each tube of the owner's fusion group counts at this pixel. Where tubes of a group overlap
    // the eyes fuse them. A tube's share falls to nothing toward its own edge, so with different things on
    // the tubes the picture passes from one to the other gradually instead of showing the outline of
    // each. The owner always counts a little: one tube on its own weighs the same everywhere.
    float4 ExternalTubeWeights(float2 opticUV, float ownerIndex)
    {
        float4 weights = float4(0.0, 0.0, 0.0, 0.0);
        float ownerGroup = LensFusionGroupAt(ownerIndex);

        [unroll]
        for (int k = 0; k < 4; k++)
        {
            float index = (float)k;
            float4 definition = LensDefinitionAt(index);
            float radius = max(definition.z, 0.0001);
            float inside = 1.0 - length(LensPhysicalOffset(opticUV, definition.xy)) / radius;
            float weight = smoothstep(0.0, 0.5, inside) *
                LensDefinitionEnabledAt(index) *
                (1.0 - step(0.25, abs(LensFusionGroupAt(index) - ownerGroup)));
            if (abs(index - ownerIndex) < 0.25)
                weight = max(weight, 0.001);
            weights += weight * float4(k == 0, k == 1, k == 2, k == 3);
        }

        return weights / max(dot(weights, float4(1.0, 1.0, 1.0, 1.0)), 0.0001);
    }

    // A per-tube value as the eyes fuse it: one tube's accessory fades across the overlap instead of
    // cutting off at the seam.
    float ExternalFusedLensValue(float4 values, float2 opticUV, float ownerIndex)
    {
        if (all(values == 1.0) || ownerIndex < -0.5)
            return 1.0;

        return dot(values, ExternalTubeWeights(opticUV, ownerIndex));
    }

    // As ExternalFusedLensValue, but leaning to the smallest value: a tube counts in full once it has a
    // third of the picture.
    float ExternalFusedLensMin(float4 values, float2 opticUV, float ownerIndex)
    {
        if (all(values == 1.0) || ownerIndex < -0.5)
            return 1.0;

        float4 weights = ExternalTubeWeights(opticUV, ownerIndex);
        float4 seen = lerp(float4(1.0, 1.0, 1.0, 1.0), values, saturate(weights * 3.0));
        return min(min(seen.x, seen.y), min(seen.z, seen.w));
    }

    float4 ExternalInjectParamsAt(float index)
    {
        float4 result = _LensInjectParams0;
        if (index > 0.5)
            result = _LensInjectParams1;
        if (index > 1.5)
            result = _LensInjectParams2;
        if (index > 2.5)
            result = _LensInjectParams3;
        return result;
    }

    // Injected light for one tube at this pixel: the injection texture's red channel inside a
    // circle centred on the tube (x = fraction of the tube radius, y = edge softness in optic
    // texture heights), scaled by z. Already in tube-input units: no spectral conversion.
    float ExternalInjectionAt(float2 screenUV, float lensIndex)
    {
        float4 parameters = ExternalInjectParamsAt(lensIndex);
        if (parameters.w < 0.5 || LensDefinitionEnabledAt(lensIndex) < 0.5)
            return 0.0;

        float4 definition = LensDefinitionAt(lensIndex);
        float2 offset = LensPhysicalOffset(OpticTextureUV(screenUV), definition.xy);
        float radius = definition.z * parameters.x;
        float mask = 1.0 - smoothstep(
            radius - max(parameters.y, 0.00001),
            radius,
            length(offset));
        if (mask <= 0.0)
            return 0.0;

        float image = tex2Dlod(
            _LensInjectTex,
            float4(OrientedUV(screenUV, _LensInjectTex_TexelSize), 0.0, 0.0)).r;
        return max(image, 0.0) * parameters.z * mask;
    }

    // Injection as the eye sees it. Each tube amplifies its own: gains holds a factor per tube (1 for the
    // light itself). Where fused tubes overlap, a picture in one eye against a plain view in the other
    // keeps most of its strength (the eyes favour the one with contours), so it is the fused share or 85%
    // of the strongest, whichever is more.
    float ExternalFusedInjection(float2 sampleUV, float2 opticUV, float ownerIndex, float4 gains)
    {
        if (_LensInjectEnabled < 0.5 || ownerIndex < -0.5)
            return 0.0;

        float4 weights = ExternalTubeWeights(opticUV, ownerIndex);
        float4 injection = float4(
            ExternalInjectionAt(sampleUV, 0.0),
            ExternalInjectionAt(sampleUV, 1.0),
            ExternalInjectionAt(sampleUV, 2.0),
            ExternalInjectionAt(sampleUV, 3.0)) * gains * step(0.00001, weights);
        float strongest = max(max(injection.x, injection.y), max(injection.z, injection.w));
        return max(dot(injection, weights), strongest * 0.85);
    }

    // Rear-projection display, as the eye sees it through the eyepiece: rgb is the display's
    // light (its own colour, never amplified), a is how much of the tube image passes the beam
    // combiner. Averaged over the owner's fusion group where tubes overlap, like the values above.
    float4 ExternalFusedDisplay(float2 sampleUV, float2 opticUV, float ownerIndex)
    {
        if (_LensDisplayEnabled < 0.5)
            return float4(0.0, 0.0, 0.0, 1.0);

        float ownerGroup = LensFusionGroupAt(ownerIndex);
        float brightness = ExternalLensComponent(_LensDisplayBrightness, ownerIndex);
        float combiner = ExternalLensComponent(_LensDisplayCombiner, ownerIndex);
        float count = 1.0;

        [unroll]
        for (int k = 0; k < 4; k++)
        {
            float index = (float)k;
            if (abs(index - ownerIndex) < 0.25 ||
                LensDefinitionEnabledAt(index) < 0.5 ||
                abs(LensFusionGroupAt(index) - ownerGroup) > 0.25 ||
                LensPower(opticUV, LensDefinitionAt(index)) > 0.0)
                continue;

            brightness += ExternalLensComponent(_LensDisplayBrightness, index);
            combiner += ExternalLensComponent(_LensDisplayCombiner, index);
            count += 1.0;
        }

        brightness /= count;
        combiner /= count;

        float3 light = float3(0.0, 0.0, 0.0);
        if (brightness > 0.0)
        {
            float4 display = tex2Dlod(
                _LensDisplayTex,
                float4(OrientedUV(sampleUV, _LensDisplayTex_TexelSize), 0.0, 0.0));
            light = max(display.rgb, 0.0) * saturate(display.a) * brightness;
        }

        return float4(light, combiner);
    }

    // One tube's blemishes at this pixel: x what they leave of its picture, y the glow they add.
    float2 TubeMarksAt(float index, float2 opticUV)
    {
        float4 definition = LensDefinitionAt(index);
        float2 local = LensPhysicalOffset(opticUV, definition.xy) / max(definition.z, 0.0001);
        float4 texel = tex2Dlod(_LensMarksTex, float4(saturate(local * 0.5 + 0.5), 0.0, 0.0));
        float value = ExternalLensComponent(texel, index) * 255.0;
        return float2(saturate(value / 128.0), saturate((value - 128.0) / 127.0));
    }

    // As the eyes fuse them: a spot on one tube is half there where another tube shows the same place clean.
    float2 FusedTubeMarks(float2 opticUV, float4 weights)
    {
        return TubeMarksAt(0.0, opticUV) * weights.x +
            TubeMarksAt(1.0, opticUV) * weights.y +
            TubeMarksAt(2.0, opticUV) * weights.z +
            TubeMarksAt(3.0, opticUV) * weights.w;
    }

    // Through a housing with no image tube in it. The objective and the eyepiece are left, too far apart to work together:
    // a small round patch of the scene in the middle, out of focus, dim and upside down (turning it is the tube's job), and
    // the dark inside of the barrel around it. Fused tubes show one patch.
    float3 HollowView(float2 screenUV, float2 opticUV, float ownerIndex)
    {
        float ownerGroup = LensFusionGroupAt(ownerIndex);
        float3 middle = float3(0.0, 0.0, 0.0);
        float count = 0.0;

        [unroll]
        for (int k = 0; k < 4; k++)
        {
            float4 definition = LensDefinitionAt((float)k);
            float counts = LensDefinitionEnabledAt((float)k) *
                step(0.5, ExternalLensComponent(_LensEmpty, (float)k)) *
                (1.0 - step(0.25, abs(LensFusionGroupAt((float)k) - ownerGroup)));
            middle += definition.xyz * counts;
            count += counts;
        }

        middle /= max(count, 1.0);

        float radius = max(middle.z, 0.0001);
        float2 local = LensPhysicalOffset(opticUV, middle.xy) / radius;
        float2 radiusUV = float2(_SourceSize.y / max(_SourceSize.x, 1.0), 1.0) * radius * _OpticTextureScale;
        float2 middleUV = screenUV - local * radiusUV;
        float away = length(local);

        // The patch holds most of what the goggle would show.
        float2 seenUV = middleUV - local * 1.9 * radiusUV;
        float3 blurred = float3(0.0, 0.0, 0.0);
        float turn = Hash12(floor(screenUV * _SourceSize.xy)) * 6.2831853;

        [loop]
        for (int tap = 0; tap < 40; tap++)
        {
            float angle = tap * 2.3999632 + turn;
            float reach = sqrt((tap + 0.5) / 40.0) * 0.2;
            float2 at = seenUV + float2(cos(angle), sin(angle)) * reach * radiusUV;
            blurred += SampleSource(saturate(at)).rgb;
        }

        blurred /= 40.0;

        float visible = 1.0 - smoothstep(0.33, 0.47, away);
        float falloff = 1.0 - 0.35 * saturate(away / 0.45);
        // Coated glass passes a little less blue.
        float3 result = blurred * float3(1.0, 0.94, 0.8) * visible * falloff;

        // Lens edges and threads catch some of the light that comes in.
        float rings = exp(-pow((away - 0.56) / 0.02, 2.0)) * 0.6 +
            exp(-pow((away - 0.74) / 0.035, 2.0)) +
            exp(-pow((away - 0.9) / 0.02, 2.0)) * 0.7;
        float side = 0.55 + 0.45 * dot(local / max(away, 0.0001), float2(0.25, -0.97));
        result += blurred * float3(1.0, 0.9, 0.8) * (rings * side * 0.13 + 0.03 * (1.0 - 0.5 * away));

        // Plain windows instead of lenses: the scene as it is, a little dimmer.
        result = lerp(result, SampleSource(screenUV).rgb * 0.8, saturate(_LensEmptyLight.a));

        // Lamps in the barrel shine on its wall, and off both windows into the eye.
        float wall = 0.35 + 0.95 * pow(saturate(away), 3.0) + rings * 0.35;
        result += _LensEmptyLight.rgb * wall;

        return result;
    }

    float OpticDistanceToPixels(float distance)
    {
        return distance *
            max(_OpticTextureScale, 0.0001) *
            max(_SourceSize.y, 1.0);
    }

    void ConsiderFusionOuterDistance(
        float candidateIndex,
        float4 candidateDefinition,
        float candidateEnabled,
        float2 opticUV,
        float ownerFusionGroup,
        inout float outerDistance)
    {
        if (candidateEnabled < 0.5 ||
            abs(LensFusionGroupAt(candidateIndex) - ownerFusionGroup) > 0.25)
            return;

        float2 offset = LensPhysicalOffset(opticUV, candidateDefinition.xy);
        float radialDistance = length(offset);
        if (radialDistance > candidateDefinition.z)
            return;

        // The visible edge of a fused overlap is the union boundary.
        float clearance = candidateDefinition.z - radialDistance;
        outerDistance = max(outerDistance, clearance);
    }

    void AccumulateFusionDistortionFrame(
        float candidateIndex,
        float4 candidateDefinition,
        float candidateEnabled,
        float2 opticUV,
        float ownerFusionGroup,
        float outerDistance,
        inout float2 normalSum,
        inout float multiplierSum,
        inout float weightSum)
    {
        if (candidateEnabled < 0.5 ||
            abs(LensFusionGroupAt(candidateIndex) - ownerFusionGroup) > 0.25)
            return;

        float2 offset = LensPhysicalOffset(opticUV, candidateDefinition.xy);
        float radialDistance = length(offset);
        if (radialDistance > candidateDefinition.z)
            return;

        float clearance = candidateDefinition.z - radialDistance;
        float clearanceDeltaPixels = OpticDistanceToPixels(
            max(outerDistance - clearance, 0.0));
        float handoffWidthPixels = max(
            abs(_MultiLensDistortionWidthPixels) * 0.2,
            1.0);
        float weight = 1.0 - smoothstep(
            0.0,
            handoffWidthPixels,
            clearanceDeltaPixels);

        normalSum += offset / max(radialDistance, 0.00001) * weight;
        multiplierSum += candidateDefinition.w * weight;
        weightSum += weight;
    }

    void AccumulateFusionVignette(
        float candidateIndex,
        float4 candidateDefinition,
        float candidateEnabled,
        float2 opticUV,
        float ownerFusionGroup,
        float outerDistance,
        inout float vignetteSum,
        inout float weightSum)
    {
        if (candidateEnabled < 0.5 ||
            abs(LensFusionGroupAt(candidateIndex) - ownerFusionGroup) > 0.25)
            return;

        float radialDistance = length(LensPhysicalOffset(
            opticUV, candidateDefinition.xy));
        float clearance = candidateDefinition.z - radialDistance;
        float blendWidth = max(_MultiLensOuterVignetteWidth * 0.15, 0.002);
        float weight = 1.0 - smoothstep(
            0.0,
            blendWidth,
            max(outerDistance - clearance, 0.0));
        vignetteSum += LensVignetteMultiplierAt(candidateIndex) * weight;
        weightSum += weight;
    }

    void ChooseLensOwner(
        float power,
        float inside,
        float index,
        inout float bestPower,
        inout float ownerIndex)
    {
        if (inside > 0.5 && power < bestPower)
        {
            bestPower = power;
            ownerIndex = index;
        }
    }

    void ConsiderLensSeam(
        float candidateIndex,
        float4 candidateDefinition,
        float candidatePower,
        float candidateInside,
        float ownerIndex,
        float4 ownerDefinition,
        float ownerPower,
        inout float seamValid,
        inout float seamDistance)
    {
        if (candidateInside < 0.5 ||
            abs(candidateIndex - ownerIndex) < 0.25 ||
            LensDividerEnabled(ownerIndex, candidateIndex) < 0.5)
            return;

        float2 ownerCenter = ownerDefinition.xy - 0.5;
        float2 candidateCenter = candidateDefinition.xy - 0.5;
        ownerCenter.x *= max(_OpticTextureAspect, 0.0001);
        candidateCenter.x *= max(_OpticTextureAspect, 0.0001);
        float2 centerDelta = candidateCenter - ownerCenter;
        float centerDistance = length(centerDelta);

        float intersects = step(
            abs(ownerDefinition.z - candidateDefinition.z) + 0.00001,
            centerDistance);
        intersects *= step(
            centerDistance,
            ownerDefinition.z + candidateDefinition.z - 0.00001);
        if (intersects < 0.5 || centerDistance < 0.00001)
            return;

        float distanceToRadicalAxis = max(candidatePower - ownerPower, 0.0) /
            max(2.0 * centerDistance, 0.00001);
        if (distanceToRadicalAxis < seamDistance)
        {
            seamValid = 1.0;
            seamDistance = distanceToRadicalAxis;
        }
    }

    LensDomainData EvaluateLensDomain(float2 screenUV)
    {
        LensDomainData domain;
        domain.valid = 0.0;
        domain.ownerIndex = -1.0;
        domain.distortionWeight = 0.0;
        domain.seamWeight = 0.0;
        domain.outerEdgeDistance = 1000000.0;
        domain.outwardNormal = float2(0.0, 0.0);
        domain.distortionMultiplier = 0.0;
        domain.outerVignetteMultiplier = 0.0;

        float2 opticUV = OpticTextureUV(screenUV);
        if (TextureUVBounds(opticUV) < 0.5)
            return domain;

        float4 powers = float4(1000000.0, 1000000.0, 1000000.0, 1000000.0);
        float4 inside = float4(0.0, 0.0, 0.0, 0.0);

        if (_LensDefinitionEnabled.x > 0.5)
        {
            powers.x = LensPower(opticUV, _LensDefinition0);
            inside.x = step(powers.x, 0.0);
        }
        if (_LensDefinitionEnabled.y > 0.5)
        {
            powers.y = LensPower(opticUV, _LensDefinition1);
            inside.y = step(powers.y, 0.0);
        }
        if (_LensDefinitionEnabled.z > 0.5)
        {
            powers.z = LensPower(opticUV, _LensDefinition2);
            inside.z = step(powers.z, 0.0);
        }
        if (_LensDefinitionEnabled.w > 0.5)
        {
            powers.w = LensPower(opticUV, _LensDefinition3);
            inside.w = step(powers.w, 0.0);
        }

        float bestPower = 1000000.0;
        float ownerIndex = -1.0;
        ChooseLensOwner(powers.x, inside.x, 0.0, bestPower, ownerIndex);
        ChooseLensOwner(powers.y, inside.y, 1.0, bestPower, ownerIndex);
        ChooseLensOwner(powers.z, inside.z, 2.0, bestPower, ownerIndex);
        ChooseLensOwner(powers.w, inside.w, 3.0, bestPower, ownerIndex);
        if (ownerIndex < -0.5)
            return domain;

        float4 ownerDefinition = LensDefinitionAt(ownerIndex);
        float ownerFusionGroup = LensFusionGroupAt(ownerIndex);
        float outerDistance = 0.0;

        ConsiderFusionOuterDistance(
            0.0, _LensDefinition0, _LensDefinitionEnabled.x,
            opticUV, ownerFusionGroup, outerDistance);
        ConsiderFusionOuterDistance(
            1.0, _LensDefinition1, _LensDefinitionEnabled.y,
            opticUV, ownerFusionGroup, outerDistance);
        ConsiderFusionOuterDistance(
            2.0, _LensDefinition2, _LensDefinitionEnabled.z,
            opticUV, ownerFusionGroup, outerDistance);
        ConsiderFusionOuterDistance(
            3.0, _LensDefinition3, _LensDefinitionEnabled.w,
            opticUV, ownerFusionGroup, outerDistance);

        float2 outerNormalSum = float2(0.0, 0.0);
        float outerDistortionMultiplierSum = 0.0;
        float outerDistortionWeightSum = 0.0;
        AccumulateFusionDistortionFrame(
            0.0, _LensDefinition0, _LensDefinitionEnabled.x,
            opticUV, ownerFusionGroup, outerDistance,
            outerNormalSum, outerDistortionMultiplierSum,
            outerDistortionWeightSum);
        AccumulateFusionDistortionFrame(
            1.0, _LensDefinition1, _LensDefinitionEnabled.y,
            opticUV, ownerFusionGroup, outerDistance,
            outerNormalSum, outerDistortionMultiplierSum,
            outerDistortionWeightSum);
        AccumulateFusionDistortionFrame(
            2.0, _LensDefinition2, _LensDefinitionEnabled.z,
            opticUV, ownerFusionGroup, outerDistance,
            outerNormalSum, outerDistortionMultiplierSum,
            outerDistortionWeightSum);
        AccumulateFusionDistortionFrame(
            3.0, _LensDefinition3, _LensDefinitionEnabled.w,
            opticUV, ownerFusionGroup, outerDistance,
            outerNormalSum, outerDistortionMultiplierSum,
            outerDistortionWeightSum);

        float2 outerNormal = outerNormalSum /
            max(outerDistortionWeightSum, 0.00001);
        outerNormal /= max(length(outerNormal), 0.00001);
        float outerDistortionMultiplier =
            outerDistortionMultiplierSum /
            max(outerDistortionWeightSum, 0.00001);

        float outerVignetteSum = 0.0;
        float outerVignetteWeight = 0.0;
        AccumulateFusionVignette(
            0.0, _LensDefinition0, _LensDefinitionEnabled.x,
            opticUV, ownerFusionGroup, outerDistance,
            outerVignetteSum, outerVignetteWeight);
        AccumulateFusionVignette(
            1.0, _LensDefinition1, _LensDefinitionEnabled.y,
            opticUV, ownerFusionGroup, outerDistance,
            outerVignetteSum, outerVignetteWeight);
        AccumulateFusionVignette(
            2.0, _LensDefinition2, _LensDefinitionEnabled.z,
            opticUV, ownerFusionGroup, outerDistance,
            outerVignetteSum, outerVignetteWeight);
        AccumulateFusionVignette(
            3.0, _LensDefinition3, _LensDefinitionEnabled.w,
            opticUV, ownerFusionGroup, outerDistance,
            outerVignetteSum, outerVignetteWeight);
        float outerVignetteMultiplier = outerVignetteSum /
            max(outerVignetteWeight, 0.00001);

        float seamValid = 0.0;
        float seamDistance = 1000000.0;
        ConsiderLensSeam(
            0.0, _LensDefinition0, powers.x, inside.x,
            ownerIndex, ownerDefinition, bestPower,
            seamValid, seamDistance);
        ConsiderLensSeam(
            1.0, _LensDefinition1, powers.y, inside.y,
            ownerIndex, ownerDefinition, bestPower,
            seamValid, seamDistance);
        ConsiderLensSeam(
            2.0, _LensDefinition2, powers.z, inside.z,
            ownerIndex, ownerDefinition, bestPower,
            seamValid, seamDistance);
        ConsiderLensSeam(
            3.0, _LensDefinition3, powers.w, inside.w,
            ownerIndex, ownerDefinition, bestPower,
            seamValid, seamDistance);

        float seamBand = seamValid * (1.0 - smoothstep(
            0.0, max(_LensSeamWidth, 0.00001), seamDistance));
        float outerDistancePixels = OpticDistanceToPixels(outerDistance);
        float edgeBand = 1.0 - smoothstep(
            0.0,
            max(_MultiLensDistortionWidthPixels, 0.00001),
            outerDistancePixels);

        domain.valid = 1.0;
        domain.ownerIndex = ownerIndex;
        domain.distortionWeight = pow(
            saturate(edgeBand),
            max(_MultiLensDistortionFalloff, 0.01));
        domain.seamWeight = saturate(seamBand);
        domain.outerEdgeDistance = outerDistance;
        domain.outwardNormal = outerNormal;
        domain.distortionMultiplier = outerDistortionMultiplier;
        domain.outerVignetteMultiplier = outerVignetteMultiplier;
        return domain;
    }

    float LensOwnerAtOpticUV(float2 opticUV)
    {
        float bestPower = 1000000.0;
        float ownerIndex = -1.0;
        float power = 0.0;

        if (_LensDefinitionEnabled.x > 0.5)
        {
            power = LensPower(opticUV, _LensDefinition0);
            ChooseLensOwner(power, step(power, 0.0), 0.0, bestPower, ownerIndex);
        }
        if (_LensDefinitionEnabled.y > 0.5)
        {
            power = LensPower(opticUV, _LensDefinition1);
            ChooseLensOwner(power, step(power, 0.0), 1.0, bestPower, ownerIndex);
        }
        if (_LensDefinitionEnabled.z > 0.5)
        {
            power = LensPower(opticUV, _LensDefinition2);
            ChooseLensOwner(power, step(power, 0.0), 2.0, bestPower, ownerIndex);
        }
        if (_LensDefinitionEnabled.w > 0.5)
        {
            power = LensPower(opticUV, _LensDefinition3);
            ChooseLensOwner(power, step(power, 0.0), 3.0, bestPower, ownerIndex);
        }
        return ownerIndex;
    }

    float LensOwnerOnly(float2 screenUV)
    {
        float2 opticUV = OpticTextureUV(screenUV);
        if (TextureUVBounds(opticUV) < 0.5 ||
            EffectLensMask(screenUV) <= 0.0001)
            return -1.0;
        return LensOwnerAtOpticUV(opticUV);
    }

    float4 SampleOpticalHazeTexel(float2 pixel, float2 textureSize)
    {
        pixel = clamp(pixel, 0.0, textureSize - 1.0);
        float2 screenUV = (pixel + 0.5) / textureSize;
        return tex2D(
            _OpticalHazeTex,
            OrientedUV(screenUV, _OpticalHazeTex_TexelSize));
    }

    float OpticalHazeTagMatch(float sampleTag, float expectedTag)
    {
        // Fifths remain distinct in both floating-point and UNorm fallback RTs.
        return 1.0 - step(0.01, abs(sampleTag - expectedTag));
    }

    void AccumulateOpticalHazeTexel(
        float2 pixel,
        float bilinearWeight,
        float2 textureSize,
        float expectedTag,
        inout float3 colorSum,
        inout float weightSum)
    {
        float4 sampleValue = SampleOpticalHazeTexel(pixel, textureSize);
        float acceptedWeight = bilinearWeight *
            OpticalHazeTagMatch(sampleValue.a, expectedTag);
        colorSum += sampleValue.rgb * acceptedWeight;
        weightSum += acceptedWeight;
    }

    float3 SampleOpticalHaze(float2 screenUV, float3 sharpColor)
    {
        if (_OpticalHazeTextureAvailable < 0.5)
            return sharpColor;

        float centerOwner = LensOwnerOnly(screenUV);
        if (centerOwner < -0.5)
            return sharpColor;

        float expectedTag =
            (LensFusionGroupAt(centerOwner) + 1.0) * 0.2;
        float2 textureSize = max(
            abs(_OpticalHazeTex_TexelSize.zw),
            1.0);
        float2 texturePosition = saturate(screenUV) * textureSize - 0.5;
        float2 basePixel = floor(texturePosition);
        float2 blend = frac(texturePosition);

        float3 colorSum = float3(0.0, 0.0, 0.0);
        float weightSum = 0.0;
        AccumulateOpticalHazeTexel(
            basePixel,
            (1.0 - blend.x) * (1.0 - blend.y),
            textureSize,
            expectedTag,
            colorSum,
            weightSum);
        AccumulateOpticalHazeTexel(
            basePixel + float2(1.0, 0.0),
            blend.x * (1.0 - blend.y),
            textureSize,
            expectedTag,
            colorSum,
            weightSum);
        AccumulateOpticalHazeTexel(
            basePixel + float2(0.0, 1.0),
            (1.0 - blend.x) * blend.y,
            textureSize,
            expectedTag,
            colorSum,
            weightSum);
        AccumulateOpticalHazeTexel(
            basePixel + float2(1.0, 1.0),
            blend.x * blend.y,
            textureSize,
            expectedTag,
            colorSum,
            weightSum);

        if (weightSum <= 0.00001)
            return sharpColor;
        return colorSum / weightSum;
    }

    float LensTopologyTapWeight(float centerOwner, float2 sampleScreenUV)
    {
        float sampleOwner = LensOwnerOnly(sampleScreenUV);
        if (sampleOwner < -0.5)
            return 0.0;
        float centerGroup = LensFusionGroupAt(centerOwner);
        float sampleGroup = LensFusionGroupAt(sampleOwner);
        return 1.0 - step(0.25, abs(sampleGroup - centerGroup));
    }

    float3 SampleFusionSafeSource(
        float2 screenUV,
        float centerOwner,
        float3 fallbackColor,
        out float sampleValid)
    {
        sampleValid = 0.0;
        if (centerOwner < -0.5)
            return fallbackColor;

        float2 textureSize = max(abs(_MainTex_TexelSize.zw), 1.0);
        float2 boundedUV = saturate(screenUV);
        float2 texturePosition = boundedUV * textureSize - 0.5;
        float2 basePixel = floor(texturePosition);
        float2 blend = frac(texturePosition);

        float2 pixel0 = clamp(basePixel, 0.0, textureSize - 1.0);
        float2 pixel1 = clamp(
            basePixel + float2(1.0, 0.0), 0.0, textureSize - 1.0);
        float2 pixel2 = clamp(
            basePixel + float2(0.0, 1.0), 0.0, textureSize - 1.0);
        float2 pixel3 = clamp(
            basePixel + float2(1.0, 1.0), 0.0, textureSize - 1.0);
        float support =
            (1.0 - blend.x) * (1.0 - blend.y) *
                LensTopologyTapWeight(
                    centerOwner, (pixel0 + 0.5) / textureSize) +
            blend.x * (1.0 - blend.y) *
                LensTopologyTapWeight(
                    centerOwner, (pixel1 + 0.5) / textureSize) +
            (1.0 - blend.x) * blend.y *
                LensTopologyTapWeight(
                    centerOwner, (pixel2 + 0.5) / textureSize) +
            blend.x * blend.y *
                LensTopologyTapWeight(
                    centerOwner, (pixel3 + 0.5) / textureSize);

        if (support < 0.99999)
            return fallbackColor;
        sampleValid = 1.0;
        return SampleSource(boundedUV).rgb;
    }

    float LensBlurTapWeight(float centerOwner, float2 sampleScreenUV)
    {
        if (_BlurDomainIsolation < 0.5)
            return 1.0;
        return LensTopologyTapWeight(centerOwner, sampleScreenUV);
    }

    float4 LensFusionChannelMask(float ownerIndex)
    {
        float group = LensFusionGroupAt(ownerIndex);
        return 1.0 - step(
            float4(0.25, 0.25, 0.25, 0.25),
            abs(float4(0.0, 1.0, 2.0, 3.0) - group));
    }

    float BloomSignalFromSample(float4 bloomSample, float ownerIndex)
    {
        return ownerIndex > -0.5
            ? dot(bloomSample, LensFusionChannelMask(ownerIndex))
            : 0.0;
    }

    float2 DistortedUV(float2 uv, out LensDomainData domain)
    {
        domain = EvaluateLensDomain(uv);
        if (domain.valid > 0.5 && _LensEdgeDistortionEnabled > 0.5)
        {
            float screenAspect = _SourceSize.x / max(_SourceSize.y, 1.0);
            float2 screenNormal = float2(
                domain.outwardNormal.x / max(screenAspect, 0.0001),
                domain.outwardNormal.y);
            float warpPixels = _MultiLensDistortionStrengthPixels *
                domain.distortionMultiplier * domain.distortionWeight;
            float warpUVPerScreenHeight = warpPixels /
                max(_SourceSize.y, 1.0);
            return clamp(
                uv - screenNormal * warpUVPerScreenHeight,
                0.0,
                1.0);
        }
        return uv;
    }

    float4 NearPremultipliedSample(float2 screenUV)
    {
        screenUV = clamp(screenUV, 0.0, 1.0);
        // Stopped down by the smallest external aperture (1 when none is set: the same as
        // NearCoC). Otherwise objects the iris brings into focus would still be gathered into the
        // blur and spread over the composite by the foreground term.
        float coc = NearCoCForAperture(screenUV, clamp(_LensApertureMin, 0.001, 1.0));
        float3 color = SampleSource(screenUV).rgb;
        return float4(color * coc, coc);
    }

    float3 BloomPrefilter(float3 color)
    {
        float brightness = max(color.r, max(color.g, color.b));
        float knee = max(_BloomThreshold * _BloomSoftKnee, 0.00001);
        float soft = clamp(
            brightness - _BloomThreshold + knee,
            0.0,
            2.0 * knee);
        soft = soft * soft / (4.0 * knee + 0.00001);
        float contribution = max(brightness - _BloomThreshold, soft) /
            max(brightness, 0.00001);
        return max(color, 0.0) * saturate(contribution);
    }

    float4 FragNearPrepare(v2f i) : SV_Target
    {
        float2 footprint = abs(_MainTex_TexelSize.xy) *
            _SourceToTargetScale * 0.32;
        float4 result = NearPremultipliedSample(i.uv) * 4.0;
        result += NearPremultipliedSample(
            i.uv + float2( footprint.x, 0.0)) * 2.0;
        result += NearPremultipliedSample(
            i.uv + float2(-footprint.x, 0.0)) * 2.0;
        result += NearPremultipliedSample(
            i.uv + float2(0.0,  footprint.y)) * 2.0;
        result += NearPremultipliedSample(
            i.uv + float2(0.0, -footprint.y)) * 2.0;
        result += NearPremultipliedSample(
            i.uv + float2( footprint.x,  footprint.y));
        result += NearPremultipliedSample(
            i.uv + float2(-footprint.x,  footprint.y));
        result += NearPremultipliedSample(
            i.uv + float2( footprint.x, -footprint.y));
        result += NearPremultipliedSample(
            i.uv + float2(-footprint.x, -footprint.y));
        return result * (1.0 / 16.0);
    }

    float4 FragGaussian(v2f i) : SV_Target
    {
        float2 offset = abs(_MainTex_TexelSize.xy) * _BlurDirection;
        float centerOwner = -1.0;
        if (_BlurDomainIsolation > 0.5)
        {
            centerOwner = LensOwnerOnly(i.uv);
            if (centerOwner < -0.5)
            {
                if (_BlurPackFusionChannels > 0.5)
                    return float4(0.0, 0.0, 0.0, 0.0);
                float2 centerUV = NearestTexelCenter(
                    i.uv,
                    _MainTex_TexelSize);
                float3 centerColor = tex2D(
                    _MainTex,
                    OrientedUV(centerUV, _MainTex_TexelSize)).rgb;
                return float4(centerColor, 0.0);
            }
        }

        float2 uv0 = clamp(i.uv, 0.0, 1.0);
        float2 uv1 = clamp(i.uv + offset * 1.38461538, 0.0, 1.0);
        float2 uv2 = clamp(i.uv - offset * 1.38461538, 0.0, 1.0);
        float2 uv3 = clamp(i.uv + offset * 3.23076923, 0.0, 1.0);
        float2 uv4 = clamp(i.uv - offset * 3.23076923, 0.0, 1.0);

        if (_BlurDomainIsolation > 0.5 &&
            _BlurPackFusionChannels < 0.5)
        {
            uv0 = NearestTexelCenter(uv0, _MainTex_TexelSize);
            uv1 = NearestTexelCenter(uv1, _MainTex_TexelSize);
            uv2 = NearestTexelCenter(uv2, _MainTex_TexelSize);
            uv3 = NearestTexelCenter(uv3, _MainTex_TexelSize);
            uv4 = NearestTexelCenter(uv4, _MainTex_TexelSize);
        }

        float weight0 = 0.2270270270 * LensBlurTapWeight(centerOwner, uv0);
        float weight1 = 0.3162162162 * LensBlurTapWeight(centerOwner, uv1);
        float weight2 = 0.3162162162 * LensBlurTapWeight(centerOwner, uv2);
        float weight3 = 0.0702702703 * LensBlurTapWeight(centerOwner, uv3);
        float weight4 = 0.0702702703 * LensBlurTapWeight(centerOwner, uv4);

        float4 result = tex2D(
            _MainTex,
            OrientedUV(uv0, _MainTex_TexelSize)) * weight0;
        result += tex2D(
            _MainTex,
            OrientedUV(uv1, _MainTex_TexelSize)) * weight1;
        result += tex2D(
            _MainTex,
            OrientedUV(uv2, _MainTex_TexelSize)) * weight2;
        result += tex2D(
            _MainTex,
            OrientedUV(uv3, _MainTex_TexelSize)) * weight3;
        result += tex2D(
            _MainTex,
            OrientedUV(uv4, _MainTex_TexelSize)) * weight4;
        float totalWeight =
            weight0 + weight1 + weight2 + weight3 + weight4;
        if (_BlurDomainIsolation > 0.5 &&
            _BlurPackFusionChannels < 0.5 &&
            totalWeight <= 0.00001)
        {
            float2 centerUV = clamp(i.uv, 0.0, 1.0);
            result.rgb = tex2D(
                _MainTex,
                OrientedUV(centerUV, _MainTex_TexelSize)).rgb;
        }
        else
        {
            result /= max(totalWeight, 0.00001);
        }

        if (_BlurDomainIsolation > 0.5)
        {
            if (_BlurPackFusionChannels > 0.5)
                result *= LensFusionChannelMask(centerOwner);
            else
                // Encode groups 0..3 as 0.2..0.8 so ARGB32 does not clamp them.
                result.a =
                    (LensFusionGroupAt(centerOwner) + 1.0) * 0.2;
        }
        return result;
    }

    void AccumulateBloomPrefilterTap(
        float2 sampleUV,
        float baseWeight,
        float centerOwner,
        inout float3 color,
        inout float totalWeight)
    {
        sampleUV = clamp(sampleUV, 0.0, 1.0);
        float weight = baseWeight *
            LensTopologyTapWeight(centerOwner, sampleUV);
        color += SampleSource(sampleUV).rgb * weight;
        totalWeight += weight;
    }

    float4 FragBloomPrefilter(v2f i) : SV_Target
    {
        float2 footprint = abs(_MainTex_TexelSize.xy) *
            _SourceToTargetScale * 0.32;
        float centerOwner = LensOwnerOnly(i.uv);
        if (centerOwner < -0.5)
            return float4(0.0, 0.0, 0.0, 0.0);

        float3 color = float3(0.0, 0.0, 0.0);
        float totalWeight = 0.0;
        AccumulateBloomPrefilterTap(
            i.uv, 4.0, centerOwner, color, totalWeight);
        AccumulateBloomPrefilterTap(
            i.uv + float2( footprint.x, 0.0),
            2.0, centerOwner, color, totalWeight);
        AccumulateBloomPrefilterTap(
            i.uv + float2(-footprint.x, 0.0),
            2.0, centerOwner, color, totalWeight);
        AccumulateBloomPrefilterTap(
            i.uv + float2(0.0,  footprint.y),
            2.0, centerOwner, color, totalWeight);
        AccumulateBloomPrefilterTap(
            i.uv + float2(0.0, -footprint.y),
            2.0, centerOwner, color, totalWeight);
        AccumulateBloomPrefilterTap(
            i.uv + float2( footprint.x,  footprint.y),
            1.0, centerOwner, color, totalWeight);
        AccumulateBloomPrefilterTap(
            i.uv + float2(-footprint.x,  footprint.y),
            1.0, centerOwner, color, totalWeight);
        AccumulateBloomPrefilterTap(
            i.uv + float2( footprint.x, -footprint.y),
            1.0, centerOwner, color, totalWeight);
        AccumulateBloomPrefilterTap(
            i.uv + float2(-footprint.x, -footprint.y),
            1.0, centerOwner, color, totalWeight);

        color /= max(totalWeight, 0.00001);

        // External lens inputs. Injection is grey, so Luminance() keeps it unchanged.
        float2 externalOpticUV = OpticTextureUV(i.uv);
        color *= ExternalFusedLensValue(_LensTransmission, externalOpticUV, centerOwner);
        color += ExternalFusedInjection(
            i.uv, externalOpticUV, centerOwner, float4(1.0, 1.0, 1.0, 1.0));

        color = BloomPrefilter(color) * EffectLensMask(i.uv);
        float bloomSignal = Luminance(color);
        return LensFusionChannelMask(centerOwner) * bloomSignal;
    }

    float ExposureWeight(float2 uv)
    {
        float optic = EffectLensMask(uv);
        if (optic <= 0.0001)
            return 0.0;

        float2 opticUV = OpticTextureUV(uv);
        float4 definition = LensDefinitionAt(_ExposureLensIndex);
        float enabled = LensDefinitionEnabledAt(_ExposureLensIndex);
        float inside = step(LensPower(opticUV, definition), 0.0);
        return optic * enabled * inside;
    }

    float ExposureEVAt(float index)
    {
        float exposureEV = tex2D(_ExposureTex0, float2(0.5, 0.5)).r;
        if (index > 0.5)
            exposureEV = tex2D(_ExposureTex1, float2(0.5, 0.5)).r;
        if (index > 1.5)
            exposureEV = tex2D(_ExposureTex2, float2(0.5, 0.5)).r;
        if (index > 2.5)
            exposureEV = tex2D(_ExposureTex3, float2(0.5, 0.5)).r;
        return exposureEV;
    }

    // The scene's average luminance this tube measured this frame (FragExposureAdapt's g).
    float ExposureAverageAt(float index)
    {
        float average = tex2D(_ExposureTex0, float2(0.5, 0.5)).g;
        if (index > 0.5)
            average = tex2D(_ExposureTex1, float2(0.5, 0.5)).g;
        if (index > 1.5)
            average = tex2D(_ExposureTex2, float2(0.5, 0.5)).g;
        if (index > 2.5)
            average = tex2D(_ExposureTex3, float2(0.5, 0.5)).g;
        return average;
    }

    float4 LensObjectiveAt(float index)
    {
        float4 result = _LensObjective0;
        if (index > 0.5)
            result = _LensObjective1;
        if (index > 1.5)
            result = _LensObjective2;
        if (index > 2.5)
            result = _LensObjective3;
        return result;
    }

    // The objective offset as the eyes fuse it. Where tubes of a group overlap, each eye has its own
    // objective's view and the brain merges the two, so the offset passes gradually from one tube's to
    // the other's. Taking only the owner's would cut near things in two at the seam, because the two
    // objectives are offset to opposite sides.
    float4 FusedLensObjective(float2 screenUV, float ownerIndex)
    {
        float4 owner = LensObjectiveAt(ownerIndex);
        float4 weights = ExternalTubeWeights(OpticTextureUV(screenUV), ownerIndex);
        float3 offset =
            _LensObjective0.xyz * weights.x + _LensObjective1.xyz * weights.y +
            _LensObjective2.xyz * weights.z + _LensObjective3.xyz * weights.w;
        return float4(offset, owner.w);
    }

    // Where the point at this inverse depth, along the eye's direction from the objective, is in this
    // camera's image.
    float2 ObjectiveRayUV(float inverseDepth, float3 ray, float3 objective, float2 scale)
    {
        // objective + ray * (depth - objective.z), divided by depth.
        float2 onScreen = objective.xy * inverseDepth + ray.xy * (1.0 - objective.z * inverseDepth);
        return saturate((onScreen * scale + _LensProjection.zw) * 0.5 + 0.5);
    }

    // Objective offset (external API): follows the objective's line of sight through the scene's depth to the first surface
    // it meets, and returns where that is in this camera's image. Where it passes behind something near, the edge
    // is drawn out over the gap, because this image doesn't hold what is behind.
    float2 ObjectiveParallaxUV(float2 screenUV, float2 eyepieceUV, float ownerIndex)
    {
        if (_LensObjectiveEnabled < 0.5 || ownerIndex < -0.5)
            return eyepieceUV;

        float4 objective = FusedLensObjective(screenUV, ownerIndex);
        if (objective.w < 0.5)
            return eyepieceUV;

        float2 scale = max(abs(_LensProjection.xy), 0.0001);
        float3 ray = float3((eyepieceUV * 2.0 - 1.0 - _LensProjection.zw) / scale, 1.0);

        // Even steps in inverse depth are even steps across the image. Each pixel starts part of a step
        // along, so the edges drawn out over gaps end in grain, not in stairs.
        const float nearest = 1.0 / 0.2;
        const int steps = 32;
        float start = Hash13(float3(floor(screenUV * _SourceSize.xy), 7.0));
        float before = nearest;
        float after = nearest;
        float found = 0.0;

        [unroll]
        for (int k = 0; k < steps; k++)
        {
            if (found < 0.5)
            {
                float inverseDepth = nearest * (1.0 - ((float)k + start) / (float)steps);
                float2 uv = ObjectiveRayUV(inverseDepth, ray, objective.xyz, scale);
                before = after;
                after = inverseDepth;
                found = step(EyeDepth(uv) * inverseDepth, 1.0);
            }
        }

        // Nothing nearer than the last step: the rest of the way, to infinity.
        if (found < 0.5)
        {
            before = after;
            after = 0.0;
        }

        [unroll]
        for (int refine = 0; refine < 6; refine++)
        {
            float middle = (before + after) * 0.5;
            float2 uv = ObjectiveRayUV(middle, ray, objective.xyz, scale);
            if (EyeDepth(uv) * middle <= 1.0)
                after = middle;
            else
                before = middle;
        }

        return ObjectiveRayUV(after, ray, objective.xyz, scale);
    }

    // Bright-light cutoff (external API), 1 tube on - 0 tube off. Image intensifiers protect the tube
    // in bright light: the power supply turns the gain down, and past what that can handle the tube
    // shuts off. Measured from this tube's own exposure: 1 where the scene is just bright enough that
    // the tube is at its lowest gain, and the cutoff's value past that.
    float BrightCutoffAt(float ownerIndex)
    {
        float cutoff = ExternalLensComponent(_LensBrightCutoff, ownerIndex);
        if (cutoff <= 0.0 || _AutoExposure < 0.5)
            return 1.0;

        float lowestGainLuminance = max(_ExposureTarget, 0.0001) * exp2(-_ExposureEVMinMax.x);
        float brightness = ExposureAverageAt(ownerIndex) / max(lowestGainLuminance, 0.0001);
        return 1.0 - smoothstep(cutoff, cutoff * 3.0, brightness);
    }

    // The cutoff as the eyes fuse it: each tube measures its own light, so one may be further shut than
    // the other, which must not show as a line where they meet.
    float FusedBrightCutoff(float2 screenUV, float ownerIndex)
    {
        float4 weights = ExternalTubeWeights(OpticTextureUV(screenUV), ownerIndex);
        return dot(weights, float4(
            BrightCutoffAt(0.0), BrightCutoffAt(1.0), BrightCutoffAt(2.0), BrightCutoffAt(3.0)));
    }

    void BlendFusionTubeExposure(
        float index,
        float4 definition,
        float enabled,
        float2 opticUV,
        float ownerIndex,
        float ownerFusionGroup,
        float ownerGain,
        inout float fusedGain)
    {
        if (enabled < 0.5 ||
            abs(index - ownerIndex) < 0.25 ||
            abs(LensFusionGroupAt(index) - ownerFusionGroup) > 0.25 ||
            LensPower(opticUV, definition) > 0.0)
            return;

        float2 offset = LensPhysicalOffset(opticUV, definition.xy);
        float clearancePixels = OpticDistanceToPixels(
            definition.z - length(offset));
        float fusionWeight = smoothstep(
            0.0,
            24.0,
            max(clearancePixels, 0.0));
        float candidateGain = exp2(ExposureEVAt(index));
        float higherGain = max(ownerGain, candidateGain);
        fusedGain = max(
            fusedGain,
            lerp(ownerGain, higherGain, fusionWeight));
    }

    float FusedTubeExposureEV(float2 screenUV, float ownerIndex)
    {
        float2 opticUV = OpticTextureUV(screenUV);
        if (TextureUVBounds(opticUV) < 0.5 || ownerIndex < -0.5)
            return 0.0;

        float ownerFusionGroup = LensFusionGroupAt(ownerIndex);
        float ownerGain = exp2(ExposureEVAt(ownerIndex));
        float fusedGain = ownerGain;
        BlendFusionTubeExposure(
            0.0, _LensDefinition0, _LensDefinitionEnabled.x,
            opticUV, ownerIndex, ownerFusionGroup, ownerGain, fusedGain);
        BlendFusionTubeExposure(
            1.0, _LensDefinition1, _LensDefinitionEnabled.y,
            opticUV, ownerIndex, ownerFusionGroup, ownerGain, fusedGain);
        BlendFusionTubeExposure(
            2.0, _LensDefinition2, _LensDefinitionEnabled.z,
            opticUV, ownerIndex, ownerFusionGroup, ownerGain, fusedGain);
        BlendFusionTubeExposure(
            3.0, _LensDefinition3, _LensDefinitionEnabled.w,
            opticUV, ownerIndex, ownerFusionGroup, ownerGain, fusedGain);
        return log2(max(fusedGain, 0.0001));
    }

    float4 FragLuminancePrefilter(v2f i) : SV_Target
    {
        float2 footprint = abs(_MainTex_TexelSize.xy) *
            _SourceToTargetScale * 0.32;
        float3 color = SampleSource(i.uv).rgb * 4.0;
        color += SampleSource(
            i.uv + float2( footprint.x, 0.0)).rgb * 2.0;
        color += SampleSource(
            i.uv + float2(-footprint.x, 0.0)).rgb * 2.0;
        color += SampleSource(
            i.uv + float2(0.0,  footprint.y)).rgb * 2.0;
        color += SampleSource(
            i.uv + float2(0.0, -footprint.y)).rgb * 2.0;
        color += SampleSource(
            i.uv + float2( footprint.x,  footprint.y)).rgb;
        color += SampleSource(
            i.uv + float2(-footprint.x,  footprint.y)).rgb;
        color += SampleSource(
            i.uv + float2( footprint.x, -footprint.y)).rgb;
        color += SampleSource(
            i.uv + float2(-footprint.x, -footprint.y)).rgb;
        color *= 1.0 / 16.0;

        float weight = ExposureWeight(i.uv);
        float luminance = Luminance(color) *
            ExternalLensComponent(_LensTransmission, _ExposureLensIndex);
        if (_LensInjectEnabled > 0.5)
            // A quarter of it: the tube's protection does turn down for a bright display, but in full it
            // would black out the scene around the picture.
            luminance += ExternalInjectionAt(i.uv, _ExposureLensIndex) * 0.25;
        float logLuminance = log2(max(luminance, 0.0001));
        return float4(
            logLuminance * weight,
            weight,
            luminance * weight,
            1.0);
    }

    float4 FragLuminanceDownsample(v2f i) : SV_Target
    {
        float2 texel = abs(_MainTex_TexelSize.xy) * 0.5;
        float2 uv = OrientedUV(i.uv, _MainTex_TexelSize);
        float4 result = tex2D(
            _MainTex, uv + float2( texel.x,  texel.y));
        result += tex2D(
            _MainTex, uv + float2(-texel.x,  texel.y));
        result += tex2D(
            _MainTex, uv + float2( texel.x, -texel.y));
        result += tex2D(
            _MainTex, uv + float2(-texel.x, -texel.y));
        return result * 0.25;
    }

    float4 FragExposureAdapt(v2f i) : SV_Target
    {
        float3 accumulated = tex2D(
            _MainTex,
            OrientedUV(float2(0.5, 0.5), _MainTex_TexelSize)).rgb;
        float geometricLuminance = exp2(
            accumulated.x / max(accumulated.y, 0.0001));
        float arithmeticLuminance = accumulated.z /
            max(accumulated.y, 0.0001);
        float averageLuminance = lerp(
            geometricLuminance,
            arithmeticLuminance,
            saturate(_HighlightProtection));
        float targetEV = log2(
            max(_ExposureTarget, 0.0001) /
            max(averageLuminance, 0.0001));
        float highestEV = _ExposureEVMinMax.y +
            ExternalLensComponent(_LensGainHeadroom, _ExposureLensIndex);
        targetEV = clamp(
            targetEV,
            _ExposureEVMinMax.x,
            highestEV);

        float previousEV = tex2D(
            _ExposureHistory,
            float2(0.5, 0.5)).r;
        // An iris turning (external API) changes the light by a known amount: the gain follows in the
        // same frame instead of chasing it, which would make the picture pump with every click.
        if (abs(_ExposureTransmissionShift) > 0.0001)
            previousEV = clamp(previousEV + _ExposureTransmissionShift,
                _ExposureEVMinMax.x, highestEV);
        if (_ExposureHistoryValid < 0.5)
            previousEV = targetEV;

        float speed = targetEV < previousEV
            ? _AdaptationSpeeds.x
            : _AdaptationSpeeds.y;
        float blend = 1.0 - exp(
            -max(speed, 0.0) * max(_DeltaTime, 0.0));
        float adaptedEV = lerp(
            previousEV,
            targetEV,
            saturate(blend));
        return float4(
            adaptedEV,
            averageLuminance,
            exp2(adaptedEV),
            1.0);
    }

    float4 FragComposite(v2f i) : SV_Target
    {
        float4 original = SampleSource(i.uv);
        float lensMask = EffectLensMask(i.uv);

        // The scene remains untouched outside the texture-defined aperture.
        if (lensMask <= 0.0001)
        {
            float3 outsideOnly = ApplyMaskOverlay(original.rgb, i.uv);
            return float4(outsideOnly, original.a);
        }

        LensDomainData lensDomain;
        float2 warpedUV = DistortedUV(i.uv, lensDomain);
        // Where the eyepiece looks. The rear display and a clip-on's collimated injection (external API) both
        // sit at a fixed direction in the tube, so the objective's parallax must not move them.
        float2 eyepieceUV = warpedUV;
        // An objective not in line with its eyepiece (external API) sees from its own position.
        warpedUV = ObjectiveParallaxUV(i.uv, warpedUV, lensDomain.ownerIndex);
        float3 sharpScene = SampleSource(warpedUV).rgb;

        // What the image tubes can't resolve (external API): the centre and a ring around it, together a blur of the
        // wanted width.
        if (_LensImageEnabled > 0.5 && lensDomain.ownerIndex > -0.5)
        {
            float blurPixels = dot(
                ExternalTubeWeights(OpticTextureUV(i.uv), lensDomain.ownerIndex),
                _LensBlurPixels);
            if (blurPixels > 0.25)
            {
                float2 across = blurPixels * 1.58 / max(_SourceSize.xy, 1.0);
                float2 diagonal = across * 0.7071;
                float3 ring =
                    SampleSource(saturate(warpedUV + float2(across.x, 0.0))).rgb +
                    SampleSource(saturate(warpedUV - float2(across.x, 0.0))).rgb +
                    SampleSource(saturate(warpedUV + float2(0.0, across.y))).rgb +
                    SampleSource(saturate(warpedUV - float2(0.0, across.y))).rgb +
                    SampleSource(saturate(warpedUV + diagonal)).rgb +
                    SampleSource(saturate(warpedUV - diagonal)).rgb +
                    SampleSource(saturate(warpedUV + float2(diagonal.x, -diagonal.y))).rgb +
                    SampleSource(saturate(warpedUV + float2(-diagonal.x, diagonal.y))).rgb;
                sharpScene = sharpScene * 0.2 + ring * 0.1;
            }
        }

        float3 opticalScene = sharpScene;

        if (_OpticalHazeEnabled > 0.5)
        {
            float edgeWeight = 0.0;
            if (lensDomain.valid > 0.5)
            {
                float edgeDistancePixels = OpticDistanceToPixels(
                    lensDomain.outerEdgeDistance);
                float edgeBand = 1.0 - smoothstep(
                    0.0,
                    max(_OpticalHazeEdgeWidthPixels, 0.00001),
                    edgeDistancePixels);
                edgeWeight = pow(
                    saturate(edgeBand),
                    _OpticalHazeFalloff);
            }

            float3 hazeColor = SampleOpticalHaze(warpedUV, sharpScene);
            float hazeStrength = lerp(
                _OpticalHazeCenterStrength,
                _OpticalHazeEdgeStrength,
                edgeWeight);
            opticalScene = lerp(sharpScene, hazeColor, hazeStrength);
            opticalScene += hazeColor *
                (_OpticalHazeVeilStrength * edgeWeight);

            if (lensDomain.valid > 0.5 &&
                edgeWeight > 0.00001 &&
                abs(_ChromaticAberrationPixels) > 0.00001)
            {
                float screenAspect = _SourceSize.x /
                    max(_SourceSize.y, 1.0);
                float2 radialScreenNormal = float2(
                    lensDomain.outwardNormal.x /
                        max(screenAspect, 0.0001),
                    lensDomain.outwardNormal.y);
                float2 chromaticOffset = radialScreenNormal *
                    (_ChromaticAberrationPixels /
                        max(_SourceSize.y, 1.0));
                float centerOwner = LensOwnerOnly(warpedUV);
                float2 redUV = clamp(
                    warpedUV + chromaticOffset,
                    0.0,
                    1.0);
                float2 blueUV = clamp(
                    warpedUV - chromaticOffset,
                    0.0,
                    1.0);
                float2 chromaticGuardOffset = radialScreenNormal *
                    (sign(_ChromaticAberrationPixels) * 0.75 /
                        max(_SourceSize.y, 1.0));
                float chromaticCenterValid;
                float redValid;
                float blueValid;
                float redDomainValid = centerOwner > -0.5
                    ? LensTopologyTapWeight(centerOwner, redUV) *
                        LensTopologyTapWeight(
                            centerOwner,
                            redUV + chromaticGuardOffset)
                    : 0.0;
                float blueDomainValid = centerOwner > -0.5
                    ? LensTopologyTapWeight(centerOwner, blueUV) *
                        LensTopologyTapWeight(
                            centerOwner,
                            blueUV - chromaticGuardOffset)
                    : 0.0;
                float3 chromaticCenter = SampleFusionSafeSource(
                    warpedUV,
                    centerOwner,
                    sharpScene,
                    chromaticCenterValid);
                float red = SampleFusionSafeSource(
                    redUV,
                    centerOwner,
                    chromaticCenter,
                    redValid).r;
                float blue = SampleFusionSafeSource(
                    blueUV,
                    centerOwner,
                    chromaticCenter,
                    blueValid).b;
                float3 chromaticDelta = float3(
                    (red - chromaticCenter.r) *
                        (redValid * redDomainValid),
                    0.0,
                    (blue - chromaticCenter.b) *
                        (blueValid * blueDomainValid));
                opticalScene += chromaticDelta *
                    (edgeWeight * chromaticCenterValid);
            }
        }

        if (_NearBlurEnabled > 0.5)
        {
            // Fused tubes: the sharper eye's image wins (binocular blur suppression), so the
            // smallest aperture among the tubes fused here sets the focus.
            float lensAperture = ExternalFusedLensMin(
                _LensAperture,
                OpticTextureUV(i.uv),
                lensDomain.ownerIndex);
            float centerCoC = NearCoCForAperture(warpedUV, lensAperture);
            float4 nearSample = tex2D(_NearBlurTex, warpedUV);
            float3 nearColor = nearSample.rgb /
                max(nearSample.a, 0.0001);
            // The prepass already weights by the stopped-down CoC, so a smaller aperture shrinks
            // how far blurred foreground spreads.
            float blurBlend = max(
                centerCoC,
                nearSample.a * _ForegroundExpansion);
            blurBlend = saturate(blurBlend * _NearBlurStrength);
            opticalScene = lerp(opticalScene, nearColor, blurBlend);
        }

        float exposureEV = FusedTubeExposureEV(
            i.uv,
            lensDomain.ownerIndex);
        exposureEV = lerp(
            _ManualExposureEV,
            min(exposureEV, _ManualExposureEVLimit),
            saturate(_AutoExposure));
        float totalGain = max(_GlobalGainMultiplier, 0.0) * exp2(exposureEV);

        // External lens inputs: each tube on its own gain, for tubes whose light is not all the same.
        float2 externalOpticUV = OpticTextureUV(i.uv);
        float externalTransmission = 1.0;
        float externalExtraEV = 0.0;
        float4 externalTubeGain = float4(1.0, 1.0, 1.0, 1.0);
        if (lensDomain.ownerIndex > -0.5 &&
            (_LensInjectEnabled > 0.5 || _LensTubesEnabled > 0.5 || _LensImageEnabled > 0.5 || any(_LensTransmission != 1.0)))
        {
            float4 tubeEV = float4(ExposureEVAt(0.0), ExposureEVAt(1.0),
                ExposureEVAt(2.0), ExposureEVAt(3.0));
            tubeEV = lerp(min(_ManualExposureEV.xxxx, _LensEVLimit),
                min(tubeEV, _LensEVLimit + _LensGainHeadroom),
                saturate(_AutoExposure));
            externalTubeGain = max(_GlobalGainMultiplier, 0.0) * exp2(tubeEV);

            if (_LensTubesEnabled > 0.5 || any(_LensTransmission != 1.0))
            {
                // What the eyes see where tubes overlap is the average of the tubes' own pictures. Taking
                // the highest gain (the fused gain above) would amplify the open tube's light by the
                // stopped-down tube's gain.
                externalTransmission = ExternalFusedLensValue(
                    _LensTransmission, externalOpticUV, lensDomain.ownerIndex);
                totalGain = ExternalFusedLensValue(
                    _LensTransmission * externalTubeGain,
                    externalOpticUV,
                    lensDomain.ownerIndex) / max(externalTransmission, 0.0001);
                externalExtraEV = dot(
                    clamp(tubeEV - _LensEVLimit, 0.0, _LensGainHeadroom),
                    ExternalTubeWeights(externalOpticUV, lensDomain.ownerIndex));
            }
        }

        // Image tubes (external API) that differ: what each contributes is mixed the way the eyes do, its colour by
        // how bright it is.
        float4 tubeWeights = float4(0.0, 0.0, 0.0, 0.0);
        float3 phosphor = _PhosphorTint.rgb;
        float tubeNoise = 1.0;
        float tubeFixedPattern = _FixedPatternNoise;
        float tubeScintillation = _Scintillation;
        if (lensDomain.ownerIndex > -0.5 &&
            (_LensTubesEnabled > 0.5 || _LensImageEnabled > 0.5 || _LensMarksEnabled > 0.5 || _LensEmptyEnabled > 0.5))
        {
            tubeWeights = ExternalTubeWeights(externalOpticUV, lensDomain.ownerIndex);
            if (_LensTubesEnabled > 0.5)
            {
                float4 light = tubeWeights * _LensTransmission * externalTubeGain;
                phosphor = (_LensPhosphor0.rgb * light.x + _LensPhosphor1.rgb * light.y +
                    _LensPhosphor2.rgb * light.z + _LensPhosphor3.rgb * light.w) /
                    max(dot(light, float4(1.0, 1.0, 1.0, 1.0)), 0.00001);
                tubeNoise = dot(tubeWeights, _LensNoiseScale);
                tubeFixedPattern = dot(tubeWeights, _LensFixedPattern);
                tubeScintillation = dot(tubeWeights, _LensScintillation);
            }
        }

        // Keep raw scene light independent from gain, bloom and tube output.
        // It is also the sole input to the local noise-visibility mask.
        // External lens inputs: transmission dims the scene light only; injected light is added
        // after the spectral conversion and the near blur, so it stays sharp and counts as input.
        float rawSceneLuminance = max(Luminance(opticalScene), 0.0) * externalTransmission;
        float signal = rawSceneLuminance * totalGain;

        if (_LensInjectEnabled > 0.5)
        {
            // Amplified by the gain of the tube it goes into, not the fused gain: that is the highest of
            // the overlapping tubes, and the injection has turned its own tube's gain down.
            signal += ExternalFusedInjection(
                eyepieceUV,
                externalOpticUV,
                lensDomain.ownerIndex,
                externalTubeGain);
            rawSceneLuminance += ExternalFusedInjection(
                eyepieceUV,
                externalOpticUV,
                lensDomain.ownerIndex,
                float4(1.0, 1.0, 1.0, 1.0));
        }

        if (_BloomEnabled > 0.5)
        {
            float bloom = BloomSignalFromSample(
                tex2D(_BloomTex, warpedUV),
                lensDomain.ownerIndex);
            float wideBloom = BloomSignalFromSample(
                tex2D(_BloomWideTex, warpedUV),
                lensDomain.ownerIndex) * 0.67;
            // A tube with a bigger halo spreads it wider, not only brighter.
            float halo = _LensImageEnabled > 0.5 && lensDomain.ownerIndex > -0.5
                ? dot(tubeWeights, _LensHalo)
                : 1.0;
            bloom = bloom * (0.5 + 0.5 * halo) + wideBloom * halo * halo;
            signal += bloom * totalGain * _BloomIntensity;
        }

        // The tubes' own light in the dark (external API), amplified like the scene.
        if (_LensImageEnabled > 0.5)
            signal += dot(tubeWeights, _LensGlow * externalTubeGain);

        // Preserve over-range tube energy until after phosphor coloration.
        // Clipping each RGB channel at the end lets intense highlights converge
        // toward white, matching the response of the old shader.
        float tube = max(signal, 0.0);

        // Local input light decides where noise is visible. Gain independently
        // controls how strongly the tube amplifies the remaining noise.
        float noiseFadeStart = max(_NoiseFadeStartLuminance, 0.0);
        float noiseFadeEnd = max(
            _NoiseFadeEndLuminance,
            noiseFadeStart + 0.0001);
        float localNoiseVisibility = 1.0 - smoothstep(
            noiseFadeStart,
            noiseFadeEnd,
            rawSceneLuminance);
        float effectiveGainEV = log2(max(totalGain, 0.0001));
        float gainLevel = saturate(
            (effectiveGainEV - _ExposureEVMinMax.x) /
            max(_ExposureEVMinMax.y - _ExposureEVMinMax.x, 0.0001));
        // Past the normal maximum (external API's spare gain) fewer photons make the picture: more grain.
        float gainNoiseBoost = lerp(0.65, 1.65, gainLevel) * (1.0 + 0.25 * externalExtraEV);

        float2 pixel = i.uv * _SourceSize.xy;
        float grainSize = max(_GrainPixelSize, 0.5);
        float frame = fmod(
            floor(_EffectTime * max(_NoiseRefreshRate, 1.0)),
            4096.0);
        float2 fineCell = floor(pixel / grainSize);
        float2 coarseCell = floor(pixel / (grainSize * 3.0));
        float fineNoise = GaussianHash(fineCell, frame);
        float coarseNoise = GaussianHash(
            coarseCell,
            floor(frame * 0.53) + 137.0);
        float fixedPattern = (
            ValueNoise(pixel / 48.0 + 17.1) - 0.5) * 2.0;
        fixedPattern += (
            Hash12(floor(pixel / 5.0) + 91.7) - 0.5) * 0.45;

        float fixedPatternVisibility = lerp(0.7, 1.4, gainLevel);
        tube *= 1.0 + fixedPattern * tubeFixedPattern *
            fixedPatternVisibility * localNoiseVisibility;
        float sigma = _ReadNoise +
            _ShotNoise * sqrt(max(tube, 0.001));
        sigma *= gainNoiseBoost;
        float noise = fineNoise * sigma;
        noise += coarseNoise * _CoarseNoise *
            gainNoiseBoost;
        noise *= localNoiseVisibility * tubeNoise;

        float scintillationVisibility = saturate(
            0.15 + gainLevel * 0.85);
        float baseEventProbability = lerp(
            0.0005,
            0.0020,
            scintillationVisibility);

        // One possible cluster is generated per 3x3-pixel tile. Dividing by
        // the average two-pixel cluster size keeps density 1 close to the old
        // per-pixel event count while allowing connected one-to-three-pixel
        // shapes without a spatial trajectory.
        float2 scintillationPixel = floor(pixel);
        float2 scintillationTile = floor(scintillationPixel / 3.0);
        float2 pixelInTile = scintillationPixel - scintillationTile * 3.0;
        float tileEventProbability = saturate(
            baseEventProbability * 4.5 * max(_ScintillationDensity, 0.0));
        tileEventProbability *= step(0.0001, localNoiseVisibility);
        float tileEventHash = Hash13(float3(scintillationTile, frame));
        float clusterExists = step(
            1.0 - tileEventProbability,
            tileEventHash);

        float clusterPixel = 0.0;
        if (clusterExists > 0.5)
        {
        float anchorXHash = Hash13(float3(
            scintillationTile + 17.3,
            frame + 131.0));
        float anchorYHash = Hash13(float3(
            scintillationTile.yx + 43.7,
            frame + 277.0));
        float2 anchorPixel = floor(
            float2(anchorXHash, anchorYHash) * 3.0);

        float directionHash = Hash13(float3(
            scintillationTile + 89.1,
            frame + 419.0));
        float2 firstDirection = CardinalDirection(directionHash);
        firstDirection = KeepStepInsideTile(anchorPixel, firstDirection);
        float2 secondPixel = anchorPixel + firstDirection;

        float shapeHash = Hash13(float3(
            scintillationTile.yx + 157.3,
            frame + 613.0));
        float2 secondDirection = shapeHash < 0.5
            ? float2(-firstDirection.y, firstDirection.x)
            : float2(firstDirection.y, -firstDirection.x);

        float2 thirdCandidate = secondPixel + secondDirection;
        bool thirdOutside =
            thirdCandidate.x < 0.0 || thirdCandidate.x > 2.0 ||
            thirdCandidate.y < 0.0 || thirdCandidate.y > 2.0;
        if (thirdOutside)
        {
            secondDirection = -secondDirection;
            thirdCandidate = secondPixel + secondDirection;
        }

        float sizeHash = Hash13(float3(
            scintillationTile + 223.9,
            frame + 811.0));
        float clusterSize = 1.0 + floor(sizeHash * 3.0);
        clusterPixel = SamePixel(pixelInTile, anchorPixel);
        clusterPixel = max(
            clusterPixel,
            step(1.5, clusterSize) * SamePixel(pixelInTile, secondPixel));
        clusterPixel = max(
            clusterPixel,
            step(2.5, clusterSize) * SamePixel(pixelInTile, thirdCandidate));
        }

        float scintillationAmplitude = tubeScintillation *
            lerp(0.2, 1.4, scintillationVisibility) *
            (1.25 - saturate(tube)) *
            localNoiseVisibility;
        noise += clusterExists * clusterPixel * scintillationAmplitude;
        tube = max(tube + noise, 0.0);

        if (_LensMarksEnabled > 0.5 && lensDomain.ownerIndex > -0.5)
        {
            float2 marks = FusedTubeMarks(externalOpticUV, tubeWeights);
            tube = tube * marks.x + marks.y;
        }

        float transmission = 1.0;
        if (_MultiLensVignetteEnabled > 0.5 &&
            lensDomain.valid > 0.5)
        {
            float outerVignette = 1.0 - smoothstep(
                0.0,
                max(_MultiLensOuterVignetteWidth, 0.00001),
                lensDomain.outerEdgeDistance);
            outerVignette = pow(
                saturate(outerVignette),
                max(_MultiLensVignetteFalloff, 0.01));

            float outerLoss = saturate(
                _MultiLensOuterVignetteStrength *
                max(lensDomain.outerVignetteMultiplier, 0.0) *
                outerVignette);
            transmission *= 1.0 - outerLoss;
        }
        tube *= saturate(transmission);

        // Rear-projection display (external API): combined after the tube, so it keeps its own
        // colour and skips gain and noise, but shares the eyepiece's distortion (eyepieceUV),
        // vignette, seams and mask overlay. Neutral (a = 1, rgb = 0) when unused.
        float4 externalDisplay = ExternalFusedDisplay(
            eyepieceUV,
            externalOpticUV,
            lensDomain.ownerIndex);
        float3 nightVision = saturate(
            tube * phosphor * externalDisplay.a +
            externalDisplay.rgb * saturate(transmission));

        if (_LensSeamMode > 0.5 && lensDomain.valid > 0.5)
        {
            float seamComposite = 0.0;
            if (_LensSeamMode < 1.5)
                seamComposite = lensDomain.seamWeight * 0.35;
            else if (_LensSeamMode < 2.5)
                seamComposite = lensDomain.seamWeight;
            else
                seamComposite = step(0.5, lensDomain.seamWeight);
            seamComposite *= saturate(_LensSeamOpacity);
            nightVision = lerp(
                nightVision,
                _LensSeamColor.rgb,
                saturate(seamComposite));
        }

        // See-through eyepiece (external API): the eyepiece's combiner passes part of the direct
        // view, straight and undistorted, and adds the tube's image to it, so the tube's image only
        // stands out while the scene is dark. In bright light the tube cuts out and the direct view
        // is what is left. Neutral (opaque eyepiece) when unused.
        if (_LensSeeThroughEnabled > 0.5 && lensDomain.ownerIndex > -0.5)
        {
            float seeThrough = saturate(ExternalLensComponent(_LensSeeThrough, lensDomain.ownerIndex));
            if (seeThrough > 0.0)
                nightVision = original.rgb * _LensSeeThroughTint.rgb * seeThrough + nightVision * FusedBrightCutoff(i.uv, lensDomain.ownerIndex);
        }

        // No image tube there (external API): that eye looks through the hollow housing. A rear display is behind the tube
        // and still shows. Between the circles there is only housing.
        if (_LensEmptyEnabled > 0.5)
        {
            float empty = lensDomain.ownerIndex > -0.5
                ? saturate(dot(tubeWeights, _LensEmpty))
                : step(dot(step(0.5, _LensDefinitionEnabled), 1.0 - _LensEmpty), 0.01);
            float3 hollow = float3(0.0, 0.0, 0.0);
            [branch]
            if (empty > 0.001 && lensDomain.ownerIndex > -0.5)
                hollow = HollowView(i.uv, externalOpticUV, lensDomain.ownerIndex) *
                    saturate(transmission) * externalDisplay.a +
                    externalDisplay.rgb * saturate(transmission);
            nightVision = lerp(nightVision, saturate(hollow), empty);
        }

        float3 result = lerp(original.rgb, nightVision, lensMask);
        result = ApplyMaskOverlay(result, i.uv);
        return float4(result, original.a);
    }
    ENDCG

    SubShader
    {
        Cull Off ZWrite Off ZTest Always

        // Pass numbers are part of the controller contract. Keep this order.
        Pass
        {
            Name "FINAL_COMPOSITE"
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment FragComposite
            ENDCG
        }

        Pass
        {
            Name "NEAR_DOF_PREPARE"
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment FragNearPrepare
            ENDCG
        }

        Pass
        {
            Name "GAUSSIAN_BLUR"
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment FragGaussian
            ENDCG
        }

        Pass
        {
            Name "BLOOM_PREFILTER"
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment FragBloomPrefilter
            ENDCG
        }

        Pass
        {
            Name "LUMINANCE_PREFILTER"
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment FragLuminancePrefilter
            ENDCG
        }

        Pass
        {
            Name "LUMINANCE_DOWNSAMPLE"
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment FragLuminanceDownsample
            ENDCG
        }

        Pass
        {
            Name "EXPOSURE_ADAPT"
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex Vert
            #pragma fragment FragExposureAdapt
            ENDCG
        }
    }

    Fallback Off
}
