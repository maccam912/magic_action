"""Generate the seamless basalt, road and broadleaf maps from scratch.

Run with Python and NumPy from the repository root. No source textures required.
"""
from pathlib import Path
import zlib
import struct
import numpy as np

SIZE = 1024
rng = np.random.default_rng(9155)
y, x = np.mgrid[0:1:complex(0, SIZE + 1), 0:1:complex(0, SIZE + 1)][:, :SIZE, :SIZE]


def noise(period, u=x, v=y):
    grid = rng.standard_normal((period, period))
    i, j = np.floor(u*period).astype(int), np.floor(v*period).astype(int)
    a, b = u*period-i, v*period-j
    a, b = a*a*(3-2*a), b*b*(3-2*b)
    return ((1-b)*((1-a)*grid[j % period, i % period]+a*grid[j % period, (i+1) % period]) +
            b*((1-a)*grid[(j+1) % period, i % period]+a*grid[(j+1) % period, (i+1) % period]))


def cellular(period, u, v):
    """Veins between jittered cells."""
    grid = rng.uniform(.1, .9, (period,period,2))
    i, j = np.floor(u*period).astype(int), np.floor(v*period).astype(int)
    nearest, second = np.full_like(u, 20.), np.full_like(u, 30.)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            px, py = i + di, j + dj
            gx, gy = grid[px % period, py % period].transpose((2,0,1))
            d = (px+gx-u*period)**2 + (py+gy-v*period)**2
            second = np.minimum(second, np.maximum(d, nearest))
            nearest = np.minimum(nearest, d)
    return np.sqrt(second)-np.sqrt(nearest)


def clamp(a):
    return np.clip(a, 0., 1.)


def write_png(name, channels):
    def chunk(key, data):
        return struct.pack(">I", len(data)) + key + data + struct.pack(">I", zlib.crc32(key + data))
    pix = np.stack(channels, axis=2)
    height, width = pix.shape[:2]
    scan = (clamp(pix)*255).astype(np.uint8)
    rows = b"".join(b"\0"+row.tobytes() for row in scan)
    png = (b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0,0,0))
           +chunk(b"IDAT", zlib.compress(rows,9))+chunk(b"IEND", b""))
    Path("art/world", name).write_bytes(png)


u, v = [c + noise(9)*.009 + noise(32)*.003 + noise(128)*.001 for c in (x,y)]
veins = cellular(9, u, v)
grit = noise(256)*.42 + noise(512)*.3 + noise(1024)*.13
sand = noise(32)*.65 + noise(64)*.55 + noise(128)*.48 + grit
large = noise(4)*.7 + noise(8)*.5 + noise(16)*.4 + sand*.4
split = clamp(1.-veins*33.)*clamp(large*1.15+.25+grit*.2)
relief = np.round((large+.52*sand)*3)/3 + .36*grit - split*4
nx = np.roll(relief,1,axis=1)-np.roll(relief,-1,axis=1)
ny = np.roll(relief,1,axis=0)-np.roll(relief,-1,axis=0)
write_png("basalt.png", [.5+large*.205+sand*.04, .5+nx*.21, .5+ny*.21, 1.-split])

# Hand-laid roadway, packed as stone value, normal XZ and scattered scree.
# Jittered courses and warped broken edges leave enough long lines to show
# that the ruins are constructed, even when most stones are hidden by grass.
u, v = [c + noise(6)*.005 + noise(24)*.0024 + noise(60)*.0018 +
        noise(160)*.00084 + noise(384)*.00053 for c in (x,y)]
row = np.floor(v*13.).astype(int)
offset = rng.random(13)
column = (u*9. + offset[row%13])
vertical = np.mod(v*13.,1.)
edges = rng.uniform(-.21,.21,(13,9))
i = np.floor(column).astype(int)
base = i + edges[row%13,i%9]
i = i + np.where(column<base,-1,np.where(column>=i+1+edges[row%13,(i+1)%9],1,0))
lo = i + edges[row%13,i%9]
hi = i + 1 + edges[row%13,(i+1)%9]
along = np.minimum(column-lo,hi-column)*1.444
across = np.minimum(vertical,1.-vertical)
edge = np.minimum(np.minimum(along,across),.75*(along+across-.112))
face = clamp(edge*11.-.07)
stone_value = rng.uniform(.31,.66,(13,9))[row%13,i%9]
crack = clamp(1.-veins*24.)*clamp((.5+large)*1.55)
weathering = noise(90)*.05 + sand*.038 + large*.065
paving = (stone_value+weathering-.19*crack)*(.43+.57*face)
relief = 2.6*face + 1.2*paving + .4*weathering + .12*grit - .5*crack
nx = np.roll(relief,1,axis=1)-np.roll(relief,-1,axis=1)
ny = np.roll(relief,1,axis=0)-np.roll(relief,-1,axis=0)
chips = cellular(98, u, v)
chips = clamp((chips-.13)*2.4)*clamp(.5+noise(48))
write_png("road.png", [paving, .5+nx*.38, .5+ny*.38, clamp(.15+.55*chips+.07*grit+.06*sand)])

# The bough shader uses this seamless, layered leaf pattern as an opaque
# cutout. Stamp a rosette at each twig, folding highlights along the midrib.
# Red is local reflectance and green is the depth among overlapping leaves.
extent = 512
petals = np.zeros((extent, extent))
depth = np.zeros_like(petals)
py, px = np.mgrid[-36:37,-36:37]
for i in range(230):
    x0, y0 = rng.integers(0, extent, 2)
    for angle in rng.uniform(0., 2.*np.pi, 6):
        c, s = np.cos(angle), np.sin(angle)
        t = (c*px+s*py)/rng.uniform(17., 36.)
        q = (c*py-s*px)/rng.uniform(4., 9.) + .26*np.sin(6.*t)
        shape = np.abs(q) < 1.-np.square((t-.5)*2.)
        row = (y0+py[shape])%extent
        col = (x0+px[shape])%extent
        depth[row,col] += 1.
        petals[row,col] = (rng.uniform(.26, .64) + .31*t[shape] -
                           .12*q[shape] + .18*(np.abs(q[shape])<.09))
write_png("broadleaf.png", [petals, .27*depth, np.ones_like(petals), np.ones_like(petals)])
