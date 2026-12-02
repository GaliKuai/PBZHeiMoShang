-- Native buff-bar slot; full-size bright Image revealed by a clipped viewport.
local M={}
local dir=debug.getinfo(1,'S').source:sub(2):match('^(.*[/\\])')
local balance=dofile(dir..'balance_plan.lua')
function M.new(N,file)
    local s={nextSearch=0,serial=0}
    local white={R=1,G=1,B=1,A=1};local gold={R=1,G=0.80,B=0.35,A=1}
    local function ref(o)return {object=o,address=o:GetAddress(),path=N.path(o)}end
    local function resolve(r)
        if r and N.valid(r.object)and r.object:GetAddress()==r.address and N.path(r.object)==r.path then return r.object end
    end
    local function make(kind,outer,name)
        local o=StaticConstructObject(assert(N.find('/Script/UMG.'..kind)),outer,FName(name),EObjectFlags.RF_Transient)
        assert(N.valid(o),'black shachi widget construction failed: '..kind);return o
    end
    function s:hide()local o=resolve(self.widget);if o then o:SetVisibility(1)end end
    function s:detach()
        local o=resolve(self.widget);if o then o:RemoveFromParent()end
        self.widget=nil;self.parent=nil;self.fill=nil;self.ring=nil;self.number=nil;self.icon=nil;self.scope=nil;self.last=nil
        self.clip=nil;self.clipSlot=nil;self.imageSlot=nil
    end
    function s:ensure(c)
        local widget=resolve(self.widget);local parent=resolve(self.parent)
        if self.scope==c.scope and widget and parent then
            local actual=widget:GetParent();if N.valid(actual)and actual:GetAddress()==parent:GetAddress()then return true end
        end
        if self.scope and self.scope~=c.scope then self:detach();self.nextSearch=0 end
        if c.now<self.nextSearch then return false end;self.nextSearch=c.now+1
        local root
        for _,bar in ipairs(FindAllOf('W_BuffBar_C')or{})do
            if N.valid(bar)and N.valid(bar.WidgetTree)then local pc=bar:GetOwningPlayer()
                if N.valid(pc)and pc:GetAddress()==c.pc:GetAddress()then root=bar.WidgetTree.RootWidget;break end
            end
        end
        if not N.valid(root)then return false end
        assert(N.class(root)=='HorizontalBox','black shachi native bar shape changed')
        self:detach();self.serial=self.serial+1;local name='PBZHeiMoShang_BlackShachi_'..self.serial
        local texture=resolve(self.texture)
        if not texture then
            texture=assert(N.find('/Script/Engine.Default__KismetRenderingLibrary')):ImportFileAsTexture2D(c.pawn,file)
            assert(N.valid(texture),'black shachi PNG import failed');self.texture=ref(texture)
        end
        local lib=assert(N.find('/Script/UMG.Default__WidgetBlueprintLibrary'))
        local wrapper=lib:Create(c.pc,assert(N.find('/Script/UMG.UserWidget')),c.pc);assert(N.valid(wrapper))
        self.widget=ref(wrapper)
        local tree=make('WidgetTree',wrapper,name..'_Tree');wrapper.WidgetTree=tree
        -- Fixed geometry matches the native icon's measured 57x57 brush.
        local bounds=make('SizeBox',tree,name..'_Bounds');tree.RootWidget=bounds
        bounds:SetWidthOverride(57);bounds:SetHeightOverride(57)
        local overlay=make('Overlay',tree,name..'_Overlay');bounds:AddChild(overlay)
        local icon=lib:Create(c.pc,assert(N.find('/Game/PBZContent/UI/FrontEnd/W_BuffIcon.W_BuffIcon_C')),c.pc)
        assert(N.valid(icon)and N.valid(icon.Icon)and N.valid(icon.Circle),'black shachi native icon binding failed')
        icon.Icon:SetBrushFromTexture(texture,false);icon.Icon:SetColorAndOpacity({R=0.32,G=0.32,B=0.32,A=0.55})
        icon.TypeSwitcher:SetActiveWidgetIndex(1)
        icon.Circle:SetBrushFromMaterial(assert(N.find('/Game/PBZContent/VFX/SceneFX/UI/BattleSystem/Assets/MI_UI_CdBar_Debuff_001.MI_UI_CdBar_Debuff_001')))
        local ring=icon.Circle:GetDynamicMaterial();assert(N.valid(ring))
        ring:SetVectorParameterValue(FName('Color_FG'),white);ring:SetScalarParameterValue(FName('CD_Ratio'),1)
        local base=overlay:AddChildToOverlay(icon);base:SetHorizontalAlignment(0);base:SetVerticalAlignment(0)
        -- A ProgressBar has a separate Slate style/layout path. Use the same
        -- Image API as the proven native glyph, preserving its full geometry.
        local canvas=make('CanvasPanel',tree,name..'_FillCanvas')
        local fs=overlay:AddChildToOverlay(canvas);fs:SetHorizontalAlignment(0);fs:SetVerticalAlignment(0)
        local clip=make('CanvasPanel',tree,name..'_Clip');clip.Clipping=1 -- ClipToBounds
        local clipSlot=canvas:AddChildToCanvas(clip)
        clipSlot:SetPosition({X=0,Y=57});clipSlot:SetSize({X=57,Y=0})
        local fill=make('Image',tree,name..'_Fill');fill:SetBrushFromTexture(texture,false);fill:SetColorAndOpacity(white)
        local imageSlot=clip:AddChildToCanvas(fill)
        imageSlot:SetPosition({X=0,Y=-57});imageSlot:SetSize({X=57,Y=57})
        local number=make('TextBlock',overlay,name..'_Count');number.Font.Size=11
        number:SetShadowColorAndOpacity({R=0,G=0,B=0,A=1});number:SetShadowOffset({X=1,Y=1})
        local ns=overlay:AddChildToOverlay(number);ns:SetHorizontalAlignment(2);ns:SetVerticalAlignment(3);ns:SetPadding({Left=0,Top=0,Right=0,Bottom=0})
        wrapper:SetToolTipText(FText(string.format('黑魔杀气\n处决、红光完闪、正常切刀完闪和蓝光完美格挡各获得1颗。\nLB＋Y主动完闪不增加黑魔杀气，成功返还其普通杀气费用的%g%%。\n满4颗后按LT消耗4颗释放魔浪滔天，不消耗精纯杀气。\n切换武器保留数量；死亡和换图时清空。',balance.manualRefund*100)))
        for _,o in ipairs({wrapper,bounds,overlay,icon,canvas,clip,fill,number})do o:SetVisibility(4)end
        local slot=root:AddChildToHorizontalBox(wrapper);slot:SetVerticalAlignment(2);slot:SetPadding({Left=5,Top=0,Right=0,Bottom=0})
        self.parent=ref(root);self.fill=ref(fill);self.ring=ref(ring);self.number=ref(number);self.icon=ref(icon);self.scope=c.scope
        self.clip=ref(clip);self.clipSlot=ref(clipSlot);self.imageSlot=ref(imageSlot)
        N.log('BLACK SHACHI HUD ready: native Image + clipped 57px reveal + quarter ring; 0..4')
        return true
    end
    function s:update(c,value)
        if not c or not c.alive or not c.eligible then self:hide();return end
        if not self:ensure(c)then return end
        local widget,fill,ring,number=resolve(self.widget),resolve(self.fill),resolve(self.ring),resolve(self.number)
        local clip,clipSlot,imageSlot=resolve(self.clip),resolve(self.clipSlot),resolve(self.imageSlot)
        if not widget or not fill or not ring or not number or not clip or not clipSlot or not imageSlot then return end
        assert(value>=0 and value<=4 and value%1==0,'invalid black shachi HUD count')
        widget:SetVisibility(4)
        if self.last==value then return end;self.last=value
        local color=value==4 and gold or white
        local height=57*value/4;local top=57-height
        clipSlot:SetPosition({X=0,Y=top});clipSlot:SetSize({X=57,Y=height})
        imageSlot:SetPosition({X=0,Y=-top});fill:SetColorAndOpacity(color)
        clip:SetVisibility(value==0 and 1 or 4)
        ring:SetScalarParameterValue(FName('CD_Ratio'),1-value/4);ring:SetVectorParameterValue(FName('Color_FG'),color)
        number:SetColorAndOpacity({SpecifiedColor=color,ColorUseRule=0});number:SetText(FText(value..'/4'))
        N.log('BLACK SHACHI HUD '..value..'/4'..(value==4 and ' READY 魔浪滔天'or'')..' glyphHeight='..height..'/57')
    end
    return s
end
return M
