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

        public bool followCamera = true;
        [Range(-90f, 90f)] public float minPitch = 30f;
        [Range(-90f, 90f)] public float maxPitch = 35f;

        private float scale = 1f;
        private static string s_lastDiag;

        public void FindShadowRenders()
        {
            FindSceneMainLight();
            shadowRenderers = castShadowObject.GetComponentsInChildren<Renderer>();
        }

        public void UpdatePerObjShadowCamera(Camera renderCamera = null)
        {
            if (mainDirLight == null || shadowRenderers == null || shadowRenderers.Length == 0)
            {
                LogDiag($"[PerObjDiag] early-return light={(mainDirLight != null)} renderers={shadowRenderers?.Length}");
                return;
            }

            if (followCamera)
            {
                Camera camera = renderCamera != null ? renderCamera : Camera.main;
                if (camera != null)
                {
                    Vector3 cameraEuler = camera.transform.eulerAngles;

                    float pitch = cameraEuler.x;
                    if (pitch > 180f) pitch -= 360f;
                    pitch = Mathf.Clamp(pitch, minPitch, maxPitch);

                    transform.rotation = Quaternion.Euler(pitch, cameraEuler.y, cameraEuler.z);
                }
                else
                {
                    transform.forward = mainDirLight.transform.forward;
                }
            }
            else
            {
                transform.forward = mainDirLight.transform.forward;
            }

            // 先用当前旋转算角色包围盒与光空间尺寸（相机位置不影响光空间 extents）
            CalcObjBoundsInLightSpace();

            scale = Mathf.Max(objsBounds.size.y / 1.8f, 1e-3f);

            transform.position = objsBounds.center - transform.forward * (camOffset * scale);

            // 相机位置更新后再算一次，保证 gizmo / 局部范围准确
            CalcObjBoundsInLightSpace();
            CalcVPMatrix();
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
                    // 首次找到有效 Renderer，将它的包围盒作为整体包围盒的初始值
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
            var frustumMax = new Vector3(int.MinValue, int.MinValue, int.MinValue);//表示 int 类型的最小值：
            var frustumMin = new Vector3(int.MaxValue, int.MaxValue, int.MaxValue);//表示 int 类型的最大值：
            // 计算所有物体的光源空间包围盒
            for (var i = 0; i < 8; i++)
            {
                var worldToLightMatrix = transform.worldToLocalMatrix;
                // 变换到光源空间
                var pointLS = worldToLightMatrix *new Vector4(boundsVertexList[i].x, boundsVertexList[i].y, boundsVertexList[i].z, 1);
                frustumMax.x = Mathf.Max(frustumMax.x, pointLS.x);
                frustumMin.x = Mathf.Min(frustumMin.x, pointLS.x);
                frustumMax.y = Mathf.Max(frustumMax.y, pointLS.y);
                frustumMin.y = Mathf.Min(frustumMin.y, pointLS.y);
                frustumMax.z = Mathf.Max(frustumMax.z, pointLS.z);
                frustumMin.z = Mathf.Min(frustumMin.z, pointLS.z);
            }

            // 得到视锥大小
            lightCamFrustum.SetMinMax(frustumMin, frustumMax);

            // 计算投影矩阵包围盒，sizeExtend 是一个包围盒额外扩展系数
            //X、Y 决定 Shadow Map 覆盖角色的面积，Z 决定 Shadow Map 覆盖角色的深度。
            var xLength = lightCamFrustum.extents.x;//包围盒的长度的1/2
            var yLength = lightCamFrustum.extents.y;
            var zLength = lightCamFrustum.extents.z;
            size = Mathf.Max(xLength, yLength) + sizeExtend * scale;
        }

        private void CalcVPMatrix()
        {
            var viewMatrix = transform.worldToLocalMatrix;
            //所有 Transform 的 forward 都是本地 +Z；
            // 真正的 Camera.worldToCameraMatrix 会自动转换成视图空间 -Z。
            // 但我们这里的 PerObjectShadowCamera 不是 Camera，
            // 而是用普通 Transform.worldToLocalMatrix 模拟相机，
            // 并配合期望 -Z 的 Matrix4x4.Ortho，
            // 所以需要手动翻转第 2 行。和“主摄像机 / 其他摄像机”无关。
            viewMatrix.SetRow(2, viewMatrix.GetRow(2) * -1);
            PerObjectShadowMatrix.viewMatrix = viewMatrix;

            // 计算得到一个透视矩阵
            float effectiveNear = nPlane * scale;
            float effectiveFar = fPlane * scale;
            var orthoMatrix = Matrix4x4.Ortho(-size, size, -size, size, effectiveNear, effectiveFar);
            PerObjectShadowMatrix.projMatrix = GL.GetGPUProjectionMatrix(orthoMatrix, true);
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
