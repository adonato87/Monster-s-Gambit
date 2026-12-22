#!/usr/bin/env python3
"""Cavaldo trailer edit (KAN-154): cuts trailers A, B and C (docs/TRAILER.md) from the captured clips.

Each trailer is an edit list: shots (start second on the timeline, clip, in-point), captions (text, start,
end) and the end card. Cut times sit on the bar lines of its music cut (generate_music.py --trailer, cue
sheets in build/trailer_music/), so every cut lands on the beat. Output: build/trailers/cavaldo_trailer_X.mp4
at the Steam spec (1920x1080, 60 fps, H.264 High 20 Mbps, AAC 192 kbps 48 kHz, faststart).

Needs: qa_out/trailer/clips (tools/trailer_capture.gd), qa_out/trailer_<look>/clips for the Vault looks,
build/trailer_music/trailer_X.wav, ffmpeg.

Usage: python3 tools/trailer_edit.py [A B C] [--sheet]   (--sheet also writes a contact sheet per trailer)

The end card here is a stand-in made from the captured title logo; KAN-176 replaces it.
"""
import argparse, os, shutil, subprocess, tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CLIPS = os.path.join(ROOT, "qa_out", "trailer", "clips")
MUSIC = os.path.join(ROOT, "build", "trailer_music")
OUT = os.path.join(ROOT, "build", "trailers")
FONT = os.path.join(ROOT, "Assets", "fonts", "Jersey10-Regular.ttf")
CREAM, INK = "0xf6dcaf", "0x1a0f1f"
FPS = 60
FONT_TMP = FONT  # a copy without an apostrophe in its path (ffmpeg's filter quoting), set in render()


def look(name, clip):
    return os.path.join(ROOT, "qa_out", f"trailer_{name}", "clips", clip)


def bars(bar, *counts):
    """Cumulative bar positions in seconds: bars(3.0, 0, 1, 2.5) -> [0, 3.0, 7.5]."""
    return [round(c * bar, 3) for c in counts]


# ---- edit lists ---------------------------------------------------------------------------------
# shots: (start, clip, in). A shot runs to the next shot's start; the last runs to "end" (the end card).
# Bar lengths from the cue sheets: drift 88 bpm (2.727 s), jackpot 120 bpm (2.0 s), lounge 104 bpm (2.308 s).
BAR_A, BAR_B, BAR_C = 60 / 88 * 4, 2.0, 60 / 104 * 4

def edit_a():
    # Music: calm, combat from bar 3, boss from bar 15, end card hit at bar 24.
    t = lambda n: round(n * BAR_A, 3)
    return {
        "title": "Roll. Bend. Catch.", "length": 75.0, "end": t(24),
        "shots": [
            (t(0), "028_miss.mp4", 0.0),
            (t(1.25), "003_fix_catch.mp4", 0.0),
            (t(3), "043_trophy_three_of_a_kind.mp4", 0.0),
            (t(5.5), "009_suit_power.mp4", 0.0),
            (t(7.25), "012_enemy_hit.mp4", 0.0),
            (t(8.25), "029_armor_break.mp4", 0.6),
            (t(9.5), "026_regenerate.mp4", 1.5),
            (t(10.75), "001_map.mp4", 0.2),
            (t(11.25), "021_shop_buy.mp4", 0.9),
            (t(11.75), "022_rest_train.mp4", 1.2),
            (t(12.25), "010_companion.mp4", 0.6),
            (t(13.5), "027_trophy_straight.mp4", 2.4),
            (t(15), "023_seal.mp4", 0.8),
            (t(16.25), "038_curse.mp4", 0.6),
            (t(17.5), "045_rule_break.mp4", 0.8),
            (t(18.75), "060_coin.mp4", 3.3),
            (t(20), "056_trophy_straight_flush.mp4", 1.3),
            (t(22), "058_summary.mp4", 0.6),
        ],
        "captions": [
            ("ROLL. BEND. CATCH.", t(1.25) + 0.3, t(3) - 0.2),
            ("EVERY CATCH BUILDS A POKER HAND", t(3) + 0.3, t(5.5) - 0.2),
            ("EVERY CARD HAS TWO USES", t(5.5) + 0.3, t(7.25) - 0.2),
            ("MONSTERS FIGHT BACK", t(8.25) + 0.2, t(10.75) - 0.2),
            ("THREE BOSSES WHO CHANGE THE RULES", t(15) + 0.3, t(17.5) - 0.2),
        ],
    }


