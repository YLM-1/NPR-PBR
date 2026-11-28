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

        var averageNormalHash = new Dictionary<Vector3, Vector3>();
        Vector3[] vertices = mesh.vertices;
        Vector3[] normals = mesh.normals;

        for (var j = 0; j < mesh.vertexCount; j++)
        {
            if (!averageNormalHash.ContainsKey(vertices[j]))
            {
                averageNormalHash.Add(vertices[j], normals[j]);
            }
            else
            {
                averageNormalHash[vertices[j]] =
                    (averageNormalHash[vertices[j]] + normals[j]).normalized;
            }
        }

        // 注意：Unity 的 mesh.uv2 对应 TEXCOORD1（被 _EffectsMap 使用），
        // mesh.uv3 对应 TEXCOORD2，mesh.uv4 对应 TEXCOORD3。
        var uv3 = new Vector2[mesh.vertexCount];
        var uv4 = new Vector2[mesh.vertexCount];
        for (var j = 0; j < mesh.vertexCount; j++)
        {
            Vector3 n = averageNormalHash[vertices[j]];
            uv3[j] = new Vector2(n.x, n.y);
            uv4[j] = new Vector2(n.z, 0f);
        }

        mesh.uv3 = uv3;
        mesh.uv4 = uv4;
        mesh.UploadMeshData(false);
    }

    private static void WirteAverageNormalToTangent(Mesh mesh)
    {
        var averageNormalHash = new Dictionary<Vector3, Vector3>();
        for (var j = 0; j < mesh.vertexCount; j++)
        {
            if (!averageNormalHash.ContainsKey(mesh.vertices[j]))
            {
                averageNormalHash.Add(mesh.vertices[j], mesh.normals[j]);
            }
            else
            {
                averageNormalHash[mesh.vertices[j]] =
                    (averageNormalHash[mesh.vertices[j]] + mesh.normals[j]).normalized;
            }
        }

        var averageNormals = new Vector3[mesh.vertexCount];
        for (var j = 0; j < mesh.vertexCount; j++)
        {
            averageNormals[j] = averageNormalHash[mesh.vertices[j]];
        }

        var tangents = new Vector4[mesh.vertexCount];
        for (var j = 0; j < mesh.vertexCount; j++)
        {
            tangents[j] = new Vector4(averageNormals[j].x, averageNormals[j].y, averageNormals[j].z, 0);
        }
        mesh.tangents = tangents;
    }
}