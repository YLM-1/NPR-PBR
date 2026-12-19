using System.Collections.Generic;
using UnityEditor;
using UnityEngine;

public class PlugTangentTools
{
    [MenuItem("Tools/模型平均法线写入切线数据")]
    public static void WirteAverageNormalToTangentToos()
    {
        MeshFilter[] meshFilters = Selection.activeGameObject.GetComponentsInChildren<MeshFilter>();
        foreach (var meshFilter in meshFilters)
        {
            Mesh mesh = meshFilter.sharedMesh;
            WirteAverageNormalToTangent(mesh);
        }

        SkinnedMeshRenderer[] skinMeshRenders = Selection.activeGameObject.GetComponentsInChildren<SkinnedMeshRenderer>();
        foreach (var skinMeshRender in skinMeshRenders)
        {
            Mesh mesh = skinMeshRender.sharedMesh;
            WirteAverageNormalToTangent(mesh);
        }
    }

    [MenuItem("Tools/模型平均法线写入UV3/UV4数据")]
    public static void WriteAverageNormalToUV3UV4Tools()
    {
        MeshFilter[] meshFilters = Selection.activeGameObject.GetComponentsInChildren<MeshFilter>();
        foreach (var meshFilter in meshFilters)
        {
            WriteAverageNormalToUV3UV4(meshFilter.sharedMesh);
        }

        SkinnedMeshRenderer[] skinMeshRenders = Selection.activeGameObject.GetComponentsInChildren<SkinnedMeshRenderer>();
        foreach (var skinMeshRender in skinMeshRenders)
        {
            WriteAverageNormalToUV3UV4(skinMeshRender.sharedMesh);
        }
    }

    private static void WriteAverageNormalToUV3UV4(Mesh mesh)
    {
        if (mesh == null) return;

        Vector3[] smoothNormals = CalculateSmoothNormals(mesh);

        // 注意：Unity 的 mesh.uv2 对应 TEXCOORD1（被 _EffectsMap 使用），
        // mesh.uv3 对应 TEXCOORD2，mesh.uv4 对应 TEXCOORD3。
        int vertexCount = mesh.vertexCount;
        var uv3 = new Vector2[vertexCount];
        var uv4 = new Vector2[vertexCount];
        for (var j = 0; j < vertexCount; j++)
        {
            Vector3 n = smoothNormals[j];
            uv3[j] = new Vector2(n.x, n.y);
            uv4[j] = new Vector2(n.z, 0f);
        }

        mesh.uv3 = uv3;
        mesh.uv4 = uv4;
        mesh.UploadMeshData(false);
    }

    private static void WirteAverageNormalToTangent(Mesh mesh)
    {
        if (mesh == null) return;

        Vector3[] smoothNormals = CalculateSmoothNormals(mesh);

        int vertexCount = mesh.vertexCount;
        var tangents = new Vector4[vertexCount];
        for (var j = 0; j < vertexCount; j++)
        {
            Vector3 n = smoothNormals[j];
            tangents[j] = new Vector4(n.x, n.y, n.z, 0f);
        }
        mesh.tangents = tangents;
    }

