-- An owned widget in the REAL W_BuffBar root, outside the game's entry pool.
-- Reuses W_BuffIcon, its backgrounds and countdown shader; only the glyph is new.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local balance=dofile(dir..'balance_plan.lua')
function M.new(N,iconFile)
    local s={remaining=0,total=balance.switchGuardSeconds,nextSearch=0,serial=0}
    local white={R=1,G=1,B=1,A=1}
    local function ref(o)return {object=o,address=o:GetAddress(),path=N.path(o)}end
    local function resolve(r)
        if r and N.valid(r.object)and r.object:GetAddress()==r.address and N.path(r.object)==r.path then return r.object end
    end
    local function construct(kind,outer,name)
        local o=StaticConstructObject(assert(N.find('/Script/UMG.'..kind)),outer,FName(name),EObjectFlags.RF_Transient)
        assert(N.valid(o),'Moqi status widget construction failed: '..kind);return o
    end
    function s:hide()
        self.remaining=0;local widget=resolve(self.widget)
        if widget then widget:SetVisibility(1)end -- Collapsed: leaves no empty slot.
        if self.shown then N.log('Moqi Guard HUD hidden');self.shown=false end
    end
    function s:detach()
        local widget=resolve(self.widget);if widget then widget:RemoveFromParent()end
        self.widget=nil;self.icon=nil;self.ring=nil;self.timer=nil;self.root=nil;self.scope=nil;self.nextSearch=0;self.lastText=nil;self.shown=false
    end
    function s:ensure(c)
        if not c then return false end
        local widget=resolve(self.widget);local root=resolve(self.root)
        if widget and root and self.scope==c.scope then
            local parent=widget:GetParent()
            if N.valid(parent)and parent:GetAddress()==root:GetAddress()then return true end
        end
        if self.scope and self.scope~=c.scope then self:detach()end
        if c.now<self.nextSearch then return false end
        self.nextSearch=c.now+1
        local bar
        for _,o in ipairs(FindAllOf('W_BuffBar_C')or{})do
            if N.valid(o)and N.valid(o.WidgetTree)then
                local pc=o:GetOwningPlayer()
                if N.valid(pc)and pc:GetAddress()==c.pc:GetAddress()then bar=o;break end
            end
        end
        if not bar then return false end
        local parent=bar.WidgetTree.RootWidget
        assert(N.valid(parent)and N.class(parent)=='HorizontalBox','native buff bar root changed')
        self:detach();self.serial=self.serial+1
        local suffix='PBZHeiMoShang_Moqi_'..self.serial
        local texture=resolve(self.texture)
        if not texture then
            texture=assert(N.find('/Script/Engine.Default__KismetRenderingLibrary')):ImportFileAsTexture2D(c.pawn,iconFile)
            assert(N.valid(texture),'Moqi icon PNG import failed');self.texture=ref(texture)
        end
        local library=assert(N.find('/Script/UMG.Default__WidgetBlueprintLibrary'))
        local wrapper=library:Create(c.pc,assert(N.find('/Script/UMG.UserWidget')),c.pc)
        assert(N.valid(wrapper),'Moqi status wrapper creation failed')
        -- Keep a reference before later operations so partial creation can be cleaned.
        self.widget=ref(wrapper)
        local tree=construct('WidgetTree',wrapper,suffix..'_Tree');wrapper.WidgetTree=tree
        local overlay=construct('Overlay',tree,suffix..'_Overlay');tree.RootWidget=overlay
        local icon=library:Create(c.pc,assert(N.find('/Game/PBZContent/UI/FrontEnd/W_BuffIcon.W_BuffIcon_C')),c.pc)
        assert(N.valid(icon)and N.valid(icon.Icon)and N.valid(icon.Circle),'native buff icon binding failed')
        overlay:AddChildToOverlay(icon)
        icon.Icon:SetBrushFromTexture(texture,false)
        icon.Icon:SetColorAndOpacity(white)
        icon.TypeSwitcher:SetActiveWidgetIndex(1) -- Native countdown background.
        icon.Circle:SetBrushFromMaterial(assert(N.find('/Game/PBZContent/VFX/SceneFX/UI/BattleSystem/Assets/MI_UI_CdBar_Debuff_001.MI_UI_CdBar_Debuff_001')))
        icon.Circle:SetVisibility(4)
        local ring=icon.Circle:GetDynamicMaterial();assert(N.valid(ring),'native countdown material missing')
        ring:SetVectorParameterValue(FName('Color_FG'),white)
        ring:SetScalarParameterValue(FName('CD_Ratio'),0)
        local armorText=balance.guardSuperArmorEnabled and '，并获得霸体' or ''
        icon:SetToolTipText(FText(string.format('魔气护体\n受到的物理、元素生命伤害降低%g%%%s。\n正常切刀完闪%g秒；LB＋Y主动完闪%g秒。\n主动LT觉醒获得限时保护；复活持续觉醒不附送护体。追加连招不续时。',
            (1-balance.guardDamageMultiplier)*100,armorText,balance.switchGuardSeconds,balance.manualGuardSeconds)))
        local timer=construct('TextBlock',overlay,suffix..'_Time')
        timer.Font.Size=12;timer:SetColorAndOpacity({SpecifiedColor=white,ColorUseRule=0})
        timer:SetShadowColorAndOpacity({R=0,G=0,B=0,A=1});timer:SetShadowOffset({X=1,Y=1})
        local ts=overlay:AddChildToOverlay(timer);ts:SetHorizontalAlignment(2);ts:SetVerticalAlignment(2)
        ts:SetPadding({Left=0,Top=0,Right=3,Bottom=2})
        for _,o in ipairs({wrapper,overlay,icon,timer})do o:SetVisibility(4)end
        local slot=parent:AddChildToHorizontalBox(wrapper)
        slot:SetVerticalAlignment(1);slot:SetPadding({Left=5,Top=0,Right=0,Bottom=0})
        self.root=ref(parent);self.icon=ref(icon);self.ring=ref(ring);self.timer=ref(timer);self.scope=c.scope
        self:hide()
        N.log('Moqi Guard HUD ready: native W_BuffBar / W_BuffIcon / CD_Ratio; own PNG')
        return true
    end
    function s:update(c,remaining,total)
        if not c or remaining<=0 then self:hide();return end
        if not self:ensure(c)then return end
        local widget=resolve(self.widget);local ring=resolve(self.ring);local timer=resolve(self.timer)
        if not widget or not ring or not timer then return end
        self.remaining=remaining;self.total=total
        widget:SetVisibility(4)
        if not self.shown then self.shown=true;N.log('Moqi Guard HUD visible: 魔气护体 / '..string.format('%.3fs',remaining))end
        ring:SetScalarParameterValue(FName('CD_Ratio'),math.max(0,math.min(1,1-remaining/total)))
        local text=string.format('%.1f',math.max(0,remaining))
        if self.lastText~=text then timer:SetText(FText(text));self.lastText=text end
    end
    return s
end
return M
