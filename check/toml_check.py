"""Writes the settings file in the forms a reader can end up with, at the path the guide gives, and parses each."""
import os, sys, tomllib
path = sys.argv[1]
RULE = '''[[crosslink.slashforks]]
pow_activation_height = 311040
bft_certificate_height = 206950
terminated_finalizers = ["b8c5272fe6d34980ba6e8aa88d65a6cbf3daabaabea80bdd51a5a5d3bce30c9e"]
'''
MINE = "[mining]\ninternal_miner = true\n"
FORMS = {"rule only": RULE, "rule, then [mining]": RULE + "\n" + MINE, "[mining], then rule": MINE + "\n" + RULE,
         "[crosslink] slashforks = [] left in": "[crosslink]\nslashforks = []\n\n" + RULE, "[crosslink] line deleted": "[crosslink]\n\n" + RULE}
print("path:", path, "| folder exists:", os.path.isdir(os.path.dirname(path)), "| file there before:", os.path.exists(path))
for name, text in FORMS.items():
    for nl in ("\r\n", "\n"):
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text.replace("\n", nl))
        try:
            d = tomllib.load(open(path, "rb"))
            r = d["crosslink"]["slashforks"][0]
            res = "parses; rule %s; internal_miner %s" % ("complete" if (r["pow_activation_height"], r["bft_certificate_height"], len(r["terminated_finalizers"][0])) == (311040, 206950, 64) else "BROKEN", d.get("mining", {}).get("internal_miner"))
        except tomllib.TOMLDecodeError as e:
            res = "DOES NOT PARSE: %s" % e
        print("  %-36s %-4s %s" % (name, "CRLF" if nl == "\r\n" else "LF", res))
os.remove(path)
