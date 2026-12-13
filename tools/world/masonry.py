"""Generate the seamless erosion / gradient / vein map from scratch.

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
    scan = (clamp(pix)*255).astype(np.uint8)
    rows = b"".join(b"\0"+row.tobytes() for row in scan)
    png = (b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0,0,0))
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
