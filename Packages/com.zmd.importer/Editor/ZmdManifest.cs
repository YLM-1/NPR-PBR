using System;
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace ZmdImport
{
    /// <summary>单张贴图的描述。路径相对于 manifest 所在目录。</summary>
    [Serializable]
    public class ZmdTexRef
    {
        public string path;
        public bool srgb = true;
        public bool flipG;
        public int width;
        public int height;
    }

    /// <summary>一个材质的贴图映射。</summary>
    [Serializable]
    public class ZmdMaterialEntry
    {
        public string name;
        public string role;
        public string roleLabel;
        public ZmdTexRef albedo;
        public ZmdTexRef normal;
        public ZmdTexRef emission;
        public ZmdTexRef mask;
        public bool alphaClip;
        public float cutoff = 0.5f;
        public bool doubleSided;
    }

    [Serializable]
    public class ZmdModelInfo
    {
        public string name;
        public string fbx;
        public string[] armatures;
        public float heightMeters;
        public int objects;
        public int vertices;
        public int polygons;
        public int shapeKeyMeshes;
    }

    [Serializable]
    public class ZmdSourceInfo
    {
        public string blender;
        public string blend;
        public string exportedUtc;
    }

    /// <summary>与 Blender 端 manifest 一一对应。</summary>
    [Serializable]
    public class ZmdManifest
    {
        public string schema;
        public string generator;
        public ZmdSourceInfo source;
        public ZmdModelInfo model;
        public string texturesFolder;
        public ZmdMaterialEntry[] materials;

        public IEnumerable<ZmdTexRef> AllTextures()
        {
            if (materials == null) yield break;
            foreach (var m in materials)
            {
                if (m == null) continue;
                if (m.albedo != null && !string.IsNullOrEmpty(m.albedo.path)) yield return m.albedo;
                if (m.normal != null && !string.IsNullOrEmpty(m.normal.path)) yield return m.normal;
                if (m.emission != null && !string.IsNullOrEmpty(m.emission.path)) yield return m.emission;
                if (m.mask != null && !string.IsNullOrEmpty(m.mask.path)) yield return m.mask;
            }
        }
    }

    /// <summary>manifest 的读取、缓存、定位。</summary>
    public static class ZmdManifestIO
    {
        public const string Extension = ".zmd.json";

        static readonly Dictionary<string, (DateTime stamp, ZmdManifest manifest)> Cache =
            new Dictionary<string, (DateTime, ZmdManifest)>();

        /// <summary>模型资产路径 -> manifest 资产路径。</summary>
        public static string ManifestPathForModel(string modelAssetPath)
        {
            if (string.IsNullOrEmpty(modelAssetPath)) return null;
            var dir = Path.GetDirectoryName(modelAssetPath);
            var name = Path.GetFileNameWithoutExtension(modelAssetPath);
            if (string.IsNullOrEmpty(dir)) return name + Extension;
            return (dir.Replace('\\', '/') + "/" + name + Extension).Replace("//", "/");
        }

        public static ZmdManifest FindForModel(string modelAssetPath)
        {
            var path = ManifestPathForModel(modelAssetPath);
            return string.IsNullOrEmpty(path) ? null : Load(path);
        }

        public static ZmdManifest Load(string manifestAssetPath)
        {
            if (string.IsNullOrEmpty(manifestAssetPath) || !File.Exists(manifestAssetPath)) return null;
            var stamp = File.GetLastWriteTimeUtc(manifestAssetPath);
            if (Cache.TryGetValue(manifestAssetPath, out var cached) && cached.stamp == stamp)
                return cached.manifest;

            try
            {
                var manifest = JsonUtility.FromJson<ZmdManifest>(File.ReadAllText(manifestAssetPath));
                Cache[manifestAssetPath] = (stamp, manifest);
                return manifest;
            }
            catch (Exception e)
            {
                Debug.LogError($"[Zmd] manifest 解析失败：{manifestAssetPath}\n{e.Message}");
                return null;
            }
        }

        /// <summary>按贴图路径找到同目录的 manifest（贴图与 FBX 同级）。</summary>
        public static readonly Dictionary<string, ZmdManifest> FolderCache =
            new Dictionary<string, ZmdManifest>();

        public static ZmdManifest FindForAssetFolder(string assetPath)
        {
            var dir = (Path.GetDirectoryName(assetPath) ?? "").Replace('\\', '/');
            if (FolderCache.TryGetValue(dir, out var cached)) return cached;

            ZmdManifest result = null;
            try
            {
                if (Directory.Exists(dir))
                {
                    foreach (var file in Directory.GetFiles(dir, "*" + Extension))
                    {
                        result = Load(file.Replace('\\', '/'));
                        if (result != null) break;
                    }
                }
            }
            catch (Exception e)
            {
                Debug.LogWarning($"[Zmd] 扫描目录失败：{dir}（{e.Message}）");
            }

            FolderCache[dir] = result;
            return result;
        }

        public static void ClearCache()
        {
            Cache.Clear();
            FolderCache.Clear();
        }

        /// <summary>把 FBX 里的材质名和 manifest 里的名字对齐。</summary>
        public static string NormalizeName(string name)
        {
            if (string.IsNullOrEmpty(name)) return "";
            var n = name.Replace("__ZMD", "").ToLowerInvariant();
            var sb = new System.Text.StringBuilder(n.Length);
            foreach (var c in n)
                if (char.IsLetterOrDigit(c)) sb.Append(c);
            return sb.ToString();
        }
    }
}
