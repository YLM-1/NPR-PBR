using System;
using System.Collections.Generic;
using UnityEditor;
using UnityEngine;

namespace ZmdImport
{
    /// <summary>模型导入设置 + 导入完成后的贴图挂接。</summary>
    public class ZmdModelPostprocessor : AssetPostprocessor
    {
        static readonly List<string> Pending = new List<string>();

        void OnPreprocessModel()
        {
            if (!assetPath.EndsWith(".fbx", StringComparison.OrdinalIgnoreCase)) return;

            var manifest = ZmdManifestIO.FindForModel(assetPath);
            if (manifest == null) return;

            var importer = (ModelImporter)assetImporter;

            // 让 Unity 自己生成 URP/Lit 材质（贴图由后面的 postprocess 校正）
            importer.materialImportMode = ModelImporterMaterialImportMode.ImportStandard;

            // 角色模型：要骨骼、要形态键、先不要动画
            importer.importBlendShapes = true;
            importer.importAnimation = false;
            importer.animationType = ModelImporterAnimationType.None;
            importer.importCameras = false;
            importer.importLights = false;
            importer.importVisibility = false;

            // 单位与坐标：Blender 端已经按 1 单位 = 1 米导出
            importer.globalScale = 1f;
            importer.useFileScale = true;

            // 法线/切线：卡通渲染需要切线空间法线
            importer.importNormals = ModelImporterNormals.Import;
            importer.importTangents = ModelImporterTangents.CalculateMikk;

            // 角色不要压缩网格、不要合并
            importer.meshCompression = ModelImporterMeshCompression.Off;
            importer.optimizeMeshPolygons = false;
            importer.optimizeMeshVertices = false;
            importer.isReadable = false;
            importer.addCollider = false;
        }

        void OnPostprocessModel(GameObject root)
        {
            if (ZmdManifestIO.FindForModel(assetPath) != null)
                Pending.Add(assetPath);
        }

        static void OnPostprocessAllAssets(string[] importedAssets, string[] deletedAssets,
                                           string[] movedAssets, string[] movedFromAssetPaths)
        {
            if (Pending.Count == 0) return;

            var queue = new List<string>(Pending);
            Pending.Clear();

            if (!ZmdSettings.AutoApply) return;
            foreach (var path in queue)
            {
                try
                {
                    ZmdMaterialBuilder.Apply(path);
                }
                catch (Exception e)
                {
                    Debug.LogError($"[Zmd] 自动挂贴图失败：{path}\n{e}");
                }
            }
        }
    }
}
