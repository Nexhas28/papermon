-- Both the palm and the clipped topiary use this twelve-sided pot.
-- The taller version raises the lip one source row, leaving the foot
-- and ground contact unchanged. All materials stay local to the plant.
return function(g,rise,ochre,stripe)
    local ink=g.pixel(5,30)
    -- The pot has a wide rolled rim, a narrow foot and a recessed centre.
    local function oval(y,r,d,flat)
        local ring={}
        local function pt(x,z)
            ring[#ring+1]=g:point(8+x*r,y,3.2+z*d)
        end
        pt(-.53,1);pt(.53,1);pt(.81,.68);pt(1,.28)
        local a,b=flat and .7 or .53,flat and .92 or .81
        pt(1,-.28);pt(b,-.68);pt(a,-1);pt(-a,-1)
        pt(-b,-.68);pt(-1,-.28);pt(-1,.28);pt(-.81,.68)
        return ring
    end
    local soil,hole=oval(5.1+rise,3.46,1.77),oval(5.8+rise,3.95,2)
    local lip,band=oval(5.8+rise,6,3),oval(4.5+rise,5.94,3)
    local waist,foot=oval(3.55+rise,4.87,2.87),oval(1.12,4.86,3,true)
    local toe,base=oval(.82,4.35,3.07,true),oval(0,3.46,3.14,true)
    local l,r={2,21-rise,4,4},{10,21-rise,4,4}
    local lt,rt={3,20-rise,3,7},{10,20-rise,3,7}
    local lo,ro={3,24,4,5},{9,24,4,5}
    local mid,front={4,24,8,6},{5,24,6,7}
    local rim={ink,{9,19-rise,3,4},rt,r,r,rt,{5,23-rise,6,3},lt,l,l,lt,{4,19-rise,3,4}}
    g:cap(soil,ink)
    g:join(soil,hole,ink)
    g:join(hole,lip,rim)
    g:join(lip,band,{ink,ochre,ochre,ink,r,rt,front,lt,l,ink,ochre,ochre})
    g:join(band,waist,{stripe,stripe,ochre,ink,r,ro,front,lo,l,ink,ochre,stripe})
    g:join(waist,foot,{ochre,ochre,ochre,ink,ro,mid,front,mid,lo,ink,ochre,ochre})
    g:join(foot,toe,{ochre,ochre,ochre,ink,ro,{4,27,8,3},front,{4,27,8,3},lo,ink,ochre,ochre})
    g:join(toe,base,ink)
    g:cap(base,ink,true)
end
