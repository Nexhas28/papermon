-- Walls and furniture for the indoor battle scenes.
local _,module=...
local F=module("arenaforms")
local tube,lathe,hash=F.tube,F.lathe,F.hash
local sin,cos,pi=math.sin,math.cos,math.pi
local R={}
local matte,bark,stone,glow=0,2,3,8
local function plain(c,k) k=k or 1;return function() return c[1]*k,c[2]*k,c[3]*k end end

-- Three walls around the floor. Light fades towards the ceiling.
function R.shell(spec)
    local s=F.new()
    local half,far=spec.half or 11.5,spec.far or 17
    local rows={{0,.92},{.9,1.16},{4.2,1.12},{7,.74},{10,.36},{16,.14}}
    local function wall(ax,az,bx,bz,shade)
        local steps=12
        for k=2,#rows do
            local low,high=rows[k-1],rows[k]
            for i=1,steps do
                local t,u=(i-1)/steps,i/steps
                local id={}
                for n,q in ipairs({{t,low},{t,high},{u,high},{u,low}}) do
                    local c=(k==2 and spec.low) or spec.wall
                    local d=q[2][2]*shade
                    id[n]=s:vertex(ax+(bx-ax)*q[1],q[2][1],az+(bz-az)*q[1],matte,c[1]*d,c[2]*d,c[3]*d)
                end
                s:quad(id[1],id[2],id[3],id[4])
            end
        end
    end
    wall(-half,far,half,far,1)
    wall(-half,1,-half,far,.80)
    wall(half,far,half,1,.90)
    local t=spec.trim
    s:box(-half,0,far-.10,half,.22,far,t[1]*.8,t[2]*.8,t[3]*.8)
    s:box(-half,.86,far-.14,half,1.02,far,t[1],t[2],t[3])
    s:box(-half,0,1,-half+.1,.22,far,t[1]*.7,t[2]*.7,t[3]*.7)
    s:box(-half,.86,1,-half+.14,1.02,far,t[1]*.85,t[2]*.85,t[3]*.85)
    s:box(half-.1,0,1,half,.22,far,t[1]*.7,t[2]*.7,t[3]*.7)
    s:box(half-.14,.86,1,half,1.02,far,t[1]*.85,t[2]*.85,t[3]*.85)
    -- Posts divide the back wall into bays.
    local bay=spec.bay or 3.4
    for i=-3,3 do
        local x=(i+.5)*bay
        if math.abs(x)<half then
            s:box(x-.14,0,far-.2,x+.14,5.2,far,t[1]*.94,t[2]*.94,t[3]*.94)
            s:box(x-.14,5.2,far-.2,x+.14,9,far,t[1]*.5,t[2]*.5,t[3]*.5)
        end
    end
    return s:smooth()
end

function R.window(pane,frame)
    local s=F.new()
    s:box(-.95,1.55,-.05,.95,3.95,0,frame[1]*.8,frame[2]*.8,frame[3]*.8)
    for j=0,1 do for i=0,1 do
        local x,y=-.83+i*.87,1.68+j*1.12
        local d=.92+.08*j
        s:box(x,y,-.07,x+.79,y+1.02,-.05,pane[1]*d,pane[2]*d,pane[3]*d,glow,false)
        -- One pale streak across each pane.
        local a=s:vertex(x+.12,y+.10,-.075,glow,1,1,1)
        local b=s:vertex(x+.48,y+.92,-.075,glow,1,1,1)
        local c=s:vertex(x+.62,y+.92,-.075,glow,1,1,1)
        local e=s:vertex(x+.26,y+.10,-.075,glow,1,1,1)
        s:quad(a,b,c,e)
    end end
    s:box(-1.08,1.38,-.24,1.08,1.52,0,frame[1],frame[2],frame[3])
    return s:smooth()
end

function R.column(c)
    local s=F.new()
    s:box(-.46,0,-.46,.46,.24,.46,c[1]*.86,c[2]*.86,c[3]*.86)
    lathe(s,0,0,{{.40,.24},{.42,.34},{.33,.44},{.31,1},{.29,4.6},{.29,8}},16,matte,plain(c))
    for i=0,7 do
        local a=i*pi/4
        local x,z=sin(a)*.30,cos(a)*.30
        s:box(x-.03,.46,z-.03,x+.03,8,z+.03,c[1]*.84,c[2]*.84,c[3]*.84)
    end
    return s:smooth()
