"""The two friends of the film. The voices, the model and its Python live in the voice lab next door, which belongs to another project: only read there.
from voice import Pair; p = Pair(); p.say(text, path, seed)"""
import sys, json, os
HERE = os.environ.get("VOICE_LAB") or os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "zombean-voice-lab")); sys.dont_write_bytecode = True; sys.path.insert(0, os.path.join(HERE, "dia2-src")); os.environ.setdefault("HF_HOME", os.path.join(HERE, "hf")); os.environ["HF_HUB_OFFLINE"] = "1"
import numpy as np, soundfile as sf, torch
from dia2 import Dia2, GenerationConfig, SamplingConfig
import dia2.engine as E, dia2.runtime.voice_clone as V
_plan = V.build_prefix_plan
def words(path, device): return [V.WhisperWord(w, a, b) for w, a, b in json.load(open(path[:-4] + ".json"))]
E.build_prefix_plan = lambda rt, prefix, **k: _plan(rt, prefix, transcribe_fn=words)   # the words are known, no listening model needed
class Pair:
    def __init__(s, a="ref/s1.wav", b="ref/s2.wav"): s.a, s.b = os.path.join(HERE, a), os.path.join(HERE, b); s.dia = Dia2.from_repo("nari-labs/Dia2-2B", device="cuda", dtype="bfloat16")
    def say(s, text, path, seed=1, temp=.8, cfg=2.0, graph=False):
        torch.manual_seed(seed); torch.cuda.manual_seed_all(seed); np.random.seed(seed)
        r = s.dia.generate(text, config=GenerationConfig(cfg_scale=cfg, audio=SamplingConfig(temperature=temp, top_k=50), use_cuda_graph=graph), prefix_speaker_1=s.a, prefix_speaker_2=s.b)
        w = r.waveform.detach().float().cpu().numpy().reshape(-1); sf.write(path, w, r.sample_rate); json.dump(r.timestamps, open(path[:-4] + ".json", "w")); return len(w) / r.sample_rate
