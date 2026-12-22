-- Cerulean shop wall. Points follow the centres of the metal tubes in
-- the lower wallpaper tile. Keep round sections in world space and lift
-- their centres to account for the distance out from the wall.
local _,module=...
local G,Mesh=module("geometry"),module("mesh")
local D=module("geodata")
local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
local ink=0x52526a
local function tube(path,sleeve)
    for _,v in ipairs(path) do v[2]=(16-v[2]+depth*v[3])/rise end
    local shape=G.sweep(path,8)
    -- Shade the long facets facing the room. Keep the end cuts and
    -- outside edges dark, including the collars around the two grips.
    for i,group in ipairs(shape.groups) do
        if group=="body" then
            local a,b,c=unpack(shape.indices,3*i-2,3*i)
            local u,v,w=shape.vertices[a],shape.vertices[b],shape.vertices[c]
            local n=D.unit(D.cross(D.sub(v,u),D.sub(w,u)))
            if sleeve and math.abs(n[1])>.5 then
                shape.groups[i]="endcap"
            elseif n[3]*rise+n[2]*depth>.65 then
                shape.groups[i]=n[2]>.5 and "light" or "face"
            elseif n[3]<-.8 then
                shape.groups[i]="face"
            end
        end
    end
    return shape
end

local steel={body=ink,light=0xffffff,face=0xcdcdcd}
local stay={body=ink,light=0xcdcdcd,face=0xacac8b}
local chrome={body=ink,light=0xeeeede,face=0xd5ded5}
local grip={body=ink,light=0xeeeede,face=0xcdcdcd}
local frame={
    {tube({{1,11.56,1.52,.8},{1.13,11.25,1.52,1.16},{3.59,5.25,1.52,1.24},{3.86,4.48,1.52,.88}}),steel},
    {tube({{3.1,7.44,1.52,1.11},{9.24,7.44,1.52,1.11},{9.99,7.74,1.52,1.06},
        {13.02,11.06,1.52,.94},{13.29,11.4,1.52,.66}}),stay}
}
local handlebar={
    {tube({{4.42,3.55,1.61,.94},{5.23,3.9,1.48,.96},{6.41,5.65,1.33,1.1},
        {9.59,5.65,1.33,1.1},{10.77,3.9,1.48,.96},{11.58,3.55,1.61,.94}}),chrome}
}
for _,side in ipairs({-1,1}) do
    local function point(x,r) return {8+x*side,3.54,1.65,r} end
    handlebar[#handlebar+1]={tube({point(2.84,.99),point(3.21,1.36),point(6.48,1.36),point(7,.76)},true),grip}
end

-- Short pins sit behind the crossbar and the two grip sleeves.
local pin=G.lathe({{0,0},{.37,0},{.37,1.02},{0,1.02}},8)
local mounts={
    shop_frame={frame,7.44,1.52,4.6,8.35},
    shop_handlebar={handlebar,3.54,1.65,3.2,12.8}
}
return function(p,key)
    local parts,row,d,left,right=unpack(mounts[key])
    for _,piece in ipairs(parts) do p:shape(piece[1],piece[2]) end
    for _,x in ipairs({left,right}) do
        p:shape(pin,ink,{x,(16-row+depth*d)/rise-.55,0,pitch=math.pi/2})
    end
end
