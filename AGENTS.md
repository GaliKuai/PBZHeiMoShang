# 黑魔伤 MOD 的安装与诊断

本文件供从仓库地址接手安装的 AI 和玩家使用。适用 Windows Steam 版《影之刃零》（AppID `4115450`）。安装器校验游戏 `platform/steam/PBZ.exe` 的 SHA-256，参考构建为 `26936481`。适配依据是该构建的加载器和 MOD 测试记录。以后更新游戏时，先重新确认原生兼容性。

## 自动安装

1. 将 `https://github.com/GaliKuai/PBZHeiMoShang.git` 克隆到独立工作目录。使用仓库根的 `install.ps1`，运行前读本文件和脚本。保留游戏下载目录和仓库目录各自独立。
2. 在仓库根运行 `powershell.exe -NoProfile -File .\install.ps1 -Mode Diagnose`。脚本从 Steam 注册表、库列表和 AppID 清单定位游戏。若没有唯一结果，在 Steam 打开游戏的「管理 → 浏览本地文件」，用 `-GameRoot` 指定那个目录。继续前确保游戏、UE MM 和本 MOD 配置窗口已保存并退出。
3. 未受 UE MM 管理时，运行 `powershell.exe -NoProfile -File .\install.ps1`，需要时附上 `-GameRoot`。脚本固定下载 `v2.0.0` 的 `HeiMoShang_2.0.0_Mod_Only.zip`，验证 SHA-256，暂存整套文件，保留现有 `config.json` 的原始字节，并在 `platform/steam/.PBZHeiMoShang-backups` 保留旧版本。初次安装缺少 UE4SS 时，仅对参考游戏程序安装带 PBZ 专用签名的固定 UE4SS 发行版，校验下载后安装加载文件及必需的 `Mods/shared/UEHelpers/UEHelpers.lua`，不安装示例 MOD。现有完整 UE4SS 和已有 UEHelpers 文件保留。对于旧安装器漏装共享模块的参考加载器，新脚本仅补齐该文件；未知加载器缺少模块时停止并要求使用对应发行版修复。已有下载可用 `-ArchivePath` 和 `-LoaderArchivePath` 指定本地文件，仍做同样的校验。
4. `result=installed` 和 `filesVerified=43` 表示 MOD 磁盘部署成功。安装器修订号为 `2.0.0-installer.1`，新装或修补 UEHelpers 时校验固定 SHA-256，另输出 `ueHelpersInstalled`、`ueHelpersPresent`、`ueHelpersMatchesReference`；已有不同版本模块会保留原文件，`MatchesReference=false` 不表示已验证其兼容性。启动游戏进存档，再运行 `-Mode Diagnose`。在本次启动的 `platform/steam/ue4ss/UE4SS.log` 核对 `[PBZHeiMoShang] starting 2.0.0` 和进入适用角色场景后的 `READY 2.0.0`，随后实际验证切刀、复活和回检查点。功能验证以触发后的实际行为为准。

如果系统执行策略阻止脚本，先核对来源和脚本内容。仅在本机规则允许且用户选择信任时，用 `Unblock-File -LiteralPath .\install.ps1` 清除该文件的下载标记。组织级限制交由管理员处理。

## UE MM 管理的安装

如果诊断出现 `MANAGER_OWNED`，或用户的 UE MM 已有该 MOD 条目，由 UE MM 保持所有权。下载 Release 的 ZIP，用脚本中的固定 SHA-256 校验，备份管理器库和游戏副本中的旧 `config.json`，在 UE MM 导入整个 ZIP 并更新或替换原有条目。确认库和游戏只各保留一个该 MOD 副本，核对版本、启用状态和旧配置后再启动游戏。缺少加载器时使用管理器提供的、与当前游戏构建匹配的加载器，或先按下表复核。界面与菜单名称因 UE MM 版本而异。保留其他条目，交由管理器处理其清单和回滚。

## 兼容性诊断