def edit_b():
    # Music: combat from the first frame, boss from bar 12, end card hit at bar 18.
    t = lambda n: round(n * BAR_B, 3)
    return {
        "title": "Numbers go up", "length": 40.0, "end": t(18),
        "shots": [
            (t(0), "002_critical.mp4", 2.3),
            (t(1), "041_trophy_pair.mp4", 3.0),
            (t(2), "040_trophy_straight.mp4", 3.9),
            (t(3), "043_trophy_three_of_a_kind.mp4", 3.2),
            (t(4), "035_trophy_flush.mp4", 3.4),
            (t(5), "005_critical.mp4", 0.0),
            (t(7), "060_coin.mp4", 3.9),
            (t(7.5), "024_boss_caught.mp4", 2.4),
            (t(8), "033_shop_buy.mp4", 0.9),
            (t(8.5), "053_rule_break.mp4", 1.2),
            (t(9), "029_armor_break.mp4", 1.6),
            (t(9.5), "018_shift_catch.mp4", 1.8),
            (t(10), "052_curse.mp4", 1.2),
            (t(10.5), "036_rest_train.mp4", 1.4),
            (t(11), "031_armor_break.mp4", 1.4),
            (t(11.5), "047_trophy_straight.mp4", 4.0),
            # Vault looks: the same payout in each deck
            (t(12), "056_trophy_straight_flush.mp4", 3.0),
            (t(12.75), look("ember", "003_trophy_straight_flush.mp4"), 3.0),
            (t(13.5), look("frostbite", "003_trophy_straight_flush.mp4"), 3.0),
            (t(14.25), look("spectral", "003_trophy_straight_flush.mp4"), 3.0),
            (t(15), "059_trophy_straight_flush.mp4", 3.6),
            (t(16.5), "058_summary.mp4", 5.6),
        ],
        "captions": [
            ("A DECK OF CARDS. A PAIR OF DICE. A ROW OF MONSTERS.", t(5) + 0.2, t(7) - 0.1),
            ("UNLOCK NEW DECKS", t(12) + 0.2, t(15) - 0.1),
        ],
    }


def edit_c():
    # Music: calm, main from bar 9, combat from bar 15, main from bar 22, end card hit at bar 24.
    t = lambda n: round(n * BAR_C, 3)
    return {
        "title": "The Knight's Die", "length": 60.0, "end": t(24), "fade_in": 1.0,
        "shots": [
            (t(0), "000_title.mp4", 0.0),
            (t(2), "023_seal.mp4", 0.6),
            (t(4), "048_boss_caught.mp4", 0.0),
            (t(6.5), "024_boss_caught.mp4", 1.0),
            (t(9), "037_seal.mp4", 0.6),
            (t(11), "052_curse.mp4", 0.6),
            (t(13), "039_boss_caught.mp4", 1.5),
            (t(15), "053_rule_break.mp4", 0.6),
            (t(17), "054_rule_break.mp4", 0.6),
            (t(18.5), "060_coin.mp4", 3.0),
            (t(19.5), "055_summary.mp4", 1.0),
            (t(22), look("ember", "000_title_ember.mp4"), 2.0),
        ],
        "captions": [
            ("THE KING OF BEASTS WANTS A FAIR FIGHT.", t(2) + 0.3, t(4) - 0.2),
            ("THE WITCH QUEEN DOESN'T.", t(9) + 0.3, t(11) - 0.2),
            ("THE JOKER BREAKS EVERY RULE.", t(15) + 0.3, t(17) + 0.5),
            ("THEN YOU PLAY AGAIN.", t(22) + 0.3, t(24) - 0.1),
        ],
    }


EDITS = {"A": edit_a, "B": edit_b, "C": edit_c}

# ---- render -------------------------------------------------------------------------------------
INTER = ["-c:v", "libx264", "-preset", "fast", "-crf", "10", "-pix_fmt", "yuv420p", "-r", str(FPS), "-an"]
FINAL = ["-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-b:v", "20M", "-maxrate", "24M",
         "-bufsize", "40M", "-r", str(FPS), "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart"]


def ff(*args):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], check=True)


def duration(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                       capture_output=True, text=True, check=True)
    return float(r.stdout)


def clip_path(c):
    return c if os.path.isabs(c) else os.path.join(CLIPS, c)


def esc(text):
    return text.replace("\\", "\\\\").replace(":", "\\:").replace("'", "\u2019").replace(",", "\\,")


def shot(src, t_in, dur, out):
    """dur seconds of src from t_in; held on its last frame if the clip runs out."""
    have = max(0.0, duration(src) - t_in)
    pad = max(0.0, dur - have + 0.05)
    vf = f"trim=start={t_in}:duration={dur},setpts=PTS-STARTPTS"
    if pad > 0.05:
        vf = f"trim=start={t_in},setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration={pad:.3f},trim=duration={dur}"
    ff("-i", src, "-vf", vf, *INTER, out)


