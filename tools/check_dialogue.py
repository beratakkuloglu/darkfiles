#!/usr/bin/env python3
"""Vaka JSON'larındaki diyalogları denetler (Godot'u açmadan).

Kullanım: python3 tools/check_dialogue.py            (bütün vakalar)
          python3 tools/check_dialogue.py data/case2.json

HATA  = oyunda kırılır ya da hiç görünmez (kopuk bayrak, olmayan kişi/kanıt/ses).
UYARI = Berat'ın yazım kurallarına aykırı (uzun satır, çok soru, tekrar eden espri).
"""
import glob
import json
import os
import re
import sys
from collections import Counter, defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LINE_KEYS = {"lines", "intro", "after_lines", "pre_lines", "press_lines", "nofact_lines",
             "maya_lines", "reveal_lines", "again_lines", "fail_lines", "angry_lines",
             "lines_after", "use_wrong", "reply", "ok_line_lines", "wrong_lines"}
# Motorun kendisi koyduğu bayraklar (main.gd)
ENGINE_FLAGS = {"has_car_art", "koridor_done", "ofis_done", "drive_intro", "arrived",
                "sandik_bekliyor", "numara_kuruldu", "cozum_tamam", "vaka_kapandi", "maya_away"}
KALICI_KILIT = {"garaj_izni_yok"}  # bilerek hiç açılmayan kapılar
ENGINE_PREFIX = ("gone:", "seen_", "asked:", "pressed:", "kizgin:", "entered_", "visited:", "kilitli_",
                 "shown_", "scene_seen:", "maya_bag_")
SFX_FALLBACK = {"cep_telefon", "kart_dusme", "jeton", "hat_zil"}  # main.gd yedek sesleri var
BANNED = ["Bay Penn", "efendim", "evlat", "Bayanlar baylar", "Bildiğin gibi", "bildiğin üzere"]
MAX_CHARS = 140      # tek satır kutuya sığsın
MAX_RUN = 4          # aynı kişi art arda en çok 4 satır
MAX_TOPICS = 3       # kişi başı 2 soru + karar konusu


def is_line(x):
    return (isinstance(x, list) and len(x) >= 2 and isinstance(x[0], str)
            and isinstance(x[1], str) and len(x[0]) < 24 and not x[0].startswith(("flag:", "clue:")))


def walk(o, path, fn):
    fn(o, path)
    if isinstance(o, dict):
        for k, v in o.items():
            walk(v, path + "/" + str(k), fn)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            walk(v, f"{path}[{i}]", fn)


def conds(s):
    """'flag:a|!clue:b' -> [(flag,a),(clue,b)]"""
    out = []
    for part in str(s).split("|"):
        part = part.lstrip("!")
        if ":" in part:
            k, v = part.split(":", 1)
            out.append((k, v))
    return out


