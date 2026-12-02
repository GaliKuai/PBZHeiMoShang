# 黑魔伤铸魂后动作优化

《影之刃零》黑魔伤 MOD 的 UE4SS Lua 本体，版本 2.0.0。包含黑魔杀气、切刀与主动闪避连段、魔气护体、两段大招调整、远程处决和可配置的复活效果。

## 安装

**交给 AI 安装**：把本仓库 Git 地址交给 AI，并说「按仓库的 `AGENTS.md` 安装黑魔伤 MOD，完成后核验结果」。安装流程会定位 Steam 游戏、检查版本、校验 Release 下载、备份旧配置，并提供故障诊断和回滚。具体见 [AI 安装与诊断](AGENTS.md)。

**下载发布包**：[GitHub Release v2.0.0](https://github.com/GaliKuai/PBZHeiMoShang/releases/tag/v2.0.0)。选择 `HeiMoShang_2.0.0_Mod_Only.zip`。管理器用户可导入整个 ZIP，已有可用 UE4SS 的手动安装用户可按说明将 ZIP 内的 `platform` 合并到游戏根目录。官方游戏更新后先检查适配状态。

## 配置

ZIP 附配置 GUI、两套预设和说明。也可编辑 `config.json` 后重启游戏。默认主动闪避基础消耗 56 点普通杀气，成功返还实际扣费的一半。默认关闭自动红闪和蓝格。黑魔伤被动复活后增加 60% 物理与元素承伤、开启觉醒及切刀限制，交战时以 100% 音量播放《赤黑传承》。复活音乐音量支持 0～200%。

项目采用 [MIT License](LICENSE)。
