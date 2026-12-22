-- These tests use equality across the stem, rim and rings of the pot.
-- Requiring a separate match for the leaf crown rejects partial stamps.
return function(g,pair,mid)
    local function px(x,y) return g:pixel(pair,mid,x,y) end
    if not px(6,12) then return false end
    local part
    local line,clay,lip,bark=px(6,12),px(7,11),px(7,10),px(7,9)
    if line==px(8,12) and line==px(5,11) and line==px(7,14) and line==px(7,8)
        and clay==px(9,11) and clay==px(7,13) and lip==px(4,7) and lip==px(8,10)
        and bark==px(8,9) and bark==px(6,9)
        and line~=clay and line~=lip and line~=bark and clay~=lip and clay~=bark and lip~=bark then
        part="pot"
    else
        local light,leaf,stem=px(7,6),px(7,4),px(7,10)
        part=light~=leaf and leaf~=stem and stem~=light and light==px(8,7) and light==px(3,9)
            and light==px(4,10) and light==px(2,11) and leaf==px(8,4) and leaf==px(3,8)
            and leaf==px(7,9) and stem==px(8,11) and stem==px(3,13) and "crown" or false
        if not part then
            local a,b,c=px(8,9),px(6,10),px(2,9)
            part=a~=b and b~=c and c~=a and a==px(9,6) and a==px(1,12) and a==px(3,15)
                and a==px(11,11) and b==px(5,13) and b==px(9,13)
                and c==px(1,7) and c==px(11,6) and c==px(11,12) and "frond" or false
        end
    end
    return part
end
