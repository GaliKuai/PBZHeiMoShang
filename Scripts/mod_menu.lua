-- Startup-only Mod Menu text overlay. No hooks, native calls, writes or polling.
local M={id="PBZHeiMoShang",fields={{key="mainSeconds",label="一段强化时间",group="大招与护体",help="秒；一段刷新为此时长，护体同步。",scale=1,step=0.05},{key="exitAddSeconds",label="二段追加时间",group="大招与护体",help="秒；当前剩余时间加此值，护体同步。",scale=1,step=0.05},{key="attackMultiplier",label="强化攻击倍率",group="大招与护体",help="1.1 表示攻击加成 10%。",scale=1,step=0.1},{key="guardDamageMultiplier",label="魔气护体减伤（%）",group="大招与护体",help="降低受到的物理与元素生命伤害；填写40表示减伤40%。",scale=-100,step=5,offset=100},{key="guardSuperArmorEnabled",label="魔气护体给予霸体",group="大招与护体",help="关闭后仍保留护体减伤和持续时间。",scale=1,step=0.1},{key="switchChiSeconds",label="切刀初始气凝",group="正常切刀",help="秒。",scale=1,step=0.05},{key="switchPerfectChiAdd",label="切刀完闪追加气凝",group="正常切刀",help="秒；加在动作开始时的气凝期限上。",scale=1,step=0.1},{key="switchGuardSeconds",label="切刀完闪护体",group="正常切刀",help="秒。",scale=1,step=0.05},{key="manualChiSeconds",label="主动初始气凝",group="主动闪避",help="秒；使用 LB＋Y 主动闪避。",scale=1,step=0.05},{key="manualPerfectChiAdd",label="主动完闪追加气凝",group="主动闪避",help="秒；加在动作开始时的气凝期限上。",scale=1,step=0.1},{key="manualGuardSeconds",label="主动完闪护体",group="主动闪避",help="秒。",scale=1,step=0.05},{key="manualCostMode",label="杀气消耗模式",group="杀气费用",help="只使用所选模式的数值，之后计算饰品减耗。",scale=1,step=0.1},{key="manualCostFixed",label="固定消耗点数",group="杀气费用",help="直接填写消耗的普通杀气点数。",scale=1,step=1},{key="manualCostPercent",label="最大杀气百分比",group="杀气费用",help="填 12 表示消耗当前最大杀气槽的 12%。",scale=1,step=1},{key="manualRefund",label="成功返还（实际扣费%）",group="杀气费用",help="填写50表示返还本次实际扣费的50%。",scale=100,step=5},{key="exitPhysicalMultiplier",label="二段物理伤害倍率",group="伤害与自动防御",help="相对原生资源；0.8 表示 80%。",scale=1,step=0.1},{key="exitElementalMultiplier",label="二段元素伤害倍率",group="伤害与自动防御",help="相对原生资源；0.8 表示 80%。",scale=1,step=0.1},{key="exitAngerMultiplier",label="二段敌方杀气伤害",group="伤害与自动防御",help="相对原生资源；1.3 表示 130%。",scale=1,step=0.1},{key="autoPerfectDodge",label="自动完闪红光",group="伤害与自动防御",help="仅大招强化期间；关闭后保留手动判定。",scale=1,step=0.1},{key="autoPerfectBlock",label="自动完美格挡蓝光",group="伤害与自动防御",help="仅大招强化期间；关闭后保留手动判定。",scale=1,step=0.1},{key="rebirthVulnerabilityEnabled",label="复活后添加易伤",group="复活被动",help="独立自身 Debuff；关闭后不施加易伤。",scale=1,step=0.1},{key="rebirthVulnerabilityPercent",label="易伤增加百分比",group="复活被动",help="填写 30 表示承伤 ×1.3；1000 表示 ×11。",scale=1,step=1},{key="rebirthAllowWeaponSwitch",label="复活后禁止切换武器",group="复活被动",help="默认开启禁止；取消勾选仍保留其他复活效果和交战音乐。",scale=1,step=0.1,invert=true},{key="rebirthAwakeningEnabled",label="复活后获得血脉觉醒",group="复活被动",help="不自动附送魔气护体；正常主动 LT 保持原有规则。",scale=1,step=0.1},{key="rebirthAwakeningSeconds",label="复活血脉觉醒时间",group="复活被动",help="从复活开始计秒，不自动续期；原版复活次数恢复会提前结束。",scale=1,step=0.05},{key="rebirthMusicEnabled",label="复活后自动切换音乐",group="复活音乐",help="仅交战时切换；脱战恢复原生音乐。",scale=1,step=0.1},{key="rebirthMusicFastSwitch",label="快速强切音乐",group="复活音乐",help="重开当前战斗BGM，减少沿用原曲状态的过渡；关闭则使用原生切换。",scale=1,step=0.1},{key="rebirthMusicFadeSeconds",label="切换淡出时间",group="复活音乐",help="秒；仅快速强切旧曲时生效，0为立即停止。新曲加载与前奏另计。",scale=1,step=0.05},{key="rebirthMusicVolumePercent",label="复活音乐临时音量",group="复活音乐",help="相对当前战斗音乐；0 静音，100 原音量，超过 100 放大。",scale=1,step=1},{key="rebirthMusicTrack",label="切换的战斗音乐",group="复活音乐",help="赤黑传承：龙柱阶段；赤黑诀别：暗魔天堡之主阶段。",scale=1,step=0.1}}}

