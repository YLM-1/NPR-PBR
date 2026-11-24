using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace ZmdImport
{
    /// <summary>把 manifest 里的贴图真正挂到 Unity 材质上。</summary>
    public static class ZmdMaterialBuilder
    {
        public static int Apply(string modelAssetPath, bool force = false)
        {
            var manifest = ZmdManifestIO.FindForModel(modelAssetPath);
            if (manifest == null)
            {
                Debug.LogWarning($"[Zmd] 找不到 manifest，跳过：{modelAssetPath}");
                return 0;
            }

            var model = AssetDatabase.LoadAssetAtPath<GameObject>(modelAssetPath);
            if (model == null)
            {
                Debug.LogWarning($"[Zmd] 模型还没导入完成：{modelAssetPath}");
                return 0;
            }

            var dir = (Path.GetDirectoryName(modelAssetPath) ?? "").Replace('\\', '/');
            var lookup = new Dictionary<string, ZmdMaterialEntry>();
            if (manifest.materials != null)
            {
                foreach (var entry in manifest.materials)
                {
                    if (entry == null || string.IsNullOrEmpty(entry.name)) continue;
                    lookup[ZmdManifestIO.NormalizeName(entry.name)] = entry;
                }
            }

            var visited = new HashSet<int>();
            int changed = 0, matched = 0;

            foreach (var renderer in model.GetComponentsInChildren<Renderer>(true))
            {
                foreach (var material in renderer.sharedMaterials)
                {
                    if (material == null || !visited.Add(material.GetInstanceID())) continue;
                    if (!lookup.TryGetValue(ZmdManifestIO.NormalizeName(material.name), out var entry))
                        continue;

                    matched++;
                    if (ApplyToMaterial(material, entry, dir, force))
                    {
                        EditorUtility.SetDirty(material);
                        changed++;
                    }
                }
            }

            if (changed > 0)
            {
                AssetDatabase.SaveAssets();
                Debug.Log($"[Zmd] {Path.GetFileName(modelAssetPath)}：匹配 {matched} 个材质，更新 {changed} 个");
            }
            else if (matched == 0)
            {
                Debug.LogWarning($"[Zmd] {Path.GetFileName(modelAssetPath)}：没有材质能和 manifest 对上，"
                               + "请检查 FBX 里的材质名是否被改过。");
            }

            return changed;
        }

        static bool ApplyToMaterial(Material mat, ZmdMaterialEntry entry, string dir, bool force)
        {
            bool urp = mat.HasProperty("_BaseMap");
            string baseProp = urp ? "_BaseMap" : "_MainTex";
            string bumpProp = mat.HasProperty("_BumpMap") ? "_BumpMap" : null;
            string emissionProp = mat.HasProperty("_EmissionMap") ? "_EmissionMap" : null;

            bool changed = false;
            changed |= SetTexture(mat, baseProp, entry.albedo, dir, force);
            if (urp) changed |= SetTexture(mat, "_MainTex", entry.albedo, dir, force);

            if (entry.normal != null && bumpProp != null)
            {
                changed |= SetTexture(mat, bumpProp, entry.normal, dir, force);
                changed |= EnableKeyword(mat, "_NORMALMAP");
            }
            else if (bumpProp != null)
            {
                changed |= DisableKeyword(mat, "_NORMALMAP");
            }

            if (entry.emission != null && emissionProp != null)
            {
                changed |= SetTexture(mat, emissionProp, entry.emission, dir, force);
                changed |= EnableKeyword(mat, "_EMISSION");
                if (mat.HasProperty("_EmissionColor"))
                {
                    mat.SetColor("_EmissionColor", Color.white);
                    changed = true;
                }
            }
            else if (emissionProp != null)
            {
                changed |= DisableKeyword(mat, "_EMISSION");
            }

            if (entry.alphaClip)
            {
                if (mat.HasProperty("_AlphaClip")) { mat.SetFloat("_AlphaClip", 1f); changed = true; }
                if (mat.HasProperty("_Cutoff")) { mat.SetFloat("_Cutoff", entry.cutoff); changed = true; }
                changed |= EnableKeyword(mat, "_ALPHATEST_ON");
                mat.renderQueue = (int)UnityEngine.Rendering.RenderQueue.AlphaTest;
                mat.SetOverrideTag("RenderType", "TransparentCutout");
            }

            if (mat.HasProperty("_Cull"))
            {
                mat.SetFloat("_Cull", entry.doubleSided ? 0f : 2f);
                changed = true;
            }

            return changed;
        }

        static bool SetTexture(Material mat, string property, ZmdTexRef reference, string dir, bool force)
        {
            if (reference == null || string.IsNullOrEmpty(reference.path) || !mat.HasProperty(property))
                return false;

            var assetPath = (dir + "/" + reference.path).Replace("//", "/");
            var texture = AssetDatabase.LoadAssetAtPath<Texture2D>(assetPath);
            if (texture == null)
            {
                AssetDatabase.ImportAsset(assetPath, ImportAssetOptions.ForceSynchronousImport);
                texture = AssetDatabase.LoadAssetAtPath<Texture2D>(assetPath);
            }
            if (texture == null)
            {
                Debug.LogWarning($"[Zmd] 贴图缺失：{assetPath}");
                return false;
            }

            var current = mat.GetTexture(property);
            if (!force && current == texture) return false;

            mat.SetTexture(property, texture);
            return true;
        }

        static bool EnableKeyword(Material mat, string keyword)
        {
            if (mat.IsKeywordEnabled(keyword)) return false;
            mat.EnableKeyword(keyword);
            return true;
        }

        static bool DisableKeyword(Material mat, string keyword)
        {
            if (!mat.IsKeywordEnabled(keyword)) return false;
            mat.DisableKeyword(keyword);
            return true;
        }
    }
}
