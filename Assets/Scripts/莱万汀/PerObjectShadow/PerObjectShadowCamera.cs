using System.Collections.Generic;
using UnityEngine;

namespace PerObjectShadowUtil
{
    public static class PerObjectShadowMatrix
    {
        public static Matrix4x4 viewMatrix;
        public static Matrix4x4 projMatrix;
    }

    public class PerObjectShadowCamera : MonoBehaviour
    {
        private Bounds objsBounds;
        private Renderer[] shadowRenderers;
        private Light mainDirLight;
        private Bounds lightCamFrustum = new();
        private float size;

        public GameObject castShadowObject;
        public float sizeExtend = 0.1f;
        public float fPlane = 10;
        public float nPlane = 0.1f;
        public float camOffset = 2;
        public bool debug = true;
        // 离群道具 Renderer 过滤：中心离中位中心的距离超过（所有中心距离的中位数 × 该倍数）就忽略
        // 用相对倍数而不是固定米数，兼容模型实际单位不是米（本角色约 100 倍大）的情况
        public float outlierDistanceMultiplier = 4f;

        private float scale = 1f;
        private static string s_lastDiag;

        public void InitPerObjShadowCamera()
        {
            FindSceneMainLight();
            FindSceneObjsAndCalcBounds();
        }

        public void UpdatePerObjShadowCamera()
        {
            if (mainDirLight == null || shadowRenderers == null || shadowRenderers.Length == 0)
            {
                LogDiag($"[PerObjDiag] early-return light={(mainDirLight != null)} renderers={shadowRenderers?.Length}");
                return;
            }

            transform.forward = mainDirLight.transform.forward;

            // 先用当前旋转算角色包围盒与光空间尺寸（相机位置不影响光空间 extents）
            CalcObjBoundsInLightSpace();

            // 模型单位可能不是米（本角色实际高约 180 单位）。按角色世界高度相对 1.8m 的比例
            // 缩放 camOffset / nPlane / fPlane / sizeExtend，保持与原 1.8m 角色一致的相对参数关系，
            // 也保证 depthBias 的相对作用不变
            scale = Mathf.Max(objsBounds.size.y / 1.8f, 1e-3f);

            transform.position = objsBounds.center - transform.forward * (camOffset * scale);

            // 相机位置更新后再算一次，保证 gizmo / 局部范围准确
            CalcObjBoundsInLightSpace();
            CalcVPMatrix();

            var vp = PerObjectShadowMatrix.projMatrix * PerObjectShadowMatrix.viewMatrix;
            LogDiag($"[PerObjDiag] light={mainDirLight.name} renderers={shadowRenderers.Length} scale={scale} bc={objsBounds.center} bs={objsBounds.size} size={size} campos={transform.position} P00={PerObjectShadowMatrix.projMatrix.m00} VP03={vp.m03} VP23={vp.m23}");
        }

        private static void LogDiag(string msg)
        {
            if (msg == s_lastDiag) return;
            s_lastDiag = msg;
            Debug.Log(msg);
        }

        private void FindSceneMainLight()
        {
            var lights = FindObjectsByType<Light>(FindObjectsSortMode.None);
            foreach (var l in lights)
            {
                if (l && l.type == LightType.Directional)
                {
                    mainDirLight = l;
                    break;
                }
            }
        }

