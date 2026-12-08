"use strict";
// Generated from Scripts/config.lua and Scripts/mod_menu.lua.
const descriptor = {
  "id": "PBZHeiMoShang",
  "file": "PBZHeiMoShang.txt",
  "store": "mods",
  "version": "2.1.0",
  "title": "黑魔伤 · 配置（重启生效）",
  "description": "全部选项均在游戏启动时读取。保存后完全退出并重启游戏生效；返回标题、读档或换图不会应用新值。",
  "settings": [
    {
      "type": "heading",
      "label": "大招与护体"
    },
    {
      "key": "mainSeconds",
      "label": "一段强化时间",
      "help": "秒；一段刷新为此时长，护体同步。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 20,
      "min": 0.1,
      "max": 3600,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "exitAddSeconds",
      "label": "二段追加时间",
      "help": "秒；当前剩余时间加此值，护体同步。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 10,
      "min": 0.1,
      "max": 3600,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "attackMultiplier",
      "label": "强化攻击倍率",
      "help": "1.1 表示攻击加成 10%。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 1.1,
      "min": 0.1,
      "max": 10,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "guardDamageMultiplier",
      "label": "魔气护体减伤（%）",
      "help": "降低受到的物理与元素生命伤害；填写40表示减伤40%。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 40.0,
      "min": 0,
      "max": 99.0,
      "step": 5,
      "slider": false
    },
    {
      "key": "guardSuperArmorEnabled",
      "label": "魔气护体给予霸体",
      "help": "关闭后仍保留护体减伤和持续时间。 保存后完全退出并重启游戏生效。",
      "type": "toggle",
      "default": true
    },
    {
      "type": "heading",
      "label": "正常切刀"
    },
    {
      "key": "switchChiSeconds",
      "label": "切刀初始气凝",
      "help": "秒。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 20,
      "min": 0.1,
      "max": 3600,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "switchPerfectChiAdd",
      "label": "切刀完闪追加气凝",
      "help": "秒；加在动作开始时的气凝期限上。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 10,
      "min": 0,
      "max": 3600,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "switchGuardSeconds",
      "label": "切刀完闪护体",
      "help": "秒。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 5,
      "min": 0.1,
      "max": 3600,
      "step": 0.05,
      "slider": false
    },
    {
      "type": "heading",
      "label": "主动闪避"
    },
    {
      "key": "manualChiSeconds",
      "label": "主动初始气凝",
      "help": "秒；使用 LB＋Y 主动闪避。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 10,
      "min": 0.1,
      "max": 3600,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "manualPerfectChiAdd",
      "label": "主动完闪追加气凝",
      "help": "秒；加在动作开始时的气凝期限上。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 5,
      "min": 0,
      "max": 3600,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "manualGuardSeconds",
      "label": "主动完闪护体",
      "help": "秒。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 6.5,
      "min": 0.1,
      "max": 3600,
      "step": 0.05,
      "slider": false
    },
    {
      "type": "heading",
      "label": "杀气费用"
    },
    {
      "key": "manualCostMode",
      "label": "杀气消耗模式",
      "help": "只使用所选模式的数值，之后计算饰品减耗。 保存后完全退出并重启游戏生效。",
      "type": "choice",
      "default": "fixed",
      "options": [
        {
          "value": "fixed",
          "label": "固定点数"
        },
        {
          "value": "percent",
          "label": "最大杀气百分比"
        }
      ]
    },
    {
      "key": "manualCostFixed",
      "label": "固定消耗点数",
      "help": "直接填写消耗的普通杀气点数。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 56,
      "min": 0,
      "max": 100000,
      "step": 1,
      "slider": false,
      "enabledWhen": {
        "key": "manualCostMode",
        "equals": "fixed"
      },
      "disabledReason": "选择对应的杀气费用模式后可调整。"
    },
    {
      "key": "manualCostPercent",
      "label": "最大杀气百分比",
      "help": "填 12 表示消耗当前最大杀气槽的 12%。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 12,
      "min": 0,
      "max": 100,
      "step": 1,
      "slider": false,
      "enabledWhen": {
        "key": "manualCostMode",
        "equals": "percent"
      },
      "disabledReason": "选择对应的杀气费用模式后可调整。"
    },
    {
      "key": "manualRefund",
      "label": "成功返还（实际扣费%）",
      "help": "填写50表示返还本次实际扣费的50%。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 50.0,
      "min": 0,
      "max": 100,
      "step": 5,
      "slider": false
    },
    {
      "type": "heading",
      "label": "伤害与自动防御"
    },
    {
      "key": "exitPhysicalMultiplier",
      "label": "二段物理伤害倍率",
      "help": "相对原生资源；0.8 表示 80%。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.2,
      "min": 0,
      "max": 10,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "exitElementalMultiplier",
      "label": "二段元素伤害倍率",
      "help": "相对原生资源；0.8 表示 80%。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.2,
      "min": 0,
      "max": 10,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "exitAngerMultiplier",
      "label": "二段敌方杀气伤害",
      "help": "相对原生资源；1.3 表示 130%。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 4,
      "min": 0,
      "max": 10,
      "step": 0.1,
      "slider": false
    },
    {
      "key": "autoPerfectDodge",
      "label": "自动完闪红光",
      "help": "仅大招强化期间；关闭后保留手动判定。 保存后完全退出并重启游戏生效。",
      "type": "toggle",
      "default": false
    },
    {
      "key": "autoPerfectBlock",
      "label": "自动完美格挡蓝光",
      "help": "仅大招强化期间；关闭后保留手动判定。 保存后完全退出并重启游戏生效。",
      "type": "toggle",
      "default": false
    },
    {
      "type": "heading",
      "label": "复活被动"
    },
    {
      "key": "rebirthVulnerabilityEnabled",
      "label": "复活后添加易伤",
      "help": "独立自身 Debuff；关闭后不施加易伤。 保存后完全退出并重启游戏生效。",
      "type": "toggle",
      "default": true
    },
    {
      "key": "rebirthVulnerabilityPercent",
      "label": "易伤增加百分比",
      "help": "填写 30 表示承伤 ×1.3；1000 表示 ×11。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 400,
      "min": 0,
      "max": 1000,
      "step": 1,
      "slider": false
    },
    {
      "key": "rebirthAllowWeaponSwitch",
      "label": "复活后禁止切换武器",
      "help": "默认开启禁止；取消勾选仍保留其他复活效果和交战音乐。 保存后完全退出并重启游戏生效。",
      "type": "toggle",
      "default": true
    },
    {
      "key": "rebirthAwakeningEnabled",
      "label": "复活后获得血脉觉醒",
      "help": "不自动附送魔气护体；正常主动 LT 保持原有规则。 保存后完全退出并重启游戏生效。",
      "type": "toggle",
      "default": true
    },
    {
      "key": "rebirthAwakeningSeconds",
      "label": "复活血脉觉醒时间",
      "help": "从复活开始计秒，不自动续期；原版复活次数恢复会提前结束。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 999,
      "min": 0.1,
      "max": 3600,
      "step": 0.05,
      "slider": false
    },
    {
      "type": "heading",
      "label": "复活音乐"
    },
    {
      "key": "rebirthMusicEnabled",
      "label": "复活后自动切换音乐",
      "help": "仅交战时切换；脱战恢复原生音乐。 保存后完全退出并重启游戏生效。",
      "type": "toggle",
      "default": true
    },
    {
      "key": "rebirthMusicFastSwitch",
      "label": "快速强切音乐",
      "help": "重开当前战斗BGM，减少沿用原曲状态的过渡；关闭则使用原生切换。 保存后完全退出并重启游戏生效。",
      "type": "toggle",
      "default": true
    },
    {
      "key": "rebirthMusicFadeSeconds",
      "label": "切换淡出时间",
      "help": "秒；仅快速强切旧曲时生效，0为立即停止。新曲加载与前奏另计。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 0.1,
      "min": 0,
      "max": 5,
      "step": 0.05,
      "slider": false
    },
    {
      "key": "rebirthMusicVolumePercent",
      "label": "复活音乐临时音量",
      "help": "相对当前战斗音乐；0 静音，100 原音量，超过 100 放大。 保存后完全退出并重启游戏生效。",
      "type": "number",
      "default": 150,
      "min": 0,
      "max": 200,
      "step": 1,
      "slider": false
    },
    {
      "key": "rebirthMusicTrack",
      "label": "切换的战斗音乐",
      "help": "赤黑传承：龙柱阶段；赤黑诀别：暗魔天堡之主阶段。 保存后完全退出并重启游戏生效。",
      "type": "choice",
      "default": "chihei_chuancheng",
      "options": [
        {
          "value": "chihei_chuancheng",
          "label": "赤黑传承"
        },
        {
          "value": "chihei_juebie",
          "label": "赤黑诀别"
        }
      ]
    }
  ]
};
let lastReminder = -Infinity;
descriptor.onChange = function () {
    const active = globalThis.PBZModsMenu, now = Date.now();
    if (active && typeof active.toast === "function" && now-lastReminder >= 3000) {
        lastReminder=now;active.toast("黑魔伤：配置需要保存并重启游戏后生效。");
    }
};
const menu=globalThis.PBZModsMenu || (globalThis.PBZModsMenu=[]);
if (typeof menu.register === "function") {
    const result=menu.register(descriptor);
    if (!result || !result.ok) throw new Error("PBZHeiMoShang menu registration failed");
} else menu.push(descriptor);
exports.stop=function(){const active=globalThis.PBZModsMenu;if(active&&typeof active.unregister==='function')active.unregister(descriptor.id);};
