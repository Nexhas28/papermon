# Papermon Geometry Library

Use `module("geometry")` inside a Papermon builder. Construct indexed shapes in **source pixels**, then call `p:shape(shape, paint, pose)` on an existing `Parts.at` placement. The library emits ordinary Papermon triangles. Existing field, shadow and catalogue code continues to consume the same mesh format. No new graphics dependency or shader is required.

## A complete builder

This example makes a recessed panel. The front has a through opening and a separate shallow inset. Pass the placement's normal mesh, grid and cell coordinates to `draw`.

```lua
local _,module=...
local G,Parts=module("geometry"),module("parts")
local panel=G.cutBox(16,12,3,{{2,3,6,6},{10,3,4,6,1}})
local paint={body=0x875236,front=0xca8b52,top=0xffce84,reveal=0x392d33,inset=0x405e65}
local function draw(m,g,x,z)
    local p=Parts.at(m,g,x,z)
    return p:shape(panel,paint,{8,0,8})
end
return draw
```

For simple boxes, seats and existing wrapped art, keep using the corresponding Parts methods. In particular, boxes already participate in the mesh's internal face removal queue. Use the library when you need more control over profiles, curves, folds, openings or material boundaries.

## Placement

- +X runs right, +Y up, +Z south. A map cell spans 16 source pixels. The shape stays local until emission. `Parts.at(m,g,x,z,u,v,height)` takes map cells for position, art origin and support height. `p:pt` applies any existing local depth adjustment and the conversion to cells.
- The optional pose is `{x,y,z, scale={sx,sy,sz}, roll=0, pitch=0, yaw=0}`. Positions are pixel offsets from the placement. Angles are radians. The transform scales, rotates around Z, X then Y, and finally translates. Negative scale mirrors a part. Zero scale is invalid. Anchor moving parts at the intended pivot.
- `p:shape` returns the number of triangles actually emitted. It leaves the source shape untouched. Geometry alone does not register collisions, support heights, lights, floor shadows or attachment points. Retain the existing calls for the object.
- The emitter converts winding to `Mesh:tri` once, accounts for mirrored placement, and recomputes geometric face normals through the native mesh path. The default result has flat facets. Chamfer a rim or add a colour band to make a silhouette legible under the field camera.

## Measuring the field

Measurements use the same XYZ axes as `Parts:pt`. One model pixel is 1/16 of a cell along any axis. A row of flat artwork can cover both height and depth. For example, the standard bank projects 16 pixels of floor depth and 6 pixels of rise into roughly 16 rows of art at the reference pitch. FireRed elevation codes describe movement layers and cannot supply that rise directly.

## Colour, texture and omission

A single packed `0xRRGGBB` colour applies to the whole shape. A palette maps group names to styles. Missing groups fall back to `body`. Set a group to `false` to omit its faces, for example `{body=0x86634c,base=false}` on a grounded loft. Only omit a face when the placement actually hides it.

| Style | Use |
| --- | --- |
| `G.solid(rgb,light,twoSided)` | Exposure defaults to 1. Closed solids use material −2. Pass true for a two-sided sheet with material −1. |
| `G.art(u,v,w,h,kind,light)` | Rectangle in **source pixels** relative to the placement's artwork origin. Material defaults to 21, a culled textured surface. Use the project's appropriate kind for special surfaces. Negative width or height mirrors that UV direction. |
| `{body=…,front=…,edge=…}` | Assign stepped highlights, outlines, recessed areas and source art separately. |

For a 16 by 12 front with a hole, use `front=G.art(0,0,16,12)`. All the front triangles retain one continuous art rectangle and sample clamp. UVs are normalized per chart. Choose a matching physical span for native pixel pitch. Inspect a checker at gameplay scale before mapping detailed artwork onto highly curved surfaces. Solid pigment works well for narrow rims and the tips of leaf blades.

## Shape builders

All counts are explicit integers. Positions are local. Sides and panels are centred on X and Z unless their inputs define positions explicitly. Use a modest number of samples for small props.

