using UnityEditor;
using UnityEngine;

namespace ZmdImport
{
    /// <summary>插件开关（EditorPrefs，跨会话保留）。</summary>
    public static class ZmdSettings
    {
        const string AutoApplyKey = "ZmdImport.AutoApply";
        const string VerboseKey = "ZmdImport.Verbose";

        public static bool AutoApply
        {
            get => EditorPrefs.GetBool(AutoApplyKey, true);
            set => EditorPrefs.SetBool(AutoApplyKey, value);
        }

        public static bool Verbose
        {
            get => EditorPrefs.GetBool(VerboseKey, false);
            set => EditorPrefs.SetBool(VerboseKey, value);
        }
    }
}
