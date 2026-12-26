# Writes docs/API.md from the comments of spec.gmidl (the one description of GMUPnP's API). Run it after changing them:
#   python tools/make_api_docs.py
import os, re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SPEC = os.path.join(ROOT, "source", "GMUPnP_gml", "extensions", "GMUPnP", "source", "spec.gmidl")
lines = open(SPEC, encoding="utf-8").read().splitlines()

out = ["# GMUPnP API", "", "Written by `tools/make_api_docs.py` from the comments in `spec.gmidl`; edit those, not this file.", ""]
doc = []      # comment lines waiting for the item they describe
intro = True
i = 0
TYPES = {"int32": "Real", "bool": "Bool", "string": "String", "func": "Function", "gmval": "Struct or undefined"}


def flush_text():
    global doc
    text = " ".join(d.strip() for d in doc).strip()
    doc = []
    return text


def flush_block():
    """The comment lines as they are (lists keep their lines)."""
    global doc
    t = [d[1:] if d.startswith(" ") else d for d in doc]
    doc = []
    return t


while i < len(lines):
    t = lines[i].strip()
    i += 1
    if t.startswith("// ----"):
        if intro and doc:
            out += [l if l.strip() else "" for l in flush_block()] + [""]
            intro = False
        doc = []
        # a section title: the next line, then a closing ---- line
        if i < len(lines) and lines[i].strip().startswith("//") and not lines[i].strip().startswith("// ----"):
            out += ["## " + lines[i].strip()[2:].strip(), ""]
            i += 2
        continue
    if t.startswith("//"):
        doc.append(t[2:])
        continue
    if t == "" and intro and doc:
        doc.append("")
        continue
    m = re.match(r"enum (\w+)", t)
    if m:
        text = flush_text()
        out += ["### enum " + m.group(1), ""] + ([text, ""] if text else []) + ["| Name | Value | Meaning |", "|---|---|---|"]
        while not lines[i].strip().startswith("}"):
            e = re.match(r"\s*(\w+)\s*=\s*(-?\d+),?\s*(?://\s*(.*))?", lines[i])
            if e:
                out.append("| `%s.%s` | %s | %s |" % (m.group(1), e.group(1), e.group(2), e.group(3) or ""))
            i += 1
        out.append("")
        continue
    m = re.match(r"class `\[\[(\w+)\]\]`", t)
    if m:
        text = flush_text()
        out += ["### struct " + m.group(1), ""] + ([text, ""] if text else []) + ["| Field | Type | Meaning |", "|---|---|---|"]
        fdoc = []
        while not lines[i].strip().startswith("}"):
            s = lines[i].strip()
            if s.startswith("//"):
                fdoc.append(s[2:].strip())
            p = re.search(r"property (\w+) : (\w+)", s)
            if p:
                h = re.search(r"type_hint = `([^`]+)`", s)
                ty = h.group(1) if h else TYPES.get(p.group(2), p.group(2))
                out.append("| `%s` | %s | %s |" % (p.group(1), ty, " ".join(fdoc)))
                fdoc = []
            i += 1
        out.append("")
        continue
    m = re.match(r"function (\w+)\((.*)\) : (\w+);", t)
    if m:
        block = flush_block()
        args = re.sub(r"\[type_hint = `[^`]+`\]\s*", "", m.group(2))
        args = ", ".join(a.split(":")[0].strip() for a in args.split(",") if a.strip())
        out += ["### " + m.group(1) + "(" + args + ")", ""]
        out += ["- " + b.strip()[0:].strip() if b.startswith(" ") and not b.startswith("    ") else b for b in block]
        out += ["", "Returns: " + TYPES.get(m.group(3), m.group(3)) + ".", ""]
        continue
    if t.startswith("[") or t.startswith("module") or t.startswith("{") or t.startswith("}") or t == "":
        if t == "":
            doc = [] if not intro else doc
        continue

os.makedirs(os.path.join(ROOT, "docs"), exist_ok=True)
with open(os.path.join(ROOT, "docs", "API.md"), "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(out).rstrip() + "\n")
print("docs/API.md: %d functions" % sum(1 for l in out if l.startswith("### upnp_")))