end

-- A banner with a plain diamond, in the colour of the hall.
function R.banner(c)
    local s=F.new()
    s:box(-.72,3.95,-.12,.72,4.05,-.02,.56,.46,.32)
    local function cloth(x,X,y,Y,z,k,m)
        local prev
        for i=0,8 do
            local t=i/8
            local u=x+(X-x)*t
            local d=k*(.92+.10*sin(t*pi*4))
            local a=s:vertex(u,y,z+.03*sin(t*pi*4),matte,m[1]*d,m[2]*d,m[3]*d)
            local b=s:vertex(u,Y,z,matte,m[1]*d,m[2]*d,m[3]*d)
            if prev then s:quad(prev[1],prev[2],b,a) end
            prev={a,b}
        end
    end
    cloth(-.62,.62,1.6,3.98,-.08,1,c)
    cloth(-.62,.62,1.6,1.74,-.115,1,{.93,.88,.74})
    cloth(-.62,.62,3.72,3.84,-.115,1,{.93,.88,.74})
    for i,q in ipairs({{.42,{.93,.88,.74}},{.29,c},{.15,{.93,.88,.74}}}) do
        local z=-.13-.012*i
        local id={}
        for n=0,3 do id[n+1]=s:vertex(-sin(n*pi/2)*q[1]*.8,2.78-cos(n*pi/2)*q[1],z,matte,unpack(q[2])) end
        s:quad(id[1],id[2],id[3],id[4])
    end
    return s:smooth()
end

-- A plinth with a glowing orb, at the sides of a gym's court.
function R.beacon(c)
    local s=F.new()
    s:box(-.42,0,-.42,.42,.16,.42,.52,.52,.56)
    s:box(-.33,.16,-.33,.33,.86,.33,.66,.66,.70)
    s:box(-.40,.86,-.40,.40,.98,.40,.52,.52,.56)
    s:box(-.20,.34,-.35,.20,.68,-.33,c[1],c[2],c[3])
    lathe(s,0,0,{{.12,.98},{.10,1.06},{.22,1.14},{.24,1.18}},14,matte,plain({.76,.70,.52}))
    local prev
    for i=0,8 do
        local e=(i/8-.5)*pi
        local loop={}
        for j=0,15 do
            local a=j*pi/8
            local x,y,z=cos(e)*sin(a),sin(e),cos(e)*cos(a)
            local d=.80+.32*math.max(0,-.45*x+.7*y-.5*z)
            loop[j]=s:vertex(x*.27,1.40+y*.27,z*.27,glow,c[1]*d+.12,c[2]*d+.12,c[3]*d+.12)
        end
        if prev then for j=0,15 do s:quad(prev[j],prev[(j+1)%16],loop[(j+1)%16],loop[j]) end end
        prev=loop
    end
    return s:smooth()
end

-- Rows of benches along the back wall.
function R.stand(width,c)
    local s=F.new()
    for i=0,2 do
        local z,y=i*.62,.42+i*.40
        s:box(-width/2,0,z,width/2,y-.08,z+.62,.50,.50,.55)
        s:box(-width/2,y-.08,z-.04,width/2,y,z+.46,c[1],c[2],c[3])
    end
    return s:smooth()
end

function R.shelf(seed)
    local s=F.new()
    s:box(-.85,0,0,.85,2.3,.42,.42,.28,.19,bark)
    for k=0,3 do
        local y=.12+k*.54
        s:box(-.78,y,-.012,.78,y+.46,-.004,.20,.13,.10,matte,false)
        local x=-.75
        local i=0
        while x<.66 do
            i=i+1
            local w,h=.06+.07*hash(i+k*20,seed),.28+.14*hash(i+k*20,seed+1)
            local c=({{.66,.26,.24},{.25,.42,.62},{.34,.54,.34},{.80,.64,.32},{.52,.36,.58},
                {.85,.80,.70}})[1+math.floor(hash(i+k*20,seed+2)*5.99)]
            if hash(i+k*20,seed+3)>.12 then s:box(x,y,-.09,x+w-.012,y+h,-.02,c[1],c[2],c[3],matte) end
            x=x+w
        end
        s:box(-.85,y-.06,-.12,.85,y,.02,.52,.36,.24,bark)
    end
    s:box(-.90,2.24,-.14,.90,2.36,.44,.54,.37,.25,bark)
    return s:smooth()
