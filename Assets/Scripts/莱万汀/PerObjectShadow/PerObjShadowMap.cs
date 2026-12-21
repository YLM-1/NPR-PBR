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
        private CustomRenderPass pass;

        public float depthBias = 0.002f;
        // 掠射角额外深度偏移（反向Z NDC 深度）：NdotL 越小加得越多，
        // 把曲面自身的自阴影交界线推回卡通暗部，消除腿/手臂上的锯齿自阴影边
        public float slopeBias = 0.004f;
        [Range(0, 180)] public float angularDiameter = 30;
        public bool PCF = true;

        /// <inheritdoc/>
        public override void Create()
        {
            if (pass == null)
            {
                pass = new CustomRenderPass();
            }

            pass.Setup((int)resolution, depthBias, slopeBias, angularDiameter, PCF);
            pass.renderPassEvent = RenderPassEvent.BeforeRenderingOpaques;
        }

        public override void AddRenderPasses(ScriptableRenderer renderer, ref RenderingData renderingData)
        {
            if (pass == null)
                return;

            pass.Setup((int)resolution, depthBias, slopeBias, angularDiameter, PCF);
            renderer.EnqueuePass(pass);
        }

        protected override void Dispose(bool disposing)
        {
            base.Dispose(disposing);
            pass?.Dispose();
        }
        [Space(20)]
        public PerObjShadowMapResolution resolution = PerObjShadowMapResolution.High;
        class CustomRenderPass : ScriptableRenderPass
        {
            private RTHandle shadowMapRT;
            private ProfilingSampler profilingSampler;
            private ShaderTagId shaderTagId;
            private PerObjectShadowCamera perObjectShadowCameraCam;

            private int resolution;
            private float depthBias;
            private float lopeBias;
            private bool enablePCF;

            public CustomRenderPass()
            {
                profilingSampler = new ProfilingSampler("PerObjShadow");
                shaderTagId = new ShaderTagId("PerObjShadowCaster");
            }

            public void Setup(int resolution, float depthBias, float slopeBias, float angularDiameter, bool enablePCF)
            {
                this.resolution = resolution;
                this.depthBias = depthBias;
                lopeBias = slopeBias;
                this.enablePCF = enablePCF;
            }

            public override void Configure(CommandBuffer cmd, RenderTextureDescriptor cameraTextureDescriptor)
            {
                if (perObjectShadowCameraCam == null)
                {
                    perObjectShadowCameraCam = GameObject.FindObjectOfType<PerObjectShadowCamera>();
                    if (perObjectShadowCameraCam != null)
                    {
                        perObjectShadowCameraCam.FindShadowRenders();
                    }
                }

                RenderTextureDescriptor rtDesc = new RenderTextureDescriptor(resolution, resolution, GraphicsFormat.None, GraphicsFormat.D16_UNorm);

                // Point 过滤：PCF 是逐纹素手写 Tent 采样，走原始深度比较，不能对深度本身做双线性插值
                RenderingUtils.ReAllocateIfNeeded(ref shadowMapRT, rtDesc, filterMode: FilterMode.Point, wrapMode: TextureWrapMode.Clamp, isShadowMap: true, name: "_PerObjShadowMap");
                
                ConfigureTarget(shadowMapRT);
                ConfigureClear(ClearFlag.All, Color.black);
            }

            public override void Execute(ScriptableRenderContext context, ref RenderingData renderingData)
            {
                if (perObjectShadowCameraCam == null || shadowMapRT == null)
                    return;

                perObjectShadowCameraCam.UpdatePerObjShadowCamera(renderingData.cameraData.camera);

                CommandBuffer cmd = CommandBufferPool.Get();
                using (new ProfilingScope(cmd, profilingSampler))
                {
                    // context.ExecuteCommandBuffer(cmd);
                    // cmd.Clear();

                    Matrix4x4 vp = PerObjectShadowMatrix.projMatrix *PerObjectShadowMatrix.viewMatrix;

                    cmd.SetGlobalMatrix("_PerObjM_VP", vp);
                    context.ExecuteCommandBuffer(cmd);
                    cmd.Clear();

                    FilteringSettings filteringSettings = new FilteringSettings(RenderQueueRange.all);
                    //DrawingSettings drawingSettings = CreateDrawingSettings(shaderTagId, ref renderingData, SortingCriteria.CommonOpaque);
                    SortingSettings sortingSettings = new SortingSettings(Camera.main)
                    {
                        criteria = SortingCriteria.CommonOpaque
                    };
                    DrawingSettings drawingSettings = new DrawingSettings(shaderTagId,sortingSettings);

                    //从已有的 CullingResults 中筛选 Renderer，并使用指定的 Shader Pass 将它们绘制到当前设置的渲染目标上。
                    context.DrawRenderers(renderingData.cullResults, ref drawingSettings, ref filteringSettings);
                    context.ExecuteCommandBuffer(cmd);
                    cmd.Clear();
                    cmd.SetGlobalMatrix("_PerObjM_V", PerObjectShadowMatrix.viewMatrix);
                    cmd.SetGlobalMatrix("_PerObjM_P", PerObjectShadowMatrix.projMatrix);
                    cmd.SetGlobalVector("_PerObjShadowLightDir", -perObjectShadowCameraCam.transform.forward);

                    if (enablePCF)
                    {
                        cmd.EnableShaderKeyword("PER_OBJECT_SOFT_SHADOW");
                    }
                    else
                    {
                        cmd.DisableShaderKeyword("PER_OBJECT_SOFT_SHADOW");
                    }

                    cmd.SetGlobalFloat("_PerObjShadowDepthBias", depthBias);
                    cmd.SetGlobalFloat("_PerObjShadowSlopeBias", lopeBias);
                    cmd.SetGlobalTexture("_PerObjShadowMap", shadowMapRT);
                    cmd.SetGlobalVector("_PerObjShadowMap_TexelSize",new Vector4(1f / resolution, 1f / resolution, resolution, resolution));

                    // 设置回默认的矩阵
                    cmd.SetViewProjectionMatrices(renderingData.cameraData.GetViewMatrix(), renderingData.cameraData.GetProjectionMatrix());
                }
                context.ExecuteCommandBuffer(cmd);
                cmd.Clear();
                CommandBufferPool.Release(cmd);
            }

            public void Dispose()
            {
                shadowMapRT?.Release();
                shadowMapRT = null;
            }
        }

    }
}
