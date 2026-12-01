using UnityEngine;
using UnityEngine.Rendering;

namespace UnityEngine.Rendering.Universal
{
    /// <summary>
    /// 每个投射器在当前帧的阴影数据，ShadowMap Pass 填，屏幕空间 Pass 用。
    /// </summary>
    public class PerObjectShadowData
    {
        public PerObjectShadowProjector projector;
        public RTHandle shadowMap;          // 这个物体自己的阴影图
        public Matrix4x4 shadowMatrix;      // 世界 → 阴影 UV/深度（GPU 投影）
        public Matrix4x4 clipMatrix;        // 世界 → 光源裁剪空间（体积盒裁剪）
    }

    /// <summary>
    /// 逐物体阴影用到的两个小工具：光源正交矩阵、体积盒立方体。
    /// </summary>
    public static class PerObjectShadowUtils
    {
        private static Mesh s_CubeMesh;

        /// <summary>单位立方体 [-1,1]，用作阴影体积盒。</summary>
        public static Mesh CubeMesh
        {
            get
            {
                if (s_CubeMesh == null)
                    s_CubeMesh = CoreUtils.CreateCubeMesh(new Vector3(-1, -1, -1), new Vector3(1, 1, 1));
                return s_CubeMesh;
            }
        }

        /// <summary>
        /// 根据主光方向和物体包围盒，算一个刚好包住物体的正交光源相机。
        /// </summary>
        public static void ComputeMatrices(Light light, Bounds bounds, float padding, out Matrix4x4 view, out Matrix4x4 proj)
        {
            // Light.forward 是光线传播方向，所以光源“看向” -forward
            Vector3 lightDir = -light.transform.forward;
            Vector3 up = Mathf.Abs(Vector3.Dot(lightDir, Vector3.up)) > 0.99f ? Vector3.forward : Vector3.up;

            float radius = bounds.extents.magnitude * padding + 0.001f;
            Vector3 center = bounds.center;
            Vector3 eye = center - lightDir * (radius * 3f + 1f);

            view = Matrix4x4.TRS(eye, Quaternion.LookRotation(lightDir, up), Vector3.one).inverse;
            proj = Matrix4x4.Ortho(-radius, radius, -radius, radius, 0.01f, radius * 6f + 2f);
        }
    }
}