    private static Vector3[] CalculateSmoothNormals(Mesh mesh)
    {
        int vertexCount = mesh.vertexCount;
        Vector3[] result = new Vector3[vertexCount];
        if (vertexCount == 0) return result;

        Vector3[] vertices = mesh.vertices;
        Vector3[] normals = mesh.normals;
        if (normals == null || normals.Length != vertexCount)
        {
            normals = new Vector3[vertexCount];
        }

        // 1. 按位置容差合并重合顶点（空间哈希 + 邻居格查询 + 并查集）
        Bounds bounds = mesh.bounds;
        float tolerance = Mathf.Max(bounds.size.magnitude * 1e-5f, 1e-6f);
        float toleranceSqr = tolerance * tolerance;
        float invTolerance = 1f / tolerance;

        int[] parent = new int[vertexCount];
        for (int i = 0; i < vertexCount; i++) parent[i] = i;

        var grid = new Dictionary<Vector3Int, List<int>>(vertexCount);
        for (int i = 0; i < vertexCount; i++)
        {
            Vector3 rel = vertices[i] - bounds.min;
            int cx = Mathf.FloorToInt(rel.x * invTolerance);
            int cy = Mathf.FloorToInt(rel.y * invTolerance);
            int cz = Mathf.FloorToInt(rel.z * invTolerance);

            for (int dx = -1; dx <= 1; dx++)
            {
                for (int dy = -1; dy <= 1; dy++)
                {
                    for (int dz = -1; dz <= 1; dz++)
                    {
                        var cell = new Vector3Int(cx + dx, cy + dy, cz + dz);
                        if (!grid.TryGetValue(cell, out List<int> list)) continue;
                        for (int k = 0; k < list.Count; k++)
                        {
                            int other = list[k];
                            if ((vertices[other] - vertices[i]).sqrMagnitude <= toleranceSqr)
                            {
                                Union(parent, i, other);
                            }
                        }
                    }
                }
            }

            var ownCell = new Vector3Int(cx, cy, cz);
            if (!grid.TryGetValue(ownCell, out List<int> cellList))
            {
                cellList = new List<int>(4);
                grid.Add(ownCell, cellList);
            }
            cellList.Add(i);
        }

        // 2. 按三角面角度加权累加面法线；3. 每个合并组最后统一归一化
        Vector3[] normalSum = new Vector3[vertexCount];
        float[] weightSum = new float[vertexCount];

        int subMeshCount = mesh.subMeshCount;
        for (int s = 0; s < subMeshCount; s++)
        {
            int[] triangles = mesh.GetTriangles(s);
            for (int t = 0; t + 2 < triangles.Length; t += 3)
            {
                int i0 = triangles[t];
                int i1 = triangles[t + 1];
                int i2 = triangles[t + 2];

                Vector3 p0 = vertices[i0];
                Vector3 p1 = vertices[i1];
                Vector3 p2 = vertices[i2];

                Vector3 e01 = p1 - p0;
                Vector3 e02 = p2 - p0;
                Vector3 e12 = p2 - p1;

                Vector3 cross = Vector3.Cross(e01, e02);
                float area2 = cross.magnitude;
                if (area2 <= 1e-12f) continue;

                Vector3 faceNormal = cross / area2;

                // 用原始顶点法线确认面的朝向，避免不同导入坐标系的绕序差异
                Vector3 refNormal = normals[i0] + normals[i1] + normals[i2];
                if (Vector3.Dot(faceNormal, refNormal) < 0f)
                {
                    faceNormal = -faceNormal;
                }

                float a0 = CornerAngle(e01, e02);
                float a1 = CornerAngle(-e01, e12);
                float a2 = CornerAngle(-e02, -e12);

                int r0 = FindRoot(parent, i0);
                int r1 = FindRoot(parent, i1);
                int r2 = FindRoot(parent, i2);

                normalSum[r0] += faceNormal * a0;
                weightSum[r0] += a0;
                normalSum[r1] += faceNormal * a1;
                weightSum[r1] += a1;
                normalSum[r2] += faceNormal * a2;
                weightSum[r2] += a2;
            }
        }

        for (int i = 0; i < vertexCount; i++)
        {
            int root = FindRoot(parent, i);
            Vector3 n = normalSum[root];
            float weight = weightSum[root];

            if (weight > 1e-8f && n.magnitude > weight * 0.05f)
            {
                result[i] = n.normalized;
            }
            else
            {
                Vector3 fallback = normals[i];
                result[i] = fallback.sqrMagnitude > 1e-12f ? fallback.normalized : Vector3.up;
            }
        }

        return result;
    }

    private static float CornerAngle(Vector3 a, Vector3 b)
    {
        float lengthProduct = a.magnitude * b.magnitude;
        if (lengthProduct <= 1e-12f) return 0f;
        float dot = Mathf.Clamp(Vector3.Dot(a, b) / lengthProduct, -1f, 1f);
        return Mathf.Acos(dot);
    }

    private static int FindRoot(int[] parent, int x)
    {
        while (parent[x] != x)
        {
            parent[x] = parent[parent[x]];
            x = parent[x];
        }
        return x;
    }

    private static void Union(int[] parent, int a, int b)
    {
        int rootA = FindRoot(parent, a);
        int rootB = FindRoot(parent, b);
        if (rootA != rootB) parent[rootB] = rootA;
    }
}
