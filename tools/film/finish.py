"""Both halves of the evening, the two friends and the game under them:
python tools/film/finish.py out.mp4 one.mp4 one_voices.wav two.mp4 two_voices.wav [--phone]     --phone: small enough to send to a phone (under 30 MB). --upto=90: only the first 90 s, to try it out"""
import json, os, subprocess, sys
out, *src = [a for a in sys.argv[1:] if not a.startswith("--")]; films, voices = src[0::2], src[1::2]; upto = float(next((a[7:] for a in sys.argv if a.startswith("--upto=")), "0"))
sec = lambda f: float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", f], capture_output=True, text=True, check=True).stdout)
L = [min(sec(f), upto or 1e9) for f in films]; total = sum(L); n = len(films); inputs = sum([["-i", f] for pair in zip(films, voices) for f in pair], [])
g = []
for k in range(n): g += ["[%d:v]trim=0:%.4f,setpts=PTS-STARTPTS[v%d]" % (2 * k, L[k], k), "[%d:a]aresample=48000,asetpts=PTS-STARTPTS,apad,atrim=0:%.4f[g%d]" % (2 * k, L[k], k), "[%d:a]aresample=48000,asetpts=PTS-STARTPTS,apad,atrim=0:%.4f[t%d]" % (2 * k + 1, L[k], k)]
g.append("".join("[v%d][g%d]" % (k, k) for k in range(n)) + "concat=n=%d:v=1:a=1[pic][game0]" % n); g.append("".join("[t%d]" % k for k in range(n)) + "concat=n=%d:v=0:a=1[talks]" % n)
# Two people on one couch, one microphone between them, a small room around it.
g += ["[talks]aformat=channel_layouts=mono,highpass=f=75,equalizer=f=240:t=q:w=1:g=-1.5,equalizer=f=4000:t=q:w=1.2:g=1.5,acompressor=threshold=-22dB:ratio=2.2:attack=12:release=160:makeup=1.6dB,asplit[dry][wet]",
      "[wet]aecho=0.8:0.5:13|23|37:0.09|0.06|0.045,highpass=f=300,volume=-7dB,haas[room]", "[dry]pan=stereo|c0=c0|c1=c0[mid]", "[mid][room]amix=inputs=2:normalize=0,loudnorm=I=-17:TP=-2:LRA=14,aresample=48000,asplit[talk][key]",
      # The game steps back while somebody speaks, and is all there again in the pauses.
      "[game0]volume=%s[g];[g][key]sidechaincompress=threshold=0.02:ratio=2.6:attack=60:release=700:knee=6[game]" % next((a[7:] for a in sys.argv if a.startswith("--game=")), "2dB"),
      "[game][talk]amix=inputs=2:normalize=0:duration=first,afade=t=out:st=%.2f:d=2.4,alimiter=limit=0.89:level=false[mix]" % (total - 2.6)]
if "--phone" in sys.argv:
    rate = min(1500, int(28.4e6 * 8 / total / 1000 - 84)); g.append("[pic]fps=30,scale=854:480:flags=lanczos,fade=t=out:st=%.2f:d=1.6[p]" % (total - 1.8)); v = ["-c:v", "libx264", "-preset", "slow", "-b:v", "%dk" % rate, "-maxrate", "%dk" % (rate * 3), "-bufsize", "%dk" % (rate * 6)]; au = "80k"
else: g.append("[pic]fade=t=out:st=%.2f:d=1.6[p]" % (total - 1.8)); v = ["-c:v", "h264_nvenc", "-preset", "p5", "-rc", "vbr", "-cq", "21", "-b:v", "0"]; au = "256k"
print("%.0f s" % total); sys.exit(subprocess.run(["ffmpeg", "-v", "error", "-y"] + inputs + ["-filter_complex", ";".join(g), "-map", "[p]", "-map", "[mix]"] + v + ["-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", au, "-movflags", "+faststart", out]).returncode)
