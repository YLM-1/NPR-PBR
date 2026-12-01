using System.Collections.Generic;
using UnityEngine;

namespace UnityEngine.Rendering.Universal
{
    /// <summary>
    /// 逐物体阴影投射器：
    /// 只负责“注册自己 + 提供 Renderer 列表 + 计算包围盒”。
    /// Stencil / 材质克隆 / 自阴影这些先不做，保持最小闭环。
    /// </summary>
    [ExecuteAlways]
    [AddComponentMenu("Rendering/Per Object Shadow Projector")]
    public class PerObjectShadowProjector : MonoBehaviour
    {
        [SerializeField] private Renderer[] m_Renderers;

        private static readonly List<PerObjectShadowProjector> s_Active = new List<PerObjectShadowProjector>();

        /// <summary>当前场景里所有启用的投射器，供渲染 Pass 遍历。</summary>
        public static List<PerObjectShadowProjector> Active => s_Active;

        public Renderer[] Renderers => m_Renderers;

        public bool IsValid()
        {
            return m_Renderers != null && m_Renderers.Length > 0;
        }

        private void OnEnable()
        {
            if (!s_Active.Contains(this))
                s_Active.Add(this);

            // 第一次挂上去时自动收集子物体上的 Renderer
            if (m_Renderers == null || m_Renderers.Length == 0)
                CollectRenderers();
        }

        private void OnDisable()
        {
            s_Active.Remove(this);
        }

        [ContextMenu("Collect Renderers")]
        public void CollectRenderers()
        {
            m_Renderers = GetComponentsInChildren<Renderer>(true);
        }

        /// <summary>
        /// 世界空间合并包围盒。
        /// 不做缓存：SkinnedMeshRenderer 的 bounds 会随骨骼动画变化，每帧算一次最省心。
        /// </summary>
        public Bounds GetBounds()
        {
            Bounds bounds = new Bounds(transform.position, Vector3.zero);
            if (m_Renderers == null)
                return bounds;

            bool initialized = false;
            for (int i = 0; i < m_Renderers.Length; i++)
            {
                Renderer r = m_Renderers[i];
                if (r == null)
                    continue;

                if (!initialized)
                {
                    bounds = r.bounds;
                    initialized = true;
                }
                else
                {
                    bounds.Encapsulate(r.bounds);
                }
            }

            return bounds;
        }
    }
}
