# Zmd Importer（Unity 端）

配合 Blender 插件 `ZmdImport` 使用：读取 FBX 旁边的 `<模型名>.zmd.json`，
自动把贴图挂到材质，并设置正确的贴图导入参数。

## 安装

把 `com.zmd.importer` 文件夹放到：

* `<工程>/Packages/com.zmd.importer`（推荐，本地包）
* 或 `<工程>/Assets/ZmdImporter`

支持 Unity 2022.3+，Built-in / URP 均可。

## 导入时自动做的事

| 阶段 | 行为 |
|---|---|
| `OnPreprocessModel` | `materialImportMode=ImportStandard`、`globalScale=1`、导入法线/切线、形态键、不导动画、不压缩网格 |
| `OnPreprocessTexture` | 法线 → `NormalMap + Linear`；遮罩 → `sRGB=false`；底色/自发光 → `sRGB=true`；按原图定 `maxTextureSize` |
| `OnPostprocessAllAssets` | 按 manifest 挂 `_BaseMap`/`_BumpMap`/`_EmissionMap`，开关 `_NORMALMAP`/`_EMISSION`，处理 AlphaClip 与双面 |

## 菜单

* `Tools/Zmd/强制重挂贴图（选中模型）`：覆盖式重建（用于贴图被手动改乱）
* `Tools/Zmd/检查导入结果`：扫描所有 manifest，报告缺图、未匹配材质、色彩空间
* `Tools/Zmd/重新导入选中模型`：清缓存后重导
* `Tools/Zmd/设置/自动挂贴图`：总开关（关闭后只做导入参数，不挂图）

## 注意

* 贴图必须与 FBX 同级，且文件名不要改（manifest 按文件名匹配）。
* 材质名不要改；匹配时会去掉 `__ZMD` 后缀并归一化。
* 手动替换过的贴图在下次重导时会被 manifest 覆盖（`强制重挂` 一定覆盖；
  普通导入只在贴图不一致时覆盖）。需要保护时先关掉「自动挂贴图」。
