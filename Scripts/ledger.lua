-- Only AbilityTags and ActivationBlockedTags are owned here; never GAS owned tags.
local M={}
local function same(a,b)
    if #a~=#b then return false end
    local t={};for _,v in ipairs(a)do t[v]=true end
    for _,v in ipairs(b)do if not t[v]then return false end end
    return true
end
function M.new(N)
    local s={rows={},inheritance={}}
    function s:write(o,prop,names,expected)
        assert(prop=='AbilityTags'or prop=='ActivationBlockedTags','out of scope')
        local key=o:GetAddress()..':'..prop;local r=self.rows[key];local current=N.read(o,prop)
        if not r then
            local original=current
            if not same(current.tags,expected)then
                -- New GAS instances can copy an already-edited CDO. Accept only
                -- values this VM actually wrote to this class's CDO, with the
                -- same baseline. Never whitelist arbitrary external tags.
                original=nil
                for _,known in ipairs(self.inheritance[N.class(o)..':'..prop]or{})do
                    if same(known.new,current.tags)and same(known.old.tags,expected)then original=known.old;break end
                end
                assert(original,'external configuration conflict: '..N.class(o)..'.'..prop)
                N.log('adopted own CDO-inherited edit: '..N.class(o)..'.'..prop)
            end
            r={ref=N.ref(o),prop=prop,old=original,new=current.tags};self.rows[key]=r
        end
        assert(same(current.tags,r.new),'external edit detected: '..N.class(o)..'.'..prop)
        if same(current.tags,names)then return end
        -- Record the intended write before marshalling so partial failure remains recoverable.
        r.partial=true;r.pending=names;N.write(o,prop,names);assert(same(N.read(o,prop).tags,names),'tag readback failed')
        r.new=names;r.partial=false;r.pending=nil
        if N.path and (N.path(o)or''):find('Default__',1,true)then
            local historyKey=N.class(o)..':'..prop;local known=self.inheritance[historyKey]or{}
            self.inheritance[historyKey]=known
            local found=false;for _,v in ipairs(known)do if same(v.new,names)and same(v.old.tags,r.old.tags)then found=true;break end end
            if not found then local copy={};for i,v in ipairs(names)do copy[i]=v end;known[#known+1]={new=copy,old=r.old}end
        end
    end
    function s:restore()
        local failures={}
        for k,r in pairs(self.rows)do
            local ok,err=pcall(function()
                local o=N.resolve(r.ref)
                if o then
                    local current=N.read(o,r.prop)
                    local partialMatch=r.partial and #current.tags<=#r.pending
                    if partialMatch then
                        for i,name in ipairs(current.tags)do if name~=r.pending[i]then partialMatch=false;break end end
                    end
                    if same(current.tags,r.new)or partialMatch then
                        N.write(o,r.prop,r.old.tags,r.old.parents)
                        assert(same(N.read(o,r.prop).tags,r.old.tags),'restore readback failed')
                    elseif not same(current.tags,r.old.tags)then
                        N.log('restore preserved external edit: '..N.class(o)..'.'..r.prop)
                    end
                end
                self.rows[k]=nil
            end)
            if not ok then failures[#failures+1]=tostring(err) end
        end
        assert(#failures==0,table.concat(failures,' | '))
    end
    function s:prune()
        for k,r in pairs(self.rows)do if not N.resolve(r.ref)then self.rows[k]=nil end end
    end
    return s
end
return M
