using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace UnityEngine.Rendering.Universal
{
    /// <summary>
    /// 第二步：屏幕空间阴影。
    /// 对每个物体画一个“光源空间的体积盒”，盒内的像素用相机深度重建世界坐标，
    /// 采样该物体的 ShadowMap 比较深度，最后写进一张屏幕大小的阴影图。
    /// </summary>
    public class PerObjectScreenSpaceShadowPass : ScriptableRenderPass
    {
        private static readonly int s_ShadowMapId = Shader.PropertyToID("_PerObjectShadowMap");
        private static readonly int s_ShadowMatrixId = Shader.PropertyToID("_PerObjectShadowMatrix");
        private static readonly int s_ClipMatrixId = Shader.PropertyToID("_PerObjectShadowClip");
        private static readonly int s_BiasId = Shader.PropertyToID("_PerObjectShadowBias");
        private static readonly int s_IntensityId = Shader.PropertyToID("_PerObjectShadowIntensity");
        private static readonly int s_ScreenMapId = Shader.PropertyToID("_PerObjectScreenSpaceShadowMap");
        private static readonly int s_EnabledId = Shader.PropertyToID("_PerObjectShadowEnabled");

        private const string k_ShaderName = "Hidden/PerObjectShadowCaster";
        private const string k_VolumePassName = "PerObjectShadowVolume";

        private List<PerObjectShadowData> m_Data;
        private float m_Intensity = 1f;
        private float m_Bias = 0.01f;

        private RTHandle m_ScreenShadowMap;
        private Material m_VolumeMaterial;
        private int m_VolumePass = 1;

        public void Setup(List<PerObjectShadowData> data, float intensity, float bias)
        {
            m_Data = data;
            m_Intensity = intensity;
            m_Bias = bias;

            // 体积盒要用相机深度重建世界坐标
            ConfigureInput(ScriptableRenderPassInput.Depth);
        }

        public override void OnCameraSetup(CommandBuffer cmd, ref RenderingData renderingData)
        {
            RenderTextureDescriptor desc = renderingData.cameraData.cameraTargetDescriptor;
            desc.colorFormat = RenderTextureFormat.ARGB32;
            desc.depthBufferBits = 0;
            desc.msaaSamples = 1;
            desc.useMipMap = false;
            desc.autoGenerateMips = false;

            RenderingUtils.ReAllocateIfNeeded(
                ref m_ScreenShadowMap,
                desc,
                FilterMode.Bilinear,
                TextureWrapMode.Clamp,
                name: "_PerObjectScreenSpaceShadowMap");

            ConfigureTarget(m_ScreenShadowMap);
            ConfigureClear(ClearFlag.Color, Color.white);

            if (m_VolumeMaterial == null)
            {
                Shader shader = Shader.Find(k_ShaderName);
                if (shader != null)
                {
                    m_VolumeMaterial = new Material(shader) { hideFlags = HideFlags.HideAndDontSave };
                    m_VolumePass = m_VolumeMaterial.FindPass(k_VolumePassName);
                    if (m_VolumePass < 0)
                        m_VolumePass = 1;
                }
            }
        }

        public override void Execute(ScriptableRenderContext context, ref RenderingData renderingData)
        {
            if (m_ScreenShadowMap == null || m_Data == null || m_Data.Count == 0 || m_VolumeMaterial == null)
                return;

            CommandBuffer cmd = CommandBufferPool.Get("PerObjectScreenSpaceShadow");

            cmd.SetRenderTarget(m_ScreenShadowMap);
            cmd.ClearRenderTarget(false, true, Color.white);

            // 体积盒里要用逆 VP 从深度重建世界坐标，这里显式设置，避免不同平台/视图下出错
            Matrix4x4 view = renderingData.cameraData.GetViewMatrix();
            Matrix4x4 proj = renderingData.cameraData.GetProjectionMatrix();
            Matrix4x4 gpuVP = GL.GetGPUProjectionMatrix(proj, false) * view;
            cmd.SetGlobalMatrix("UNITY_MATRIX_I_VP", gpuVP.inverse);

            cmd.SetGlobalFloat(s_BiasId, m_Bias);
            cmd.SetGlobalFloat(s_IntensityId, m_Intensity);

            Mesh cube = PerObjectShadowUtils.CubeMesh;

            for (int i = 0; i < m_Data.Count; i++)
            {
                PerObjectShadowData data = m_Data[i];
                if (data.projector == null || data.shadowMap == null)
                    continue;

                cmd.SetGlobalTexture(s_ShadowMapId, data.shadowMap.nameID);
                cmd.SetGlobalMatrix(s_ShadowMatrixId, data.shadowMatrix);
                cmd.SetGlobalMatrix(s_ClipMatrixId, data.clipMatrix);

                // clipMatrix.inverse 把 [-1,1] 的单位立方体映射成世界空间的阴影体积盒
                cmd.DrawMesh(cube, data.clipMatrix.inverse, m_VolumeMaterial, 0, m_VolumePass);
            }

            cmd.SetGlobalTexture(s_ScreenMapId, m_ScreenShadowMap.nameID);
            cmd.SetGlobalFloat(s_EnabledId, 1f);

            context.ExecuteCommandBuffer(cmd);
            CommandBufferPool.Release(cmd);
        }

        public void Dispose()
        {
            m_ScreenShadowMap?.Release();
            m_ScreenShadowMap = null;

            if (m_VolumeMaterial != null)
                CoreUtils.Destroy(m_VolumeMaterial);
            m_VolumeMaterial = null;
        }
    }
}