def check(path):
    d = json.load(open(path, encoding="utf-8"))
    name = os.path.basename(path)
    errs, warns = [], []
    clues = set(d.get("clues", {})) | set(d.get("clues_later", {}) or {})
    dialogues = set(d.get("dialogues", {}))
    dlg_base = {x.rstrip("0123456789") for x in dialogues}
    rooms = set(d.get("rooms", {}))
    speakers = set(d.get("speakers", {})) | {"Oscar", "Maya", ""}
    deds = {x["id"] for x in d.get("deductions", [])}

    set_flags, read_flags = set(), defaultdict(list)
    lines_all = []

    def fn(o, p):
        if isinstance(o, dict):
            for key in ("set_flag", "set_flag_after", "flag", "wrong_flag", "intro_flag", "sets_flag", "hint_flag"):
                v = o.get(key)
                if key == "flag" and p.endswith("/decoy"):
                    pass   # final "decoy" bayrağı (sorgu bitince konur)
                elif key == "flag" and not p.endswith(("phases]", "phases")) and "/phases[" not in p + "]":
                    # "flag" sadece fazlarda bayrak koyar
                    if "/phases[" not in p:
                        continue
                for f in (v if isinstance(v, list) else [v]):
                    if isinstance(f, str) and f:
                        set_flags.add(f)
            for key in ("requires_flag", "hide_if_flag", "hide_if", "needs_flag", "lock_flag"):
                v = o.get(key)
                for f in (v if isinstance(v, list) else [v]):
                    if isinstance(f, str) and f:
                        read_flags[f.lstrip("!")].append(p)
            for key in ("requires", "until", "when"):
                v = o.get(key)
                if isinstance(v, list):
                    for r in v:
                        for k, val in conds(r):
                            if k == "flag":
                                read_flags[val].append(p)
                            elif k == "clue" and val not in clues:
                                errs.append(f"{p}: olmayan kanıt '{val}'")
                            elif k == "ded" and val not in deds:
                                errs.append(f"{p}: olmayan bağlantı '{val}'")
                            elif k in ("visited", "here") and val not in rooms:
                                errs.append(f"{p}: olmayan oda '{val}'")
                            elif k == "looked":
                                rm, nm = val.split(":", 1)
                                if not any(str(ob.get("name")) == nm for ob in d["rooms"].get(rm, {}).get("objects", [])):
                                    errs.append(f"{p}: olmayan nesne '{val}'")
                            elif k == "pressed":
                                if val not in dialogues:
                                    errs.append(f"{p}: olmayan diyalog '{val}'")
                            elif k == "asked":
                                dn, q = val.split(":", 1)
                                if not any(tp.get("q") == q for tp in d["dialogues"].get(dn, {}).get("topics", [])):
                                    errs.append(f"{p}: olmayan soru '{val}'")
                            elif k not in ("flag", "clue", "ded", "visited", "here", "bag", "pairs", "n"):
                                errs.append(f"{p}: bilinmeyen şart '{r}'")
            for key in ("gives", "gives_clue", "needs", "reveal_item", "requires_clue", "answers"):
                v = o.get(key)
                for c in (v if isinstance(v, list) else [v]):
                    if isinstance(c, str) and c and c not in clues:
                        errs.append(f"{p}/{key}: olmayan kanıt '{c}'")
            for key in ("dialogue", "talk", "maya_to"):
                v = o.get(key)
                if isinstance(v, str) and v and v not in dialogues and key != "dialogue" or (
                        key == "dialogue" and isinstance(v, str) and v not in dialogues):
                    errs.append(f"{p}/{key}: olmayan diyalog '{v}'")
            if "pair" in o:
                for c in o["pair"]:
                    if c not in clues:
                        errs.append(f"{p}/pair: olmayan kanıt '{c}'")
            topics = o.get("topics")
            if isinstance(topics, list) and len(topics) > MAX_TOPICS:
                warns.append(f"{p}: {len(topics)} soru var (kural: en çok 2 + karar)")
            for key in LINE_KEYS:
                v = o.get(key)
                if isinstance(v, list) and v and all(is_line(x) for x in v):
                    lines_all.append((p + "/" + key, v))

    walk(d, "", fn)

    for g in d.get("goals", []):
        if "?" in g["text"]:
            warns.append(f"hedef soru sormaz: {g['text']}")
        if len(g["text"]) > 75:
            warns.append(f"hedef uzun ({len(g['text'])}): {g['text']}")
    ids = [x["id"] for x in d.get("notes", [])]
    if len(ids) != len(set(ids)):
        errs.append("notes: aynı id iki kere")

    for blk_path, blk in lines_all:
        run_sp, run = None, 0
        for i, ln in enumerate(blk):
            sp, txt, tags = ln[0], ln[1], ln[2:]
            lp = f"{blk_path}[{i}]"
            if sp not in speakers:
                errs.append(f"{lp}: konuşan '{sp}' speakers listesinde yok (portre çıkmaz)")
            if len(txt) > MAX_CHARS:
                warns.append(f"{lp}: {len(txt)} harf, uzun: {txt[:60]}...")
            for b in BANNED:
                if b == "Bay Penn" and "Rosie" in (sp + txt):
                    continue  # Oscar'a "Bay Penn" diyen tek kişi Rosie (Berat, 2026-12-28)
                if b.lower() in txt.lower():
                    warns.append(f"{lp}: yasak hitap '{b}': {txt[:60]}")
            if re.search(r"(?<![\wçğıöşüÇĞİÖŞÜ])I(lk|yi|çeri|çin|ste|şte|nan|zin|ki|nsan)", txt):
                warns.append(f"{lp}: büyük İ hatası: {txt[:60]}")
            if "  " in txt or txt != txt.strip():
                warns.append(f"{lp}: fazla boşluk")
            for t in tags:
                # Motor her etiketi ayrı öğe bekler; "if:x sfx:y" tek yazılırsa ikisi de çalışmaz.
                if re.match(r"(if|sfx|music|enter|exit|splash|hop|shove|voice|flag|walk|show|oscar):\S+ ", str(t)):
                    errs.append(f"{lp}: etiketler ayrı yazılmalı '{t}'")
                for tag in str(t).split(" "):
                    if tag.startswith("if:"):
                        for k, val in conds(tag[3:].replace(",", "|")):
                            if k == "flag":
                                read_flags[val].append(lp)
                            elif k == "clue" and val not in clues:
                                errs.append(f"{lp}: if olmayan kanıt '{val}'")
                    elif tag.startswith("flag:"):
                        set_flags.add(tag[5:])
                    elif tag.startswith("walk:") and tag.split(":")[1] not in dialogues:
                        errs.append(f"{lp}: walk olmayan kişi '{tag}'")
                    elif tag.startswith("sfx:"):
                        s = tag[4:]
                        if not os.path.exists(os.path.join(ROOT, "sfx", s + ".wav")) and s not in SFX_FALLBACK:
                            errs.append(f"{lp}: ses dosyası yok sfx/{s}.wav")
                    elif tag.startswith("music:"):
                        m = tag[6:]
                        if not os.path.exists(os.path.join(ROOT, "music", m + ".mp3")):
                            errs.append(f"{lp}: müzik yok music/{m}.mp3")
                    elif tag.startswith(("exit:", "enter:")):
                        for did in tag.split(":", 1)[1].split(","):
                            if did not in dialogues:
                                errs.append(f"{lp}: {tag} olmayan kişi '{did}'")
            if sp == run_sp and sp != "":
                run += 1
                if run == MAX_RUN + 1:
                    warns.append(f"{blk_path}: {sp} art arda {run}+ satır konuşuyor (monolog)")
            else:
                run_sp, run = sp, 1

    for f, where in sorted(read_flags.items()):
        if f in set_flags or f in carried or f in KALICI_KILIT or f in ENGINE_FLAGS or f.startswith(ENGINE_PREFIX):
            continue
        # vaka arası taşınan bayraklar (önceki vakadan gelir)
        if f.startswith(("maya_", "rusvet", "benny_", "polis_", "stan_", "frankie_", "radyo_")) and f in carried:
            continue
        errs.append(f"bayrak '{f}' okunuyor ama hiçbir yerde konmuyor ({where[0]})")

    return name, errs, warns, [ln for _, b in lines_all for ln in b]