local MAX_BYTES=65536
function M.load(Config,settings,path,reader,log)
    log=log or function(s)print('['..M.id..'] MOD MENU '..s..'\n')end
    local ok,data=pcall(reader or Config.readText,path)
    if ok and data==nil then return settings end
    if not ok or type(data)~='string'or #data>MAX_BYTES then log('unreadable or too large; JSON retained');return settings end
    local lookup,seen,values={},{},{}
    for _,m in ipairs(M.fields)do lookup[m.key:lower()]=m end
    data=data:gsub('^\239\187\191','')
    for line in (data..'\n'):gmatch('(.-)\n')do
        line=line:gsub('[;#].*$','')
        local key,value=line:match('^%s*([%w_]+)%s*=%s*(.-)%s*$')
        if key then
            local m=lookup[key:lower()]
            if m then
                if seen[m.key]then log('duplicate '..m.key..'; JSON retained');return settings end
                seen[m.key]=true;values[m.key]=value
            end
        elseif line:match('%S')then log('invalid line; JSON retained');return settings end
    end
    local accepted,rejected=0,0
    for _,m in ipairs(M.fields)do
        local r,value=assert(Config.schema[m.key]),values[m.key]
        if value~=nil then
            local v
            if r[2]=='boolean'then
                local word=value:lower()
                if word=='on'or word=='true'or word=='1'or word=='yes'then v=true
                elseif word=='off'or word=='false'or word=='0'or word=='no'then v=false end
                if v~=nil and m.invert then v=not v end
            elseif r[2]=='enum'then
                for option in r[3]:gmatch('[^|]+')do if value==option then v=value end end
            elseif value:match('^[+-]?%d*%.?%d+[eE]?[+-]?%d*$')then
                local n=tonumber(value)
                if n and n==n and math.abs(n)<math.huge then
                    v=(n-(m.offset or 0))/(m.scale or 1)
                    if v<r[2]-1e-9 or v>r[3]+1e-9 then v=nil
                    else v=math.max(r[2],math.min(r[3],v))end
                end
            end
            if v~=nil then settings[m.key]=v;accepted=accepted+1
            else rejected=rejected+1;log(m.key..' invalid; JSON value retained')end
        end
    end
    log('loaded once: accepted='..accepted..' rejected='..rejected..'; save and restart the game to apply changes')
    return settings
end
return M
