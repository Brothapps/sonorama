#!/usr/bin/env python3
"""Checks that every text of the app exists in every language.

    python3 tools/strings.py          fails if a translation is missing, left over or has other placeholders
    python3 tools/strings.py --keys   prints every text the compiler finds
    python3 tools/strings.py --loose  prints literals that look like text but are not translated

The texts in the code are in Catalan and are the keys. Translations live in Resources/<language>.lproj/Localizable.strings.
"""
import glob, hashlib, json, os, plistlib, re, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LANGS = ["ca", "es", "en", "fr", "de", "ja"]
NOT_SHOWN = ("SelfTest", "Bench", "RealTest", "Headless", "CareTest")

def sources():
    return [f for f in glob.glob(ROOT + "/Sources/**/*.swift", recursive=True)]

def keys():
    """Asks the compiler, which knows how each value inside a text will look. The answer is kept until a source changes."""
    src = sorted(sources()); sha = hashlib.sha1(b"".join(open(f, "rb").read() for f in src)).hexdigest(); memo = ROOT + "/.build/strings.json"
    if os.path.exists(memo) and json.load(open(memo))["sha"] == sha: return json.load(open(memo))["keys"]
    with tempfile.TemporaryDirectory() as d:
        inc = [x for m in glob.glob(ROOT + "/Sources/*/include") for x in ("-I", m)]
        r = subprocess.run(["xcrun", "swiftc", "-c", "-Onone", "-swift-version", "5", "-target", "arm64-apple-macosx" + os.environ.get("MACOS", "14.4"), "-module-name", "Texts", "-emit-localized-strings", "-emit-localized-strings-path", d, *inc, *src], capture_output=True, text=True, cwd=d)
        if r.returncode: sys.exit("\n".join(x for x in r.stderr.splitlines() if "error" in x)[:3000])
        out = {}
        for f in glob.glob(d + "/*.stringsdata"):
            if os.path.basename(f).startswith(NOT_SHOWN): continue
            for t in json.load(open(f))["tables"].values():
                for e in t:
                    if re.search(r"[^\W\d_]", re.sub(r"%(\d+\$)?(lld|@|lf|%)", "", e["key"])): out[e["key"]] = os.path.basename(f).replace("stringsdata", "swift") + ":" + str(e["location"]["startingLine"])
    os.makedirs(os.path.dirname(memo), exist_ok=True); json.dump({"sha": sha, "keys": out}, open(memo, "w")); return out

def table(lang, name="Localizable"):
    f = glob.glob(f"{ROOT}/Sources/*/Resources/{lang}.lproj/{name}.strings")
    return plistlib.loads(subprocess.run(["plutil", "-convert", "xml1", "-o", "-", f[0]], capture_output=True, check=True).stdout) if f else {}

def holes(s): return sorted(re.findall(r"%(?:\d+\$)?(lld|@|lf|%)", s))

def main():
    k = keys()
    if "--keys" in sys.argv: print(json.dumps(sorted(k), ensure_ascii=False, indent=0)); return
    if "--loose" in sys.argv:
        for f in sources():
            if os.path.basename(f).startswith(NOT_SHOWN): continue
            known = {re.sub(r"%(lld|@|lf)", "%", x).replace("%%", "%") for x in k}
            for n, line in enumerate(open(f), 1):
                code = re.sub(r"\s//.*", "", line) if not line.strip().startswith("//") else ""
                for s in re.findall(r'"((?:[^"\\]|\\.)*)"', code):
                    p = re.sub(r"\\\([^)]*\)+", "%", s)
                    if re.search(r"[A-ZÀ-Ý]?[a-zà-ÿ·']{2,} [a-zà-ÿ]|[à-ÿ·]|^[A-ZÀ-Ý][a-zà-ÿ]+", p) and s not in k and p not in known: print(f"{os.path.basename(f)}:{n}: {s}")
        return
    bad = 0
    for l in LANGS:
        t = table(l)
        for x in sorted(set(k) - set(t)): print(f"{l}: missing: {x}   ({k[x]})"); bad += 1
        for x in sorted(set(t) - set(k)): print(f"{l}: not used: {x}"); bad += 1
        for x in set(k) & set(t):
            if holes(x) != holes(t[x]): print(f"{l}: other placeholders: {x} -> {t[x]}"); bad += 1
            if len(holes(x)) > 1 and [h for h in re.findall(r"%(lld|@|lf)", t[x])] != [h for h in re.findall(r"%(lld|@|lf)", x)] and "$" not in t[x] and l != "ca": print(f"{l}: order: {t[x]}"); bad += 1
        if set(table("en", "InfoPlist")) != set(table(l, "InfoPlist")): print(f"{l}: InfoPlist.strings is not complete"); bad += 1
    print(f"{len(k)} texts in {len(LANGS)} languages" if not bad else f"{bad} problems"); sys.exit(bool(bad))
main()
