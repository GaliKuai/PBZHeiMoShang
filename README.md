# 黑魔伤铸魂后动作优化

**Mod Menu 兼容分支**：`git clone --branch feat/modmenu-config https://github.com/GaliKuai/PBZHeiMoShang.git`。兼容包在[独立预发布](https://github.com/GaliKuai/PBZHeiMoShang/releases/tag/v2.0.0-modmenu.1)，不替换原 2.0.0 正式版。官方前置最新核实为 1.5.0；仓库保留官方来源和校验信息。作者不允许转载框架，首次下载可能需要 Nexus 登录，由 agent 完成下载后传给安装器自动部署。已有完整 1.3.0+ 框架和玩家配置保留。


游戏内 Mod Menu 现可配置全部30项设置，菜单为「黑魔伤 · 配置（重启生效）」。**保存后完全退出并重启游戏生效。** 旧JSON保留为备用，菜单已保存的字段优先；详见[Mod Menu配置说明](ModMenu配置说明.md)。兼容版只发布在 `feat/modmenu-config`，主分支不变；本分支安装器会部署菜单入口并检查/补装前置，详见 [Agent 安装说明](AGENTS.md)。

《影之刃零》黑魔伤 MOD 的 UE4SS Lua 本体，版本 2.0.0。包含黑魔杀气、切刀与主动闪避连段、魔气护体、两段大招调整、远程处决和可配置的复活效果。

## 安装

**交给 AI 安装**：把本仓库 Git 地址交给 AI，并说「按仓库的 `AGENTS.md` 安装黑魔伤 MOD，完成后核验结果」。安装流程会定位 Steam 游戏、检查版本、校验 Release 下载、备份旧配置，并提供故障诊断和回滚。具体见 [AI 安装与诊断](AGENTS.md)。

主分支安装器修订 `2.0.0-installer.1` 修复了全新安装时漏掉 `Mods/shared/UEHelpers` 的问题。若旧安装日志出现 `module 'UEHelpers' not found`，更新本仓库后重新运行 `install.ps1`；对于参考版本加载器会补齐依赖，保留已有配置、加载器和其他 MOD。UE MM 管理的安装按 [管理器安装说明](AGENTS.md#ue-mm-管理的安装) 修复。MOD 本体与 v2.0.0 ZIP 保持不变。

**下载发布包**：[GitHub Release v2.0.0](https://github.com/GaliKuai/PBZHeiMoShang/releases/tag/v2.0.0)。选择 `HeiMoShang_2.0.0_Mod_Only.zip`。管理器用户可导入整个 ZIP，已有可用 UE4SS 的手动安装用户可按说明将 ZIP 内的 `platform` 合并到游戏根目录。官方游戏更新后先检查适配状态。

## 配置

ZIP 附配置 GUI、两套预设和说明。也可编辑 `config.json` 后重启游戏。默认主动闪避基础消耗 56 点普通杀气，成功返还实际扣费的一半。默认关闭自动红闪和蓝格。源码的「默认模式」将魔浪滔天的物理和元素伤害系数各设为 ×0.2，对敌杀气伤害系数设为 ×4。黑魔伤被动复活后额外增加 400% 物理与元素承伤（×5），开启觉醒及切刀限制，交战时以 150% 音量播放《赤黑传承》。复活音乐音量支持 0～200%。

已发布的 2.0.0 ZIP 内含发行时的配置。要在现有安装中使用当前仓库默认值，可以先备份游戏 MOD 目录中的 `config.json`，再复制仓库的 `config.json` 并重启游戏。管理器用户请同步管理器库中的同一份配置。

项目采用 [MIT License](LICENSE)。

## 安装器回归检查

`tests/test_install_modmenu.py` 使用真实 MOD/加载器包与合成 Mod Menu 文件夹夹具，验证前置补装/缺失拒绝、TXT 迁移与保留、菜单入口、安装失败回滚、正常回滚及诊断。合成前置不会执行 DLL，不能代替官方 1.5.0 实机兼容测试。

```powershell
python tests/test_install_modmenu.py --mod-archive <HeiMoShang_2.0.0_ModMenu_Config_v2.zip> --loader-archive <PBZ参考加载器ZIP> --output <不存在的输出目录>
```

可加 `--powershell pwsh.exe`。`tests/test_install.py` 继续覆盖 UEHelpers 修补、未知加载器拒绝、损坏包、游戏/进程和目录链接保护；同样传入本分支的兼容包。所有测试仅在专用假游戏目录执行。