carried = set()
if __name__ == "__main__":
    files = sys.argv[1:] or sorted(glob.glob(os.path.join(ROOT, "data", "case*.json")))
    for f in sorted(glob.glob(os.path.join(ROOT, "data", "case*.json"))):
        carried |= set(json.load(open(f, encoding="utf-8")).get("final", {}).get("carry_flags", []))
    total_err = 0
    every = []
    for f in files:
        name, errs, warns, lines = check(f)
        every += [(name, ln) for ln in lines]
        print(f"\n=== {name}: {len(errs)} hata, {len(warns)} uyarı")
        for e in errs:
            print("  HATA ", e)
        for w in warns:
            print("  uyarı", w)
        total_err += len(errs)
    # Vakalar arası tekrar eden satırlar (ritüeller hariç)
    rituals = {"Sıcak mı?", "Abartma.", "Kayıt başladı.", "Kahve benden.", "Fena değildin, Penn."}
    cnt = Counter(ln[1] for _, ln in every if len(ln[1]) > 12 and ln[1] not in rituals)
    rep = [(t, n) for t, n in cnt.items() if n > 1]
    if rep:
        print(f"\n=== Tekrar eden satırlar ({len(rep)})")
        for t, n in sorted(rep, key=lambda x: -x[1])[:40]:
            print(f"  {n}x  {t[:90]}")
    sys.exit(1 if total_err else 0)
