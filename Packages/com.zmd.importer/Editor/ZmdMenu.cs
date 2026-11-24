using System.IO;
using UnityEditor;
using UnityEngine;

namespace ZmdImport
{
    /// <summary>菜单入口。</summary>
    public static class ZmdMenu
    {
        [MenuItem("Tools/Zmd/强制重挂贴图（选中模型）", priority = 10)]
        public static void ForceApplySelected()
        {
            var path = Selection.activeObject != null
                ? AssetDatabase.GetAssetPath(Selection.activeObject)
                : null;
            if (string.IsNullOrEmpty(path) || !path.EndsWith(".fbx"))
            {
                Debug.LogWarning("[Zmd] 请先在 Project 里选中一个 FBX。");
                return;
            }
            ZmdMaterialBuilder.Apply(path, force: true);
            AssetDatabase.Refresh();
        }

        [MenuItem("Tools/Zmd/检查导入结果", priority = 20)]
        public static void Validate()
        {
            ZmdManifestIO.ClearCache();
            ZmdValidator.ValidateAll();
        }

        [MenuItem("Tools/Zmd/重新导入选中模型", priority = 30)]
        public static void ReimportSelected()
        {
            var path = Selection.activeObject != null
                ? AssetDatabase.GetAssetPath(Selection.activeObject)
                : null;
            if (string.IsNullOrEmpty(path) || !path.EndsWith(".fbx"))
            {
                Debug.LogWarning("[Zmd] 请先在 Project 里选中一个 FBX。");
                return;
            }
            ZmdManifestIO.ClearCache();
            AssetDatabase.ImportAsset(path, ImportAssetOptions.ForceUpdate);
        }

        [MenuItem("Tools/Zmd/设置/自动挂贴图", priority = 40)]
        public static void ToggleAutoApply()
        {
            ZmdSettings.AutoApply = !ZmdSettings.AutoApply;
            Debug.Log($"[Zmd] 自动挂贴图：{(ZmdSettings.AutoApply ? "开" : "关")}");
        }

        [MenuItem("Tools/Zmd/设置/自动挂贴图", validate = true)]
        public static bool ToggleAutoApplyValidate()
        {
            Menu.SetChecked("Tools/Zmd/设置/自动挂贴图", ZmdSettings.AutoApply);
            return true;
        }

        [MenuItem("Tools/Zmd/设置/详细日志", priority = 41)]
        public static void ToggleVerbose() => ZmdSettings.Verbose = !ZmdSettings.Verbose;

        [MenuItem("Tools/Zmd/设置/详细日志", validate = true)]
        public static bool ToggleVerboseValidate()
        {
            Menu.SetChecked("Tools/Zmd/设置/详细日志", ZmdSettings.Verbose);
            return true;
        }

        [MenuItem("Tools/Zmd/打开导出目录说明", priority = 50)]
        public static void OpenReadme()
        {
            var readme = Path.Combine("Packages/com.zmd.importer", "README.md");
            if (File.Exists(readme)) AssetDatabase.OpenAsset(AssetDatabase.LoadAssetAtPath<TextAsset>(readme));
        }
    }
}