        private void FindSceneObjsAndCalcBounds()
        {
            if (castShadowObject == null)
            {
                Debug.LogError("[PerObjDiag] castShadowObject is null");
                shadowRenderers = new Renderer[0];
                return;
            }

            // 角色身上的普通 MeshRenderer（配件/裙摆等）也要算进来，否则包围盒会裁掉一部分。
            // 模型 FBX 里带有离角色 10m 外的零件（S_actor_laevat_icecream），
            // 用所有 Renderer 包围盒中心的“中位数”作为角色主体中心，过滤离群道具，
            // 避免包围盒被撑大导致阴影图分辨率浪费，也不依赖角色根 Transform 的位置
            var allRenderers = castShadowObject.GetComponentsInChildren<Renderer>();
            if (allRenderers == null || allRenderers.Length == 0)
            {
                Debug.LogError($"[PerObjDiag] no Renderer under castShadowObject={castShadowObject.name} active={castShadowObject.activeInHierarchy} children={castShadowObject.transform.childCount}");
                shadowRenderers = new Renderer[0];
                return;
            }

            var xs = new List<float>(allRenderers.Length);
            var ys = new List<float>(allRenderers.Length);
            var zs = new List<float>(allRenderers.Length);
            foreach (var r in allRenderers)
            {
                if (r == null) continue;
                Vector3 c = r.bounds.center;
                xs.Add(c.x); ys.Add(c.y); zs.Add(c.z);
            }
            if (xs.Count == 0)
            {
                Debug.LogError("[PerObjDiag] all renderers null");
                shadowRenderers = new Renderer[0];
                return;
            }
            xs.Sort(); ys.Sort(); zs.Sort();
            Vector3 medianCenter = new Vector3(xs[xs.Count / 2], ys[ys.Count / 2], zs[zs.Count / 2]);

            // 计算所有 Renderer 中心到中位中心距离的中位数，作为角色主体的尺度
            var distances = new List<float>(allRenderers.Length);
            foreach (var r in allRenderers)
                if (r != null) distances.Add(Vector3.Distance(r.bounds.center, medianCenter));
            distances.Sort();
            float medianDistance = distances[distances.Count / 2];
            float outlierThreshold = Mathf.Max(medianDistance * outlierDistanceMultiplier, 1e-4f);

            var validRenderers = new List<Renderer>(allRenderers.Length);
            foreach (var renderer in allRenderers)
            {
                if (renderer == null) continue;
                if (Vector3.Distance(renderer.bounds.center, medianCenter) > outlierThreshold) continue;
                validRenderers.Add(renderer);
            }
            // 兜底：万一全被过滤，退回全部 Renderer
            if (validRenderers.Count == 0)
                validRenderers.AddRange(allRenderers);
            shadowRenderers = validRenderers.ToArray();

            var sb = new System.Text.StringBuilder();
            foreach (var r in allRenderers)
                if (r != null) sb.Append(r.name).Append('@').Append(r.bounds.center.ToString("F2")).Append(" d=").Append(Vector3.Distance(r.bounds.center, medianCenter).ToString("F2")).Append("; ");
            Debug.Log($"[PerObjDiag] Find cast={castShadowObject.name} all={allRenderers.Length} valid={validRenderers.Count} medianCenter={medianCenter} medianDist={medianDistance} threshold={outlierThreshold} :: {sb}");
        }

        private void CalcObjBoundsInLightSpace()
        {
            // 计算所有物体的世界空间包围盒（必须从空包围盒重新开始，
            // 不能只把 size 置 0，否则旧 center 会被 Encapsulate 一起包进去）
            bool hasBounds = false;
            objsBounds = new Bounds();
            foreach (var shadowRenderer in shadowRenderers)
            {
                if (!shadowRenderer || !shadowRenderer.gameObject.activeInHierarchy) continue;
                if (!hasBounds)
                {
                    objsBounds = shadowRenderer.bounds;
                    hasBounds = true;
                }
                else
                {
                    objsBounds.Encapsulate(shadowRenderer.bounds);
                }
            }
            if (!hasBounds) return;

            // 拿到包围盒的八个顶点
            Vector3[] boundsVertexList = GetBoundsVertex(objsBounds);
            var frustumMax = new Vector3(int.MinValue, int.MinValue, int.MinValue);
            var frustumMin = new Vector3(int.MaxValue, int.MaxValue, int.MaxValue);
            // 计算所有物体的光源空间包围盒
            for (var i = 0; i < 8; i++)
            {
                var worldToLightMatrix = transform.worldToLocalMatrix;
                // 变换到光源空间
                var pointLS = worldToLightMatrix *
                              new Vector4(boundsVertexList[i].x, boundsVertexList[i].y, boundsVertexList[i].z, 1);
                frustumMax.x = Mathf.Max(frustumMax.x, pointLS.x);
                frustumMin.x = Mathf.Min(frustumMin.x, pointLS.x);
                frustumMax.y = Mathf.Max(frustumMax.y, pointLS.y);
                frustumMin.y = Mathf.Min(frustumMin.y, pointLS.y);
                frustumMax.z = Mathf.Max(frustumMax.z, pointLS.z);
                frustumMin.z = Mathf.Min(frustumMin.z, pointLS.z);
            }

            // 得到视锥大小
            lightCamFrustum.SetMinMax(frustumMin, frustumMax);

            // 计算投影矩阵包围盒（sizeExtend 也按角色缩放，否则大单位模型几乎没留边）
            var xLength = lightCamFrustum.extents.x;
            var yLength = lightCamFrustum.extents.y;
            var zLength = lightCamFrustum.extents.z;
            size = Mathf.Max(xLength, yLength) + sizeExtend * scale;
        }

