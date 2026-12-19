using UnityEngine;
using UnityEngine.Experimental.Rendering;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using PerObjectShadowUtil;

namespace PerObjectShadowUtil
{
    public enum PerObjShadowMapResolution
    {
        Low = 1024,
        Medium = 2048,
        High = 4096
    }

    public class PerObjShadowMap : ScriptableRendererFeature
    {
        class CustomRenderPass : ScriptableRenderPass
        {
            private RTHandle m_shadowMapRT;
            private ProfilingSampler m_ProfilingSampler;
            private ShaderTagId m_ShaderTagId;
            private PerObjectShadowCamera m_PerObjectShadowCameraCam;

            private int m_Resolution;
            private float m_DepthBias;
            private float m_SlopeBias;
            private bool m_EnablePCF;

            public CustomRenderPass()
            {
                m_ProfilingSampler = new ProfilingSampler("PerObjShadow");
                m_ShaderTagId = new ShaderTagId("PerObjShadowCaster");
            }

            public void Setup(int resolution, float depthBias, float slopeBias, float angularDiameter, bool enablePCF)
            {
                m_Resolution = resolution;
                m_DepthBias = depthBias;
                m_SlopeBias = slopeBias;
                m_EnablePCF = enablePCF;
            }

            public override void Configure(CommandBuffer cmd, RenderTextureDescriptor cameraTextureDescriptor)
            {
                if (m_PerObjectShadowCameraCam == null)
                {
                    m_PerObjectShadowCameraCam = GameObject.FindObjectOfType<PerObjectShadowCamera>();
                    if (m_PerObjectShadowCameraCam == null)
                    {
                        Debug.LogError("Can't Find Per-Object Shadow Camera!");
                        return;
                    }
                    else
                    {
                        m_PerObjectShadowCameraCam.InitPerObjShadowCamera();
                    }
                }

                if (m_PerObjectShadowCameraCam != null)
                {
                    m_PerObjectShadowCameraCam.UpdatePerObjShadowCamera();
                }

                RenderTextureDescriptor rtDesc = new RenderTextureDescriptor(m_Resolution, m_Resolution, GraphicsFormat.None, GraphicsFormat.D16_UNorm);

                // Point 过滤：PCF 是逐纹素手写 Tent 采样，走原始深度比较，不能对深度本身做双线性插值
                RenderingUtils.ReAllocateIfNeeded(ref m_shadowMapRT, rtDesc, filterMode: FilterMode.Point, wrapMode: TextureWrapMode.Clamp, isShadowMap: true, name: "_PerObjShadowMap");

                ConfigureTarget(m_shadowMapRT);
                ConfigureClear(ClearFlag.All, Color.black);
            }

            public override void Execute(ScriptableRenderContext context, ref RenderingData renderingData)
            {
                if (m_PerObjectShadowCameraCam == null || m_shadowMapRT == null)
                    return;

                CommandBuffer cmd = CommandBufferPool.Get();
                using (new ProfilingScope(cmd, m_ProfilingSampler))
                {
                    context.ExecuteCommandBuffer(cmd);
                    cmd.Clear();

                    Matrix4x4 vp = PerObjectShadowMatrix.projMatrix *PerObjectShadowMatrix.viewMatrix;

                    cmd.SetGlobalMatrix("_PerObjM_VP", vp);
                    context.ExecuteCommandBuffer(cmd);
                    cmd.Clear();

                    FilteringSettings filteringSettings = new FilteringSettings(RenderQueueRange.all);
                    DrawingSettings drawingSettings = CreateDrawingSettings(m_ShaderTagId, ref renderingData, SortingCriteria.CommonOpaque);

                    context.DrawRenderers(renderingData.cullResults, ref drawingSettings, ref filteringSettings);
                    context.ExecuteCommandBuffer(cmd);
                    cmd.Clear();
                    cmd.SetGlobalMatrix("_PerObjM_V", PerObjectShadowMatrix.viewMatrix);
                    cmd.SetGlobalMatrix("_PerObjM_P", PerObjectShadowMatrix.projMatrix);

                    if (m_EnablePCF)
                    {
                        cmd.EnableShaderKeyword("PER_OBJECT_SOFT_SHADOW");
                    }
                    else
                    {
                        cmd.DisableShaderKeyword("PER_OBJECT_SOFT_SHADOW");
                    }

                    cmd.SetGlobalFloat("_PerObjShadowDepthBias", m_DepthBias);
                    cmd.SetGlobalFloat("_PerObjShadowSlopeBias", m_SlopeBias);
                    cmd.SetGlobalTexture("_PerObjShadowMap", m_shadowMapRT);
                    cmd.SetGlobalVector("_PerObjShadowMap_TexelSize",
                        new Vector4(1f / m_Resolution, 1f / m_Resolution, m_Resolution, m_Resolution));

                    // 设置回默认的矩阵
                    cmd.SetViewProjectionMatrices(renderingData.cameraData.GetViewMatrix(), renderingData.cameraData.GetProjectionMatrix());
                }
                context.ExecuteCommandBuffer(cmd);
                cmd.Clear();
                CommandBufferPool.Release(cmd);
            }

            public override void OnCameraCleanup(CommandBuffer cmd)
            {
            }

            public void Dispose()
            {
                m_shadowMapRT?.Release();
                m_shadowMapRT = null;
            }
        }

        private CustomRenderPass m_ScriptablePass;

        [Space(20)]
        public PerObjShadowMapResolution resolution = PerObjShadowMapResolution.High;
        public float depthBias = 0.002f;
        // 掠射角额外深度偏移（反向Z NDC 深度）：NdotL 越小加得越多，
        // 把曲面自身的自阴影交界线推回卡通暗部，消除腿/手臂上的锯齿自阴影边
        public float slopeBias = 0.004f;
        [Range(0, 180)] public float angularDiameter = 30;
        public bool PCF = true;

        /// <inheritdoc/>
        public override void Create()
        {
            if (m_ScriptablePass == null)
            {
                m_ScriptablePass = new CustomRenderPass();
            }

            m_ScriptablePass.Setup((int)resolution, depthBias, slopeBias, angularDiameter, PCF);
            m_ScriptablePass.renderPassEvent = RenderPassEvent.BeforeRenderingOpaques;
        }

        public override void AddRenderPasses(ScriptableRenderer renderer, ref RenderingData renderingData)
        {
            if (m_ScriptablePass == null)
                return;

            m_ScriptablePass.Setup((int)resolution, depthBias, slopeBias, angularDiameter, PCF);
            renderer.EnqueuePass(m_ScriptablePass);
        }

        protected override void Dispose(bool disposing)
        {
            base.Dispose(disposing);
            m_ScriptablePass?.Dispose();
        }
    }
}
