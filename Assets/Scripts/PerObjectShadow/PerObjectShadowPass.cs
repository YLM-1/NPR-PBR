using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

/// <summary>
/// 最小版逐物体阴影 Pass：
/// 1. 收集 casterLayer 里的 Renderer，合并 AABB
/// 2. 从主光方向正交渲染，把深度写进一张 RFloat 的 RT
/// 3. 把 RT 和光源 VP 矩阵广播给所有材质
/// </summary>
public class PerObjectShadowPass : ScriptableRenderPass
{
    private static readonly int shadowMapId = Shader.PropertyToID("_PerObjectShadowMap");
    private static readonly int matrixId = Shader.PropertyToID("_PerObjectShadowMatrix");
    private static readonly int biasId = Shader.PropertyToID("_PerObjectShadowBias");
    private static readonly int strengthId = Shader.PropertyToID("_PerObjectShadowStrength");

    private LayerMask casterLayer;
    private int resolution = 1024;
    private float depthBias = 0.01f;
    private float strength = 1f;
    private float padding = 1.2f;

    private RTHandle shadowMap;
    private Material casterMaterial;

    private readonly List<Renderer> casters = new List<Renderer>();

    public void Setup(LayerMask casterLayer, int resolution, float depthBias, float strength, float padding)
    {
        this.casterLayer = casterLayer;
        this.resolution = Mathf.Max(64, resolution);
        this.depthBias = depthBias;
        this.strength = strength;
        this.padding = padding;
    }

    public override void OnCameraSetup(CommandBuffer cmd, ref RenderingData renderingData)
    {
        var desc = new RenderTextureDescriptor(resolution, resolution, RenderTextureFormat.RFloat, 16)
        {
            msaaSamples = 1,
            useMipMap = false,
            sRGB = false
        };

        RenderingUtils.ReAllocateIfNeeded(
            ref shadowMap,
            desc,
            FilterMode.Point,
            TextureWrapMode.Clamp,
            name: "_PerObjectShadowMap");

        ConfigureTarget(shadowMap);
        ConfigureClear(ClearFlag.All, Color.white);

        if (casterMaterial == null)
        {
            Shader shader = Shader.Find("Hidden/PerObjectShadowCaster");
            if (shader != null)
            {
                casterMaterial = new Material(shader) { hideFlags = HideFlags.HideAndDontSave };
            }
        }
    }



    public override void Execute(ScriptableRenderContext context, ref RenderingData renderingData)
    {
        if (shadowMap == null || casterMaterial == null) return;

        Light sun = RenderSettings.sun;
        if (sun == null || sun.type != LightType.Directional)
        {
            // 没设置 Sun Source 时，退而使用场景里第一盏平行光
            var lights = renderingData.lightData.visibleLights;
            for (int i = 0; i < lights.Length; i++)
            {
                if (lights[i].lightType == LightType.Directional)
                {
                    sun = lights[i].light;
                    break;
                }
            }
        }

        if (sun == null || sun.type != LightType.Directional)
        {
            Shader.SetGlobalFloat(strengthId, 0f);
            return;
        }

        CollectCasters();
        if (casters.Count == 0)
        {
            Shader.SetGlobalFloat(strengthId, 0f);
            return;
        }

        Bounds bounds = casters[0].bounds;
        for (int i = 1; i < casters.Count; i++)
        {
            bounds.Encapsulate(casters[i].bounds);
        }

        // 光源朝向：Light.forward 是光线传播方向
        Vector3 lightDir = -sun.transform.forward;
        Vector3 up = Mathf.Abs(Vector3.Dot(lightDir, Vector3.up)) > 0.99f ? Vector3.forward : Vector3.up;

        float radius = bounds.extents.magnitude * padding + 0.001f;
        Vector3 center = bounds.center;
        Vector3 eye = center - lightDir * (radius * 3f + 1f);

        Matrix4x4 view = Matrix4x4.TRS(eye, Quaternion.LookRotation(lightDir, up), Vector3.one).inverse;
        Matrix4x4 proj = Matrix4x4.Ortho(-radius, radius, -radius, radius, 0.01f, radius * 6f + 2f);
        Matrix4x4 vp = GL.GetGPUProjectionMatrix(proj, true) * view;

        Shader.SetGlobalTexture(shadowMapId, shadowMap.rt);
        Shader.SetGlobalMatrix(matrixId, vp);
        Shader.SetGlobalFloat(biasId, depthBias);
        Shader.SetGlobalFloat(strengthId, strength);

        var sorting = new SortingSettings(renderingData.cameraData.camera)
        {
            criteria = SortingCriteria.CommonOpaque
        };

        var drawing = new DrawingSettings(new ShaderTagId("SRPDefaultUnlit"), sorting)
        {
            overrideMaterial = casterMaterial,
            overrideMaterialPassIndex = 0
        };

        var filtering = new FilteringSettings(RenderQueueRange.all, casterLayer);
        context.DrawRenderers(renderingData.cullResults, ref drawing, ref filtering);
    }

    private void CollectCasters()
    {
        casters.Clear();
        Renderer[] all = Object.FindObjectsOfType<Renderer>();

        for (int i = 0; i < all.Length; i++)
        {
            Renderer r = all[i];
            if (r == null || !r.enabled || !r.gameObject.activeInHierarchy) continue;
            if (r.shadowCastingMode == ShadowCastingMode.Off) continue;
            if (r.GetComponent<MeshRenderer>() == null && r.GetComponent<SkinnedMeshRenderer>() == null) continue;
            if ((casterLayer.value & (1 << r.gameObject.layer)) == 0) continue;

            casters.Add(r);
        }
    }

    public void Dispose()
    {
        if (shadowMap != null)
        {
            shadowMap.Release();
            shadowMap = null;
        }

        if (casterMaterial != null)
        {
            Object.DestroyImmediate(casterMaterial);
            casterMaterial = null;
        }
    }
}
