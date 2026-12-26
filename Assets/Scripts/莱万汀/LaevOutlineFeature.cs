using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

public sealed class LaevOutlineFeature : ScriptableRendererFeature
{
    sealed class OutlinePass : ScriptableRenderPass
    {
        static readonly ShaderTagId s_OutlineTag = new ShaderTagId("LaevCharacterOutline");

        public OutlinePass()
        {
            renderPassEvent = RenderPassEvent.AfterRenderingOpaques;
        }

        public override void Execute(ScriptableRenderContext context, ref RenderingData data)
        {
            var draw = CreateDrawingSettings(s_OutlineTag, ref data, SortingCriteria.CommonOpaque);
            var filter = new FilteringSettings(RenderQueueRange.opaque);
            context.DrawRenderers(data.cullResults, ref draw, ref filter);
        }
    }

    OutlinePass m_Pass;

    public override void Create()
    {
        m_Pass = new OutlinePass();
    }

    public override void AddRenderPasses(ScriptableRenderer renderer, ref RenderingData data)
    {
        if (m_Pass == null)
        {
            return;
        }

        var type = data.cameraData.cameraType;
        if (type == CameraType.Game || type == CameraType.SceneView)
        {
            renderer.EnqueuePass(m_Pass);
        }
    }
}