end

function R.pot(c)
    local s=F.new()
    lathe(s,0,0,{{.24,0},{.27,.04},{.33,.42},{.37,.44},{.37,.54},{.31,.54},{.30,.47},{.001,.47}},14,matte,
        function(_,i) if i>6 then return .30,.22,.16 end return c[1],c[2],c[3] end)
    return s:smooth()
end

function R.table()
    local s=F.new()
    s:box(-.95,.72,-.5,.95,.82,.5,.62,.43,.28,bark)
    for x=-1,1,2 do for z=-1,1,2 do s:box(x*.84-.05,0,z*.40-.05,x*.84+.05,.72,z*.40+.05,.48,.33,.22,bark) end end
    lathe(s,-.45,0,{{.12,.82},{.14,.90},{.09,1.02},{.11,1.10},{.10,1.10}},12,matte,plain({.36,.56,.68}))
    s:box(.12,.82,-.24,.58,.88,.12,.70,.28,.26)
    s:box(.16,.88,-.20,.54,.93,.10,.30,.46,.62)
    return s:smooth()
end

function R.crate()
    local s=F.new()
    s:box(-.5,.02,-.5,.5,1,.5,.60,.44,.28)
    for _,q in ipairs({{-.53,0,-.53,-.41,1.02,-.41},{.41,0,-.53,.53,1.02,-.41},{-.53,0,-.53,.53,.12,-.45},{-.53,.90,-.53,.53,1.02,-.45},
        {.45,0,-.53,.53,.12,.53},{.45,.90,-.53,.53,1.02,.53},{-.53,.90,-.53,-.45,1.02,.53},{-.53,0,-.53,-.45,.12,.53}}) do
        s:box(q[1],q[2],q[3],q[4],q[5],q[6],.72,.54,.35)
    end
    return s:smooth()
end

function R.barrel(c)
    local s=F.new()
    lathe(s,0,0,{{.33,0},{.35,.02},{.35,.30},{.37,.31},{.37,.35},{.35,.36},{.35,.70},{.37,.71},{.37,.75},{.35,.76},{.35,1.02},
        {.31,1.05},{.001,1.04}},
        16,matte,function(_,i) local d=(i==3 or i==4 or i==8 or i==9) and .72 or 1;return c[1]*d,c[2]*d,c[3]*d end)
    return s:smooth()
end

-- A desk with a computer. The screen lights itself.
function R.desk(seed)
    local s=F.new()
    s:box(-.90,.70,-.42,.90,.78,.42,.86,.87,.90)
    s:box(-.86,0,-.36,-.44,.70,.36,.56,.60,.68)
    for k=0,2 do s:box(-.82,.08+k*.21,-.38,-.48,.26+k*.21,-.36,.66,.70,.78) end
    s:box(.78,0,-.36,.86,.70,.36,.56,.60,.68)
    s:box(-.44,.30,.28,.78,.70,.32,.50,.54,.62)
    s:box(-.06,.78,.06,.10,.92,.16,.34,.36,.42)
    s:box(-.34,.90,.02,.38,1.38,.10,.30,.32,.38)
    s:box(-.30,.94,.005,.34,1.34,.02,.20,.34,.52,glow,false)
    for j=0,3 do
        s:box(-.26,1.26-j*.09,.0,-.26+.18+.34*hash(j,seed),1.30-j*.09,.005,.62,.88,.98,glow,false)
    end
    s:box(-.24,.78,-.30,.26,.81,-.12,.30,.32,.38)
    s:box(.50,.78,-.22,.76,.84+.10*hash(3,seed),.10,.94,.93,.88)
    return s:smooth()
end