        private void CalcVPMatrix()
        {
            var viewMatrix = transform.worldToLocalMatrix;
            viewMatrix.SetRow(2, viewMatrix.GetRow(2) * -1); // 抵消下面的 手性变换 操作
            PerObjectShadowMatrix.viewMatrix = viewMatrix;

            // 近远平面同样按角色尺寸缩放，保持 depthBias 的相对效果
            float effectiveNear = nPlane * scale;
            float effectiveFar = fPlane * scale;

            // 计算得到一个 GL 平台的透视矩阵， 即 z 在 -1（近） ~ 1（远），UV 原点在左下角
            // 嵌入了一个 z 方向手性变换操作
            var orthoMatrix_gl = Matrix4x4.Ortho(-size, size, -size, size, effectiveNear, effectiveFar);

            // 计算得到一个 DX 平台的透视矩阵， 即 z 在 0（远） ~ 1（近），UV 原点在左上角
            var orthoMatrix_dx = GL.GetGPUProjectionMatrix(orthoMatrix_gl, true);

            if (SystemInfo.graphicsUVStartsAtTop && SystemInfo.usesReversedZBuffer)
            {
                PerObjectShadowMatrix.projMatrix = orthoMatrix_dx;
            }
            else
            {
                PerObjectShadowMatrix.projMatrix = orthoMatrix_gl;
            }
        }

        private Vector3[] GetBoundsVertex(Bounds bound)
        {
            var vertexList = new Vector3[8];
            var x = bound.extents.x;
            var y = bound.extents.y;
            var z = bound.extents.z;
            vertexList[0] = new Vector3(x, y, z) + bound.center;
            vertexList[1] = new Vector3(x, -y, z) + bound.center;
            vertexList[2] = new Vector3(x, y, -z) + bound.center;
            vertexList[3] = new Vector3(x, -y, -z) + bound.center;
            vertexList[4] = new Vector3(-x, y, z) + bound.center;
            vertexList[5] = new Vector3(-x, -y, z) + bound.center;
            vertexList[6] = new Vector3(-x, y, -z) + bound.center;
            vertexList[7] = new Vector3(-x, -y, -z) + bound.center;
            return vertexList;
        }

        private void OnDrawGizmos()
        {
            if (!debug) return;

            Gizmos.DrawWireCube(objsBounds.center, objsBounds.size);

            // 绘制灯光相机的视锥体（世界空间）
            if (transform != null && lightCamFrustum.size != Vector3.zero)
            {
                Gizmos.color = Color.red;
                var frustumBound = lightCamFrustum;
                frustumBound.SetMinMax(new Vector3(-size, -size, nPlane * scale), new Vector3(size, size, fPlane * scale));
                var cornersLS = GetBoundsVertex(frustumBound);
                var lightToWorld = transform.localToWorldMatrix;
                var cornersWS = new Vector3[8];
                for (var i = 0; i < 8; i++) cornersWS[i] = lightToWorld.MultiplyPoint(cornersLS[i]);

                // 底面4条边
                Gizmos.DrawLine(cornersWS[0], cornersWS[1]);
                Gizmos.DrawLine(cornersWS[1], cornersWS[3]);
                Gizmos.DrawLine(cornersWS[3], cornersWS[2]);
                Gizmos.DrawLine(cornersWS[2], cornersWS[0]);
                // 顶面4条边
                Gizmos.DrawLine(cornersWS[4], cornersWS[5]);
                Gizmos.DrawLine(cornersWS[5], cornersWS[7]);
                Gizmos.DrawLine(cornersWS[7], cornersWS[6]);
                Gizmos.DrawLine(cornersWS[6], cornersWS[4]);
                // 垂直4条边
                Gizmos.DrawLine(cornersWS[0], cornersWS[4]);
                Gizmos.DrawLine(cornersWS[1], cornersWS[5]);
                Gizmos.DrawLine(cornersWS[2], cornersWS[6]);
                Gizmos.DrawLine(cornersWS[3], cornersWS[7]);
            }
        }
    }
}
