-- Native AAABB availability only. No copied actions or timeline/warp edits.
local M={}
function M.new(N)
    local s={stopped=false}
    function s:clear()self.scope=nil end
    function s:stop(why)
        self.stopped=true;self:clear()
        N.log('EXTRA stopped; prior two follow-ups remain: '..tostring(why))
    end
    function s:update(c)
        if self.stopped then return end
        if not c or not c.alive or not c.eligible then self:clear();return end
        if self.scope~=c.scope then
            self:clear()
            if N.extraAvailable(c)then
                self.scope=c.scope
                N.log('EXTRA READY: native HeiMoShang AAABB; input tag route only; original skill timelines retained')
            end
        end
    end
    function s:arm(c,source)
        return not self.stopped and c~=nil and c.alive and c.eligible and c.success
            and self.scope==c.scope and N.active(source)and N.extraAvailable(c)or false
    end
    function s:route()end -- the existing native tag ledger owns all route edits
    return s
end
return M