| 观察结果 | 下一步 |
| --- | --- |
| `GAME_BUILD`，或 Steam 更新后游戏 SHA-256 改变 | 记录当前 Steam build 与 EXE 哈希，检查本仓库是否已有对应该构建的新版 Release。若没有，回滚已由脚本安装的 MOD 或在管理器停用它，先验证游戏和加载器，再等与新构建相符的 MOD。禁止用修改校验、修改游戏文件或猜测 Hook 偏移来通过安装。 |
| `LOADER_PARTIAL`，或启动后没有新的 `UE4SS.log` | 在 `platform/steam` 核对 `PBZ.exe`、代理 DLL 和 `ue4ss/UE4SS.dll`，确认与当前游戏构建配套。备份并移出明确识别的旧加载器后重试，涉及其他 MOD 时先留存其配置及加载器文件。已有未知代理或多个代理时，核对来源后再决定保留哪一个。 |
| `UEHELPERS_MISSING`、`ueHelpersPresent=false`，或日志报 `module 'UEHelpers' not found` | 检查 `platform/steam/ue4ss/Mods/shared/UEHelpers/UEHelpers.lua`。旧安装器曾在全新安装时漏掉此共享依赖。未受 UE MM 管理的参考加载器，可更新仓库后重新运行 `install.ps1`，仅补齐共享模块并保留原配置与其他 MOD。未知加载器请从其对应发行包恢复，管理器安装交由管理器保持所有权。不要把共享模块删作示例 MOD。 |
| `CUSTOM_MOD_PATHS`、`MOD_DISABLED` 或 `MOD_LIST_JSON_INVALID` | 查看 UE4SS `UE4SS-settings.ini` 的 `ModsFolderPath`、`ModsFolderPaths`、`ControllingModsTxt` 及实际 `Mods` 下的 `mods.txt`、`mods.json`。按用户选定的加载路径启用本 MOD，保留其他条目和加载顺序。自定义路径交由对应管理器或手动安装。 |
| `DUPLICATE_MOD` | 对照各副本的 `mod-id.txt` 与 `Scripts/main.lua`，将确认是本 MOD 的备份移出全部加载目录。保留原配置，重新诊断。 |
| `SHA256_MISMATCH` / `RELEASE_ASSET` | 重新从固定版本 Release 下载，使用 `Get-FileHash -Algorithm SHA256` 核对；可用 `-ArchivePath` 传入已核验的 ZIP。 |
| `configJsonObject=false`、配置读回异常或某个功能表现不符 | 备份旧配置。从包内默认配置恢复或用 GUI 载入「接近原版」排除现有设置影响，核对复活音乐、霸体、杀气费用对应开关后重启。诊断中的 JSON 检查只验证根对象，具体字段以 Lua 启动校验日志为准。 |
| 有本 MOD 的 `starting`，进入存档后缺少 `READY` 或出现 Lua／Hook 错误 | 读取本次启动中最早一条相关错误，核对版本、重复加载和对应模块。只启用本 MOD 复现一次，再逐个恢复可能改动同一机制的 MOD，例如切刀或复活 MOD。记录实际触发步骤，完成后恢复其他 MOD 原来的启用状态。游戏崩溃时先回滚或停用本 MOD，再区分加载器和组合冲突。 |

手动安装回滚运行 `powershell.exe -NoProfile -File .\install.ps1 -Mode Rollback`，需要时附原 `-GameRoot`。它恢复最近一次脚本安装之前的 MOD 目录，当前版本和配置留在该备份的 `after-rollback`。首次安装回滚会移出 MOD 目录。正常回滚保留 UE4SS，以便其他 MOD 继续使用。启动失败且不存在脚本备份时，在原管理器停用，或退出游戏后将本 MOD 目录移出加载目录。

记录结果时只提供游戏 build、EXE SHA-256、UE4SS 版本、MOD 版本、发生问题的步骤和数行必要日志。分享前去掉本机路径、账户标识和其他私人内容。`Diagnose` 会显示游戏目录，仅供本机定位。需要改原生 Hook 时，先取得支持该游戏构建的证据；未知错误优先恢复游戏并复现。不能仅凭启动日志判断战斗功能或所有 MOD 组合已经兼容。
