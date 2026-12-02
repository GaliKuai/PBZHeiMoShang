-- Pure resource/transaction model. Native adapters must supply confirmed events.
local M={}
function M.new()
    local s={value=0,max=4,seen={},order={},serial=0,equipped=false,alive=false}
    function s:context(scope,equipped,alive)
        if scope~=self.scope or not alive then
            self.value=0;self.seen={};self.order={};self.pending=nil
        elseif not equipped and self.pending then
            -- Keep the bank across weapon switches. An unstarted cast is not
            -- a spend; refund its reservation once before dropping the token.
            self.value=math.min(4,self.value+self.pending.blackReserved);self.pending=nil
        end
        self.scope=scope;self.equipped=equipped;self.alive=alive
    end
    function s:award(e)
        if not self.equipped or not self.alive or not e.confirmed or not e.key then return false end
        local allowed=e.kind=='execution'or e.kind=='switch_perfect'
            or(e.kind=='perfect_dodge'and e.color=='red')
            or(e.kind=='perfect_deflect'and e.color=='blue')
            or(e.kind=='auto_deflect'and e.color=='blue'and e.automatic==true)
        if not allowed or self.seen[e.key]then return false end
        self.seen[e.key]=true;self.order[#self.order+1]=e.key
        if #self.order>512 then self.seen[table.remove(self.order,1)]=nil end
        local old=self.value;self.value=math.min(4,self.value+1)
        return true,self.value-old
    end
    function s:reserve(pureCount,identity)
        if not self.equipped or not self.alive then return end
        if self.pending then
            if self.pending.identity==identity then return self.pending end
            return
        end
        local route,cost,black
        if self.value==4 then route,cost,black='Exit',0,4
        elseif pureCount>=1 then route,cost,black='Main',1,0
        else return end
        self.serial=self.serial+1
        local t={id=self.serial,identity=identity,scope=self.scope,route=route,pureCost=cost,blackReserved=black}
        self.value=self.value-black;self.pending=t;return t
    end
    function s:cost(t)
        if self.pending==t and t.scope==self.scope then return t.pureCost end
    end
    function s:resolve(t,started)
        if self.pending~=t or t.scope~=self.scope then return false end
        self.pending=nil
        if not started then self.value=math.min(4,self.value+t.blackReserved);return false end
        if t.route=='Main'then self.value=4 end
        return true
    end
    return s
end
return M
