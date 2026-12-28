"""Joins the two films of scripts/tests/film_duo.gd into one splitscreen, by the wall clock beside every picture.
python tools/film_duo.py <folder> <out.mp4> [start] [end] [kbit/s]   times are seconds after both films run"""
import subprocess, sys
D, OUT = sys.argv[1:3]; FPS = 30
def load(r):
    t = []; at = 0; a0 = 0.0
    for l in open(f'{D}/{r}/v.txt'):
        q = l.split()
        if q[0] == 'audio': a0 = float(q[1]); continue
        t.append((float(q[0]), at, int(q[1]))); at += int(q[1])
    return t, a0
L = {r: load(r) for r in ('fps', 'top')}
t0 = max(L[r][0][0][0] for r in L); t1 = min(L[r][0][-1][0] for r in L)
a = t0 + float(sys.argv[3]) if len(sys.argv) > 3 else t0; b = min(t1, t0 + float(sys.argv[4])) if len(sys.argv) > 4 else t1
rate = sys.argv[5] if len(sys.argv) > 5 else '6000'
print('both films: %.1f s' % (t1 - t0), 'start', '%.3f' % t0)
def pump(r):
    p = f'{D}/{r}.mkv'; t, _ = L[r]; f = open(f'{D}/{r}/v.mjpg', 'rb'); i = 0
    e = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'mjpeg', '-framerate', str(FPS), '-i', '-', '-c', 'copy', p], stdin=subprocess.PIPE)
    for k in range(int((b - a) * FPS)):
        w = a + k / FPS
        while i + 1 < len(t) and abs(t[i + 1][0] - w) <= abs(t[i][0] - w): i += 1
        f.seek(t[i][1]); e.stdin.write(f.read(t[i][2]))
    e.stdin.close(); e.wait(); return p
v = [pump(r) for r in ('top', 'fps')]
def label(s): return f"drawtext=fontfile='C\\:/Windows/Fonts/arialbd.ttf':text='{s}':x=(w-tw)/2:y=h-th-92:fontsize=22:fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=8:enable='lt(t,7)'"
off = [a - L[r][1] for r in ('top', 'fps')]
g = (f"[0:v]{label('PLAYER 2 - TOP DOWN')}[a];[1:v]{label('PLAYER 1 - FIRST PERSON')}[b];[a]pad=iw:ih+4:0:0:black[c];[c][b]vstack,format=yuv420p[v];"
     f"[2:a]volume=0.25[x];[3:a]volume=1.0[y];[x][y]amix=2:normalize=0,alimiter=limit=0.9[s]")
subprocess.check_call(['ffmpeg', '-v', 'error', '-y', '-i', v[0], '-i', v[1], '-ss', '%.3f' % off[0], '-i', f'{D}/top/a.wav', '-ss', '%.3f' % off[1], '-i', f'{D}/fps/a.wav',
    '-filter_complex', g, '-map', '[v]', '-map', '[s]', '-t', '%.3f' % (b - a), '-c:v', 'libx264', '-preset', 'fast', '-b:v', rate + 'k', '-maxrate', str(int(rate) * 2) + 'k', '-bufsize', str(int(rate) * 3) + 'k', '-c:a', 'aac', '-b:a', '128k', '-movflags', '+faststart', OUT])
