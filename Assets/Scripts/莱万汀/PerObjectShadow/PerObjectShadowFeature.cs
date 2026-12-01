using UnityEngine;

namespace UnityEngine.Rendering.Universal
{
    /// <summary>
    /// 逐物体阴影入口：
    /// 1. PerObjectShadowPass 渲染每个物体的 ShadowMap
    /// 2. PerObjectScreenSpaceShadowPass 把阴影投到屏幕空间
    /// 自阴影 / PCF / Ramp 先不做。
    /// </summary>
    public class PerObjectShadowFeature : ScriptableRendererFeature
    {
        [Header("Per Object Shadow")]
        [Tooltip("每个物体的阴影图分辨率")]
        public int resolution = 1024;

        [Tooltip("包围盒外扩，越大覆盖范围越大、精度越低")]
        public float boundsPadding = 1.2f;

        [Tooltip("深度偏移，防止自阴影条纹")]
        [Range(0f, 0.1f)] public float depthBias = 0.01f;

        [Tooltip("阴影强度 0~1")]
        [Range(0f, 1f)] public float intensity = 1f;

        private PerObjectShadowPass m_ShadowPass;
        private PerObjectScreenSpaceShadowPass m_ScreenPass;

        public override void Create()
        {
            m_ShadowPass = new PerObjectShadowPass
            {
                renderPassEvent = RenderPassEvent.BeforeRenderingShadows
            };

            m_ScreenPass = new PerObjectScreenSpaceShadowPass
            {
                // 不透明物体渲染完，相机深度就有了
                renderPassEvent = (RenderPassEvent)((int)RenderPassEvent.AfterRenderingOpaques + 1)
            };
        }

        public override void AddRenderPasses(ScriptableRenderer renderer, ref RenderingData renderingData)
        {
            if (m_ShadowPass == null || m_ScreenPass == null)
                return;

            if (renderingData.cameraData.cameraType == CameraType.Preview)
                return;

            if (PerObjectShadowProjector.Active.Count == 0)
                return;

            int mainLightIndex = renderingData.lightData.mainLightIndex;
            if (mainLightIndex == -1)
                return;

            Light light = renderingData.lightData.visibleLights[mainLightIndex].light;
            if (light == null || light.type != LightType.Directional)
                return;

            m_ShadowPass.Setup(light, resolution, boundsPadding);
            if (m_ShadowPass.Data.Count == 0)
                return;

            m_ScreenPass.Setup(m_ShadowPass.Data, intensity, depthBias);

            renderer.EnqueuePass(m_ShadowPass);
            renderer.EnqueuePass(m_ScreenPass);
        }

        protected override void Dispose(bool disposing)
        {
            m_ShadowPass?.Dispose();
            m_ScreenPass?.Dispose();
        }
    }
}
