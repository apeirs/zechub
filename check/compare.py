"""compare.py OUTPUT EXPECTED [--start]: is the output what the guide prints?"""
import json, sys
def lines(p):
    t = open(p, "rb").read()
    t = t.decode("utf-16") if t[:2] in (b"\xff\xfe", b"\xfe\xff") else t.decode("utf-8-sig")
    return "\n".join(x.rstrip() for x in t.replace("\r\n", "\n").split("\n")).strip()
a, b = lines(sys.argv[1]), lines(sys.argv[2]).rstrip(",")  # one printed reply is cut after a comma
if "--start" in sys.argv:
    print("EXACTLY the start printed in the guide" if a.startswith(b) else "same start, other spacing" if "".join(a.split()).startswith("".join(b.split())) else "DIFFERENT")
elif a == b:
    print("EXACTLY as printed in the guide")
else:
    try:
        x, y = json.loads(a), json.loads(b)
        print("same data, other spacing" if json.dumps(x) == json.dumps(y) else "DIFFERENT DATA")
    except ValueError:
        print("DIFFERENT")
