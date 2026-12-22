-- Cabinets repeat until a distinct end panel. Every position must have
-- a walkable seat on the controls side, including the final cabinet.
return function(g,x,z,id)
    local dx=id==0x2b8 and -1 or 1
    local seat=id-14
    local top=z
    while g:mid(x,top-1)==id do top=top-1 end
    if g:mid(x,top)~=id or g:mid(x+dx,top)~=seat then return end
    local bottom=top+1
    while g:mid(x,bottom)==id do bottom=bottom+1 end
    if g:mid(x,bottom)~=id+8 then return end
    for j=top,bottom do
        local cabinet,chair=g:at(x,j),g:at(x+dx,j)
        if not (cabinet and cabinet.coll==7 and chair and chair.coll==0 and chair.pair==cabinet.pair
                and not cabinet.void and not chair.void
                and (chair.mid==seat or chair.mid==seat+8 or chair.mid==seat+16)) then return end
    end
    return top,bottom,dx
end
