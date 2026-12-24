-- Place the models of a battle scene. Each helper varies the turn and height
-- of a copy from its number, so that a list of positions is enough.
local _,module=...
local F=module("arenaforms")
local P={}
local hash=F.hash
local function rnd(a,b,lo,hi) return lo+(hi-lo)*hash(a,b) end
-- Forms are modelled on first use and shared by every copy.
local shapes={}
local function form(key,build,...)
    if not shapes[key] then shapes[key]=build(...) end
    return shapes[key]
end
local firs={function() return form("fir1",F.fir,1,.27,6) end,function() return form("fir2",F.fir,2,.31,6) end,
    function() return form("fir3",F.fir,5,.24,7) end}
function P.fir(put,x,z,size,i,tint)
    put(firs[i%3+1](),x,z,size,{turn=i*1.9,tall=rnd(i,8,.95,1.08),sway=.010,contact=size*.16,tint=tint})
end
-- lift raises a shrub into its pot.
function P.shrub(put,x,z,size,i,tint,lift)
    put(form("shrub"..i%2,F.shrub,i%2+3,340,.155),x,z,size,{turn=i*2.3,tall=rnd(i,5,.85,1.1),sway=.02,
        contact=not lift and size*.5 or nil,tint=tint,y=lift})
end
function P.boulder(put,x,z,size,i,tint)
    local flat=({.74,.60,.86})[i%3+1]
    put(form("boulder"..i%3,F.boulder,i%3+1,3,flat),x,z,size,{turn=i*1.37,contact=size*.52,tint=tint})
end
-- The same blue ice grows in the caves and Lorelei's room.
P.frost={1.18,1.56,1.94}
function P.icePillar(put,x,z,size,i)
    put(form("ice"..i%2,F.boulder,i%2+1,2,1.85),x,z,size,{turn=i,contact=.52*size,tint={1.40,1.85,2.14}})
end
function P.icicle(put,x,z,size,i)
    put(form("spire"..i%3,F.spire,i%3+1),x,z,size,{y=7.5,tall=-1.2,turn=i,cast=false,tint={1.95,2.80,3.00}})
end
-- Small stones all over the ground, except under the feet of both sides.
function P.pebbles(put,count,tint)
    for i=1,count do
        local z=rnd(i,24,4.6,13)
        local x=rnd(i,25,-1,1)*(z*.74+.5)
        if math.abs(x+1)+math.abs(z-4.75)>1.1 and math.abs(x-3.2)+math.abs(z-10.2)>1.1 then
            P.boulder(put,x,z,rnd(i,26,.10,.31),i,tint)
        end
    end
end
function P.tuft(put,x,z,size,i,tint)
    put(form("tuft"..i%2,F.tuft,i%2+1,15,.34,.26),x,z,size,{turn=i*2.1,sway=.05,contact=size*.13,tint=tint})
end

function P.oak(put,x,z,size,i,tint)
    put(form("oak"..i%2,F.oak,i%2+1,150),x,z,size,{turn=i*1.7,tall=rnd(i,4,.92,1.06),sway=.014,contact=size*.17,tint=tint})
end
function P.blossoms(put,count,from,to,inner)
    for i=1,count do
        local z=rnd(i,31,from,to)
        local side=i%2==0 and 1 or -1
        put(form("blossoms",F.blossoms,4),side*rnd(i,32,inner,z*.72+.8)+.4,z,rnd(i,33,1.0,1.5),{turn=i,sway=.03,contact=.12})
    end
end
function P.hills(put,key,z,seed,width,height,low,high)
    put(form(key,F.hills,seed,width,height,low,high),0,z,1)
end
function P.dispose()
    shapes={}
end
P.rnd,P.form=rnd,form
return P