def end_card(dur, out, tmp):
    """Stand-in end card (KAN-176 replaces it): the wordmark (rendered alone by tools/trailer_logo.gd), the
    game's tagline and the call to action on the title screen's dark purple, with a vignette."""
    logo = os.path.join(OUT, "logo_1300.png")
    if not os.path.exists(logo):
        subprocess.run(["godot4", "--path", ROOT, "--script", "tools/trailer_logo.gd", "--", logo], check=True,
                       capture_output=True)
    tag = esc("Roll the dice. Bend the odds. Catch the Monsters.")
    cta = esc("WISHLIST ON STEAM")
    fc = (f"color=c=0x1d0f2b:s=1920x1080:r={FPS}:d={dur},vignette=angle=PI/3.5[bg];"
          f"[bg][0]overlay=(W-w)/2:170[v];"
          f"[v]drawtext=fontfile='{FONT_TMP}':text='{tag}':fontsize=54:fontcolor={CREAM}:x=(w-text_w)/2:y=545,"
          f"drawtext=fontfile='{FONT_TMP}':text='{cta}':fontsize=120:fontcolor=0xffe680:borderw=8:"
          f"bordercolor={INK}:x=(w-text_w)/2:y=720,fade=t=in:st=0:d=0.5[out]")
    ff("-loop", "1", "-framerate", str(FPS), "-t", f"{dur}", "-i", logo, "-filter_complex", fc, "-map", "[out]",
       *INTER, out)


def caption_filter(captions):
    parts = []
    for text, a, b in captions:
        alpha = f"if(lt(t,{a}+0.25),(t-{a})/0.25,if(gt(t,{b}-0.25),({b}-t)/0.25,1))"
        size = 92 if len(text) <= 26 else (76 if len(text) <= 40 else 62)
        # A soft band behind the words, so they read over busy UI with the sound off.
        parts.append(f"drawbox=x=0:y=ih*0.79-40:w=iw:h={size}+80:color=black@0.45:t=fill:"
                     f"enable='between(t,{a},{b})'")
        parts.append(f"drawtext=fontfile='{FONT_TMP}':text='{esc(text)}':fontsize={size}:fontcolor={CREAM}:"
                     f"borderw=7:bordercolor={INK}:shadowx=0:shadowy=6:shadowcolor={INK}@0.6:"
                     f"x=(w-text_w)/2:y=h*0.79:alpha='{alpha}':enable='between(t,{a},{b})'")
    return ",".join(parts) if parts else "null"


def render(key, sheet=False):
    e = EDITS[key]()
    os.makedirs(OUT, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix=f"trailer_{key}_")
    global FONT_TMP
    FONT_TMP = os.path.join(tmp, "font.ttf")
    shutil.copy(FONT, FONT_TMP)
    try:
        shots = e["shots"]
        parts = []
        for i, (start, clip, t_in) in enumerate(shots):
            nxt = shots[i + 1][0] if i + 1 < len(shots) else e["end"]
            p = os.path.join(tmp, f"s{i:02d}.mp4")
            shot(clip_path(clip), t_in, round(nxt - start, 3), p)
            parts.append(p)
        card = os.path.join(tmp, "end.mp4")
        end_card(round(e["length"] - e["end"], 3), card, tmp)
        parts.append(card)
        lst = os.path.join(tmp, "list.txt")
        with open(lst, "w") as f:
            f.writelines(f"file '{p}'\n" for p in parts)
        joined = os.path.join(tmp, "joined.mp4")
        ff("-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", joined)
        vf = caption_filter(e["captions"])
        if e.get("fade_in"):
            vf += f",fade=t=in:st=0:d={e['fade_in']}"
        out = os.path.join(OUT, f"cavaldo_trailer_{key}.mp4")
        ff("-i", joined, "-i", os.path.join(MUSIC, f"trailer_{key}.wav"), "-vf", vf, "-map", "0:v", "-map", "1:a",
           *FINAL, "-t", str(e["length"]), out)
        print(f"Trailer {key} ({e['title']}): {out}  {duration(out):.2f}s, {len(shots)} shots")
        if sheet:
            ff("-i", out, "-vf", f"fps=24/{e['length']},scale=480:-1,tile=6x4", "-frames:v", "1",
               os.path.join(OUT, f"sheet_{key}.png"))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("trailers", nargs="*", default=list(EDITS))
    ap.add_argument("--sheet", action="store_true")
    a = ap.parse_args()
    for k in a.trailers:
        render(k, a.sheet)


if __name__ == "__main__":
    main()
