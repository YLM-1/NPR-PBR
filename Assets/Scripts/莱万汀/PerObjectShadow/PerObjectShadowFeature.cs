using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

/// <summary>
/// 逐物体阴影：把指定层里的物体单独渲染成一张光源空间的深度图，
/// 再由接收者在 Shader 里采样比较深度，得到更精细的局部阴影。
/// </summary>
public class PerObjectShadowFeature : ScriptableRendererFeature
{
    [Tooltip("产生阴影的物体所在 Layer（例如只放头发）")]
    public LayerMask casterLayer;
    [Tooltip("产生阴影的物体在的时间")]
    public RenderPassEvent renderPassEvent = RenderPassEvent.BeforeRenderingOpaques;

    [Tooltip("阴影图分辨率")]
    public int resolution = 1024;

    [Tooltip("深度偏移，防止自阴影条纹")]
    public float depthBias = 0.01f;

    [Tooltip("阴影强度 0~1")]
    [Range(0f, 1f)] public float shadowStrength = 1f;

    [Tooltip("包围盒外扩，越大覆盖范围越大、精度越低")]
    public float boundsPadding = 1.2f;

    private PerObjectShadowPass pass;

    public override void Create()
    {
        pass = new PerObjectShadowPass
        {
            renderPassEvent = renderPassEvent
        };
    }

    public override void AddRenderPasses(ScriptableRenderer renderer, ref RenderingData renderingData)
    {
        if (casterLayer.value == 0 || pass ==null ) return;
        if (renderingData.cameraData.cameraType == CameraType.Preview) return;

        pass.Setup(casterLayer, resolution, depthBias, shadowStrength, boundsPadding);
        renderer.EnqueuePass(pass);
    }

    protected override void Dispose(bool disposing)
    {
        pass?.Dispose();
    }
}
