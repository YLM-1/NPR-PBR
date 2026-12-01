using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace UnityEngine.Rendering.Universal
{
    /// <summary>
    /// 第一步：ShadowMap。
    /// 遍历所有投射器，每个物体用主光方向算一个正交相机，把自己的 Renderer 画进一张 RFloat 深度图。
    /// </summary>
    public class PerObjectShadowPass : ScriptableRenderPass
    {
        private const string k_CasterShaderName = "Hidden/PerObjectShadowCaster";
        private const string k_CasterPassName = "PerObjectShadowCaster";
        private static readonly int s_ShadowMatrixId = Shader.PropertyToID("_PerObjectShadowMatrix");

        private readonly List<PerObjectShadowData> m_Data = new List<PerObjectShadowData>();
        private readonly Dictionary<PerObjectShadowProjector, RTHandle> m_ShadowMaps = new Dictionary<PerObjectShadowProjector, RTHandle>();
        private readonly List<PerObjectShadowProjector> m_StaleProjectors = new List<PerObjectShadowProjector>();

        private Material m_CasterMaterial;
        private int m_CasterPass = 0;
        private int m_Resolution = 1024;
        private float m_Padding = 1.2f;

        /// <summary>本帧要处理的投射器数据，给屏幕空间 Pass 用。</summary>
        public List<PerObjectShadowData> Data => m_Data;

        public void Setup(Light light, int resolution, float padding)
        {
            m_Resolution = Mathf.Max(64, resolution);
            m_Padding = padding;
            m_Data.Clear();

            CleanupStaleShadowMaps();

            if (m_CasterMaterial == null)
            {
                Shader shader = Shader.Find(k_CasterShaderName);
                if (shader == null)
                {
                    Debug.LogWarning("PerObjectShadow: 找不到 Hidden/PerObjectShadowCaster");
                    return;
                }

                m_CasterMaterial = new Material(shader) { hideFlags = HideFlags.HideAndDontSave };
                m_CasterPass = m_CasterMaterial.FindPass(k_CasterPassName);
                if (m_CasterPass < 0)
                    m_CasterPass = 0;
            }

            for (int i = 0; i < PerObjectShadowProjector.Active.Count; i++)
            {
                PerObjectShadowProjector projector = PerObjectShadowProjector.Active[i];
                if (projector == null || !projector.IsValid())
                    continue;

                PerObjectShadowUtils.ComputeMatrices(light, projector.GetBounds(), m_Padding, out Matrix4x4 view, out Matrix4x4 proj);

                m_Data.Add(new PerObjectShadowData
                {
                    projector = projector,
                    shadowMap = GetOrCreateShadowMap(projector),
                    shadowMatrix = GL.GetGPUProjectionMatrix(proj, true) * view,
                    clipMatrix = proj * view
                });
            }
        }

        public override void Execute(ScriptableRenderContext context, ref RenderingData renderingData)
        {
            if (m_Data.Count == 0 || m_CasterMaterial == null)
                return;

            CommandBuffer cmd = CommandBufferPool.Get("PerObjectShadow");

            for (int i = 0; i < m_Data.Count; i++)
            {
                PerObjectShadowData data = m_Data[i];
                if (data.projector == null || data.shadowMap == null)
                    continue;

                cmd.SetRenderTarget(data.shadowMap);
                cmd.ClearRenderTarget(true, true, Color.white);
                cmd.SetGlobalMatrix(s_ShadowMatrixId, data.shadowMatrix);

                Renderer[] renderers = data.projector.Renderers;
                if (renderers == null)
                    continue;

                for (int r = 0; r < renderers.Length; r++)
                {
                    Renderer renderer = renderers[r];
                    if (renderer == null)
                        continue;

                    // 一个 Renderer 可能有多个子网格，全部画进去
                    int subMeshCount = renderer.sharedMaterials.Length;
                    for (int s = 0; s < subMeshCount; s++)
                        cmd.DrawRenderer(renderer, m_CasterMaterial, s, m_CasterPass);
                }
            }

            context.ExecuteCommandBuffer(cmd);
            CommandBufferPool.Release(cmd);
        }

        private RTHandle GetOrCreateShadowMap(PerObjectShadowProjector projector)
        {
            m_ShadowMaps.TryGetValue(projector, out RTHandle rt);

            var desc = new RenderTextureDescriptor(m_Resolution, m_Resolution, RenderTextureFormat.RFloat, 16)
            {
                msaaSamples = 1,
                useMipMap = false,
                sRGB = false
            };

            RenderingUtils.ReAllocateIfNeeded(
                ref rt,
                desc,
                FilterMode.Point,
                TextureWrapMode.Clamp,
                name: $"_PerObjectShadowMap_{projector.GetInstanceID()}");

            m_ShadowMaps[projector] = rt;
            return rt;
        }

        private void CleanupStaleShadowMaps()
        {
            m_StaleProjectors.Clear();

            foreach (var kv in m_ShadowMaps)
            {
                if (kv.Key == null || !PerObjectShadowProjector.Active.Contains(kv.Key))
                    m_StaleProjectors.Add(kv.Key);
            }

            for (int i = 0; i < m_StaleProjectors.Count; i++)
            {
                PerObjectShadowProjector key = m_StaleProjectors[i];
                if (m_ShadowMaps.TryGetValue(key, out RTHandle rt))
                    rt?.Release();
                m_ShadowMaps.Remove(key);
            }
        }

        public void Dispose()
        {
            foreach (var kv in m_ShadowMaps)
                kv.Value?.Release();

            m_ShadowMaps.Clear();
            m_Data.Clear();

            if (m_CasterMaterial != null)
                CoreUtils.Destroy(m_CasterMaterial);
            m_CasterMaterial = null;
        }
    }
}