| Function | Inputs and groups |
| --- | --- |
| `G.panel(w,h,d,r,b,k)` | Rounded panel on Y=0 with corner radius r, rolled edge radius b, k segments per quarter corner. Require 0 < 2r < min(w,h), 0 ≤ b < r and 2b < d. Groups body, edge, front, back. |
| `G.extrude(loop,d)` | Strictly convex counterclockwise XY outline seen from +Z. Each point is `{x,y,optionalGroupForNextEdge}`. End caps are front and back. Omit a repeated endpoint. |
| `G.cutBox(w,h,d,cuts)` | Subtract front-facing rectangles `{x,y,w,h,depth}` from a box. X and Y start at the front's bottom left. Omit depth for a through cut. Overlaps use the deepest cut. Groups left, right, base, top, front, back, reveal and inset. |
| `G.arch(r,t,spring,d,n)` | Semicircular opening, inner radius r, wall thickness t, straight leg height spring, extrusion depth d and n angular steps. Front, back, inner, outer and base groups use lowercase names. |
| `G.roof(w,rise,d,eave)` | Gable prism. Overall height is rise + eave thickness. Groups front, back, left, right, edge and base. |
| `G.lathe(profile,n)` | Revolve `{radius,y,optionalGroupForNextBand}` around Y. Trace bottom centre, outside, top and any inner wall in section order. Use zero-radius endpoints for fans. Repeat a nonzero first station at the end for a ring. |
| `G.loft(path,n,caps)` | Join elliptical `{x,y,z,rx,rz,roll}` sections in increasing Y. Radii must be positive. Groups body, base and cap. Flat caps default on. |
| `G.path(controls,steps)` | Sample piecewise cubic Bézier controls in groups of 3n+1 with equal dimensions. Include radius in each control for a sweep. Each segment contributes `steps` intervals. |
| `G.sweep(path,n,closed,caps)` | Transport rings around a path of `{x,y,z,radius}` samples. Positive radii, no repeated neighbours or reversals. Omit the repeated endpoint for closed paths. Open paths default to capped ends. Groups body, base and cap. |
| `G.leaf(length,width,rise,fold,border,steps)` | Folded blade from the origin towards −Z. Rise bows the centre, fold lowers the margins, border controls the edge width. Use at least 4 steps. Groups light, body, back, edge. |
| `G.patch(nu,nv,sample,wrapU,wrapV)` | `sample(u,v,i,j)` returns a position table. Fractional UVs and zero-based grid coordinates. Front follows increasing U cross increasing V. Wraps duplicate the UV seam with identical positions. |
| `G.bezier(rows,nu,nv)` | A 4 by 4 position net with rows along V and columns along U. As with a patch, give open surfaces an appropriate material. |
| `G.subdivide(shape,levels,deform)` | Return a copy with four triangles per source triangle per level. Shared indexed edges reuse midpoints. Optional `deform(x,y,z,u,v)` returns a new position table for each final vertex. Level 0 deforms without refinement. |

Each chart covers its own normalized UV domain. The cut box subdivides along distinct cut boundaries and emits only exterior faces. Use it for small counts of rectangular cuts. Avoid coincident edges that only touch at a corner. It does not implement unrestricted mesh Boolean operations. Midpoint subdivision preserves the underlying planes unless the deformation moves points. Limit levels to avoid exponential growth.

## Reuse and extension

```lua
local blade=G.cached(function(tier)
    return G.leaf(12,6,3,1,1,({4,6,9})[tier])
end)
local greens={body=0x438760,light=0x84b757,edge=0x233d38,back=0x345b47}
-- Within a builder that already has a Parts placement p
p:shape(blade(2),greens,{8,6,8,yaw=math.pi/4})
```

Define the cache once per fixed design outside the placement loop. It retains up to three CPU shapes and defaults to tier 2. Choose tiers when constructing the scene. The library never rebuilds meshes on camera motion. For a repeatedly placed field prop, pass a stable build function to the existing `instances.lua` path. Its mesh uses a 16 by 16 unit texture and local coordinates. Keep the builder independent of any specific map, grid or GPU resource. Ordinary `p:shape` calls still emit separate triangles at each placement.

For custom geometry, `G.new()` provides `s:vertex({x,y,z},u,v)`, `s:tri(a,b,c,group)` and `s:quad(a,b,c,d,group)`. Indices start at 1. Give the exterior an outward `(b−a) × (c−a)` normal. `s.vertices` stores XYZUV and `s.indices` is a flat triangle list. `s.groups` has one entry per triangle. The same emitter accepts other builders' CPU arrays after converting scale and axes. Supply Papermon paint explicitly. Extra normals, roughness and material codes are ignored.

## Verification

Run `luajit tests/shapes.lua` from the repository root. The test checks welded edges, signed volumes, winding, texture sampling, transforms, detail caching and partitioning against the production CPU mesh. A CPU check cannot confirm visual fidelity, so compare changed models with the original field in the game.
