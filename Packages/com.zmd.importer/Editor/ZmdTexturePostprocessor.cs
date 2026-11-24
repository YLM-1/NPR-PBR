using System;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace ZmdImport
{
    /// <summary>按 manifest 自动设置贴图导入参数（sRGB / NormalMap / 尺寸）。</summary>
    public class ZmdTexturePostprocessor : AssetPostprocessor
    {
        void OnPreprocessTexture()
        {
            var extension = Path.GetExtension(assetPath).ToLowerInvariant();
            if (extension != ".png" && extension != ".tga" && extension != ".jpg"
                && extension != ".jpeg" && extension != ".tif" && extension != ".tiff")
                return;

            var manifest = ZmdManifestIO.FindForAssetFolder(assetPath);
            if (manifest == null) return;

            var fileName = Path.GetFileName(assetPath);
            bool found = false, isNormal = false, isMask = false, isSrgb = true;
            int maxAspect = 0;

            foreach (var material in manifest.materials)
            {
                if (material == null) continue;
                if (Match(material.normal, fileName))
                {
                    found = true; isNormal = true; isSrgb = false;
                    maxAspect = Mathf.Max(maxAspect, Mathf.Max(material.normal.width, material.normal.height));
                }
                if (Match(material.mask, fileName))
                {
                    found = true; isMask = true; isSrgb = false;
                    maxAspect = Mathf.Max(maxAspect, Mathf.Max(material.mask.width, material.mask.height));
                }
                if (Match(material.albedo, fileName) || Match(material.emission, fileName))
                {
                    found = true;
                    var reference = Match(material.albedo, fileName) ? material.albedo : material.emission;
                    maxAspect = Mathf.Max(maxAspect, Mathf.Max(reference.width, reference.height));
                }
            }

            if (!found) return;

            var importer = (TextureImporter)assetImporter;
            importer.textureType = isNormal ? TextureImporterType.NormalMap : TextureImporterType.Default;
            importer.sRGBTexture = !isNormal && !isMask && isSrgb;
            importer.alphaSource = TextureImporterAlphaSource.FromInput;
            importer.alphaIsTransparency = false;
            importer.mipmapEnabled = true;
            importer.isReadable = false;
            importer.wrapMode = TextureWrapMode.Repeat;
            importer.filterMode = FilterMode.Bilinear;
            importer.textureCompression = TextureImporterCompression.CompressedHQ;
            importer.maxTextureSize = PickSize(maxAspect);
        }

        static bool Match(ZmdTexRef reference, string fileName)
        {
            if (reference == null || string.IsNullOrEmpty(reference.path)) return false;
            return string.Equals(Path.GetFileName(reference.path), fileName, StringComparison.OrdinalIgnoreCase);
        }

        static int PickSize(int sourceSize)
        {
            if (sourceSize <= 0) return 2048;
            if (sourceSize <= 512) return 512;
            if (sourceSize <= 1024) return 1024;
            if (sourceSize <= 2048) return 2048;
            return 4096;
        }
    }
}
