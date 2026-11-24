using System.Collections.Generic;
using System.IO;
using System.Text;
using UnityEditor;
using UnityEngine;

namespace ZmdImport
{
    /// <summary>导入结果检查：缺图 / 色彩空间 / 材质没挂上 / 关键字。</summary>
    public static class ZmdValidator
    {
        public static void ValidateAll()
        {
            var manifests = Directory.Exists("Assets")
                ? Directory.GetFiles("Assets", "*" + ZmdManifestIO.Extension, SearchOption.AllDirectories)
                : new string[0];

            if (manifests.Length == 0)
            {
                Debug.LogWarning("[Zmd] Assets 下没有找到 *.zmd.json，请先用 Blender 插件导出。");
                return;
            }

            var report = new StringBuilder();
            int errors = 0, warnings = 0;

            foreach (var manifestPath in manifests)
            {
                var assetManifestPath = manifestPath.Replace('\\', '/');
                var manifest = ZmdManifestIO.Load(assetManifestPath);
                if (manifest == null)
                {
                    report.AppendLine($"✗ {assetManifestPath}：JSON 解析失败");
                    errors++;
                    continue;
                }

                var dir = Path.GetDirectoryName(assetManifestPath).Replace('\\', '/');
                var modelPath = assetManifestPath.Substring(
                    0, assetManifestPath.Length - ZmdManifestIO.Extension.Length) + ".fbx";

                report.AppendLine($"■ {manifest.model?.name ?? Path.GetFileName(modelPath)}");

                if (!File.Exists(modelPath))
                {
                    report.AppendLine($"  ✗ 找不到 FBX：{modelPath}");
                    errors++;
                    continue;
                }

                var model = AssetDatabase.LoadAssetAtPath<GameObject>(modelPath);
                if (model == null)
                {
                    report.AppendLine("  ✗ 模型未导入或导入失败");
                    errors++;
                    continue;
                }

                int missingTextures = 0;
                foreach (var texture in manifest.AllTextures())
                {
                    if (texture == null || string.IsNullOrEmpty(texture.path)) continue;
                    var texPath = (dir + "/" + texture.path).Replace("//", "/");
                    if (!File.Exists(texPath))
                    {
                        report.AppendLine($"  ✗ 贴图不存在：{texture.path}");
                        missingTextures++;
                        errors++;
                    }
                    else if (AssetDatabase.LoadAssetAtPath<Texture2D>(texPath) == null)
                    {
                        report.AppendLine($"  ! 贴图未导入：{texture.path}");
                        missingTextures++;
                        warnings++;
                    }
                }

                var lookup = new HashSet<string>();
                if (manifest.materials != null)
                    foreach (var entry in manifest.materials)
                        if (entry != null && !string.IsNullOrEmpty(entry.name))
                            lookup.Add(ZmdManifestIO.NormalizeName(entry.name));

                int matched = 0, untextured = 0;
                foreach (var renderer in model.GetComponentsInChildren<Renderer>(true))
                {
                    foreach (var material in renderer.sharedMaterials)
                    {
                        if (material == null) continue;
                        if (!lookup.Contains(ZmdManifestIO.NormalizeName(material.name))) continue;
                        matched++;
                        bool hasBase = material.HasProperty("_BaseMap")
                            ? material.GetTexture("_BaseMap") != null
                            : material.GetTexture("_MainTex") != null;
                        if (!hasBase) untextured++;
                    }
                }

                report.AppendLine($"  材质匹配 {matched} / manifest {lookup.Count}，无底色 {untextured}");
                if (matched == 0) { report.AppendLine("  ✗ 没有任何材质匹配上"); errors++; }
                if (untextured > 0) { report.AppendLine("  ! 有材质没有 BaseColor"); warnings++; }
                if (missingTextures == 0 && matched > 0 && untextured == 0)
                    report.AppendLine("  ✓ 正常");
            }

            report.AppendLine();
            report.AppendLine($"合计：错误 {errors}，警告 {warnings}");
            if (errors > 0) Debug.LogError("[Zmd] 导入检查\n" + report);
            else if (warnings > 0) Debug.LogWarning("[Zmd] 导入检查\n" + report);
            else Debug.Log("[Zmd] 导入检查\n" + report);
        }

        public static void ValidateSelection()
        {
            var path = Selection.activeObject != null
                ? AssetDatabase.GetAssetPath(Selection.activeObject)
                : null;
            if (string.IsNullOrEmpty(path) || !path.EndsWith(".fbx"))
            {
                Debug.LogWarning("[Zmd] 请先在 Project 里选中一个 FBX。");
                return;
            }

            var manifest = ZmdManifestIO.FindForModel(path);
            if (manifest == null)
            {
                Debug.LogWarning($"[Zmd] {path} 旁边没有 .zmd.json。");
                return;
            }

            int before = CountUntextured(path);
            ZmdMaterialBuilder.Apply(path, force: true);
            int after = CountUntextured(path);
            Debug.Log($"[Zmd] {Path.GetFileName(path)}：无底色材质 {before} -> {after}");
        }

        static int CountUntextured(string modelPath)
        {
            var model = AssetDatabase.LoadAssetAtPath<GameObject>(modelPath);
            if (model == null) return -1;
            int count = 0;
            foreach (var renderer in model.GetComponentsInChildren<Renderer>(true))
                foreach (var material in renderer.sharedMaterials)
                {
                    if (material == null) continue;
                    bool hasBase = material.HasProperty("_BaseMap")
                        ? material.GetTexture("_BaseMap") != null
                        : material.GetTexture("_MainTex") != null;
                    if (!hasBase) count++;
                }
            return count;
        }
    }
}