-- A cabinet of instruments. The lamps and the screen light themselves.
function R.machine(seed,c)
    local s=F.new()
    s:box(-.75,0,0,.75,2.25,.7,.58,.60,.66)
    s:box(-.80,0,-.05,.80,.16,.72,.36,.37,.42)
    s:box(-.80,2.2,-.05,.80,2.32,.72,.44,.45,.51)
    s:box(-.62,1.28,-.04,.30,2.02,0,.24,.25,.30)
    s:box(-.56,1.34,-.05,.24,1.96,-.04,c[1]*.42,c[2]*.42,c[3]*.42,glow,false)
    local x=-.52
    while x<.18 do
        local h=.08+.40*hash(x*10,seed)
        s:box(x,1.40,-.058,x+.07,1.40+h,-.05,c[1],c[2],c[3],glow,false)
        x=x+.11
    end
    for j=0,3 do for i=0,2 do
        local on=hash(i+j*3,seed+5)
        local q=on>.6 and {.98,.44,.34} or on>.3 and {.45,.92,.55} or {.98,.84,.40}
        s:box(.40+i*.11,1.40+j*.15,-.03,.46+i*.11,1.46+j*.15,-.005,q[1],q[2],q[3],glow,false)
    end end
    for i=0,4 do s:box(-.58,.34+i*.14,-.03,.58,.40+i*.14,0,.34,.35,.41) end
    s:box(-.70,1.10,-.20,.70,1.18,0,.44,.45,.51)
    return s:smooth()
end
function R.pipe(length,c)
    local s=F.new()
    tube(s,{{-length/2,0,0,.13},{length/2,0,0,.13}},10,matte,plain(c))
    for x=-length/2,length/2,1.7 do tube(s,{{x-.08,0,0,.18},{x+.08,0,0,.18}},10,matte,plain(c,.78)) end
    return s:smooth()
end

function R.grave(seed)
    local s=F.new()
    local w=.34
    s:box(-.46,0,-.24,.46,.15,.24,.55,.54,.60,stone)
    local outline={{-w,.15}}
    for i=0,8 do
        local a=pi-i*pi/8
        outline[#outline+1]={cos(a)*w,.78+sin(a)*w*.9}
    end
    outline[#outline+1]={w,.15}
    local front,back={},{}
    for i,q in ipairs(outline) do
        local d=.9+.1*hash(i,seed)
        front[i]=s:vertex(q[1],q[2],-.11,stone,.66*d,.65*d,.71*d)
        back[i]=s:vertex(q[1],q[2],.11,stone,.52*d,.51*d,.58*d)
    end
    for i=2,#outline-1 do s:tri(front[1],front[i],front[i+1]) end
    for i=2,#outline do s:quad(front[i],front[i-1],back[i-1],back[i]) end
    s:box(-.20,.74,-.122,.20,.79,-.11,.36,.35,.42)
    s:box(-.20,.62,-.122,.12,.67,-.11,.36,.35,.42)
    return s:smooth()
end
function R.candles(seed)
    local s=F.new()
    for i=1,4 do
        local a=i*1.7+seed
        local x,z,h=sin(a)*.17,cos(a)*.12,.14+.20*hash(i,seed)
        lathe(s,x,z,{{.052,0},{.050,h},{.001,h-.01}},8,matte,plain({.90,.86,.74}))
        lathe(s,x,z,{{.001,h+.01},{.030,h+.05},{.022,h+.10},{.001,h+.17}},6,glow,function(_,k) return 1,.98-.16*k,.70-.15*k end)
    end
    return s:smooth()
end

-- A shallow basin beside the court, filled with water or something hotter.
function R.basin(width,depth,c,kind)
    local s=F.new()
    local x,z=width/2,depth/2
    local a,b=s:vertex(-x,.10,-z,kind,c[1],c[2],c[3]),s:vertex(-x,.10,z,kind,c[1],c[2],c[3])
    local d,e=s:vertex(x,.10,z,kind,c[1],c[2],c[3]),s:vertex(x,.10,-z,kind,c[1],c[2],c[3])
    s:quad(a,b,d,e)
    for _,q in ipairs({{-x-.2,-z-.2,x+.2,-z},{-x-.2,z,x+.2,z+.2},{-x-.2,-z,-x,z},{x,-z,x+.2,z}}) do
        s:box(q[1],0,q[2],q[3],.22,q[4],.74,.74,.78)
    end
    return s:smooth()
end
return R
