#!/usr/bin/env python3
"""
Show what changed between two versions of a Frends Process: shapes, settings, flows and
Process-level fields. Layout (the diagram coordinates) is ignored unless --layout.

USAGE
  python3 process_diff.py old.json new.json             # Markdown report
  python3 process_diff.py old.json new.json --json      # the same as JSON
  python3 process_diff.py old.json new.json --layout    # also list moved shapes

Each file can be a Platform API export (frends-process-pull.sh), a Template export or a saved MCP
get_process_data result. To compare two tenant versions:
  bash scripts/frends-process-pull.sh --guid <guid> --version 12 --out v12.json
  bash scripts/frends-process-pull.sh --guid <guid> --version 13 --out v13.json
  python3 scripts/process_diff.py v12.json v13.json
Exit code 0 when nothing changed, 1 when something did, 2 on bad input. Values longer than 200
characters are shortened; use --full to print them whole.
"""
import argparse
import json
import sys
import xml.etree.ElementTree as ET

BPMN = "{http://www.omg.org/spec/BPMN/20100524/MODEL}"
DC = "{http://www.omg.org/spec/DD/20100524/DC}"
BPMNDI = "{http://www.omg.org/spec/BPMN/20100524/DI}"
TYPE_NAMES = {0: "Trigger", 1: "Task", 2: "Decision", 4: "Flow", 5: "Return", 6: "Throw",
              7: "Call Subprocess", 8: "Scope", 10: "Foreach", 11: "While", 12: "Code or Assign",
              13: "Scope start", 14: "Catch", 17: "Annotation", 18: "Unhandled-error hook",
              20: "Shared State", 21: "DMN", 22: "Schemas", 28: "Visual Data Mapper"}
PROCESS_FIELDS = ["Name", "Description", "TagString", "TriggersJson", "ManualTriggerJson",
                  "ProcessVariablesJson", "PromotedResultVariablesJson", "UsedTasksJson",
                  "UsedSubprocessesJson", "IsForMonitoringRule", "TargetFramework",
                  "PreserveReferencesAtCheckpoint"]


def load(path):
    with open(path, encoding="utf-8-sig") as f:
        data = json.load(f)
    if "bpmnXml" in data and "elementParametersJson" in data:  # MCP get_process_data
        ep = data.get("elementParametersJson")
        return {"Name": data.get("name"), "Bpmn": data.get("bpmnXml"),
                "ElementParameters": ep if isinstance(ep, str) else json.dumps(ep or []),
                "ProcessVariablesJson": json.dumps(data.get("processVariablesJson") or {}),
                "_source": "mcp"}
    if data.get("Processes"):
        return data["Processes"][0]
    tpl = data.get("ProcessTemplates")
    if tpl and isinstance((tpl[0].get("ProcessInfo") or {}).get("Process"), dict):
        return tpl[0]["ProcessInfo"]["Process"]
    raise ValueError(f"{path}: not a Process export, Template export or MCP get_process_data result")


def jfield(p, key):
    v = p.get(key)
    if isinstance(v, str):
        try:
            return json.loads(v) if v.strip() else None
        except json.JSONDecodeError:
            return v
    return v


def flatten(obj, path=""):
    """Flatten a Parameters tree to {dotted.path: value}; {mode, value} leaves become 'mode: value'."""
    out = {}
    if isinstance(obj, dict):
        if "mode" in obj and "value" in obj and not isinstance(obj["value"], (dict, list)):
            out[path] = f"{obj['mode']}: {obj['value']}"
            return out
        for k, v in obj.items():
            out.update(flatten(v, f"{path}.{k}" if path else str(k)))
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            out.update(flatten(v, f"{path}[{i}]"))
    else:
        out[path] = obj
    return out


def graph(p):
    root = ET.fromstring(p.get("Bpmn") or "<x/>")
    names, flows, bounds = {}, set(), {}
    for el in root.iter():
        if not el.tag.startswith(BPMN):
            if el.tag == BPMNDI + "BPMNShape":
                b = el.find(DC + "Bounds")
                if b is not None:
                    bounds[el.get("bpmnElement")] = tuple(round(float(b.get(k, 0))) for k in ("x", "y", "width", "height"))
            continue
        tag = el.tag[len(BPMN):]
        if tag == "sequenceFlow":
            flows.add((el.get("sourceRef"), el.get("targetRef")))
        elif el.get("id") and tag not in ("definitions", "process", "incoming", "outgoing"):
            names[el.get("id")] = el.get("name") or ""
    return names, flows, bounds


def shapes(p):
    ep = jfield(p, "ElementParameters") or []
    return {e.get("Id"): e for e in ep if isinstance(e, dict) and e.get("Id")}


def short(v, full):
    s = v if isinstance(v, str) else json.dumps(v, ensure_ascii=False)
    s = s.replace("\r\n", "\\n").replace("\n", "\\n")
    return s if full or len(s) <= 200 else s[:197] + "..."


def diff(old, new, layout=False):
    res = {"process": [], "added": [], "removed": [], "changed": [], "flows_added": [],
           "flows_removed": [], "moved": []}
    # An MCP result carries only the name and Process Variables of these fields.
    mcp = "mcp" in (old.get("_source"), new.get("_source"))
    for k in (["Name", "ProcessVariablesJson"] if mcp else PROCESS_FIELDS):
        a, b = jfield(old, k), jfield(new, k)
        if a == b:
            continue
        if isinstance(a, (dict, list)) and isinstance(b, (dict, list)):
            fa, fb = flatten(a), flatten(b)
            for path in sorted(set(fa) | set(fb)):
                if fa.get(path) != fb.get(path):
                    res["process"].append({"field": f"{k} {path}", "old": fa.get(path), "new": fb.get(path)})
        else:
            res["process"].append({"field": k, "old": a, "new": b})
    on, of, ob = graph(old)
    nn, nf, nb = graph(new)
    os_, ns = shapes(old), shapes(new)

    def label(sid, names, sh):
        nm = names.get(sid) or (sh.get(sid) or {}).get("Name") or ""
        t = TYPE_NAMES.get((sh.get(sid) or {}).get("Type"), "")
        return {"id": sid, "name": nm, "type": t}

    # Flows (Type 4) are listed under flows added and removed; a changed condition stays visible
    # under shapes changed.
    for sid in sorted(set(ns) - set(os_)):
        if ns[sid].get("Type") != 4:
            res["added"].append(label(sid, nn, ns))
    for sid in sorted(set(os_) - set(ns)):
        if os_[sid].get("Type") != 4:
            res["removed"].append(label(sid, on, os_))
    for sid in sorted(set(os_) & set(ns)):
        a, b = os_[sid], ns[sid]
        changes = []
        if (on.get(sid) or a.get("Name")) != (nn.get(sid) or b.get("Name")):
            changes.append({"path": "name", "old": on.get(sid) or a.get("Name"), "new": nn.get(sid) or b.get("Name")})
        if a.get("Type") != b.get("Type"):
            changes.append({"path": "type", "old": a.get("Type"), "new": b.get("Type")})
        for key in sorted(set(a) | set(b)):
            if key in ("Id", "Name", "Type", "Parameters"):
                continue
            if a.get(key) != b.get(key):
                changes.append({"path": key, "old": a.get(key), "new": b.get(key)})
        fa, fb = flatten(a.get("Parameters") or {}), flatten(b.get("Parameters") or {})
        for path in sorted(set(fa) | set(fb)):
            if fa.get(path) != fb.get(path):
                changes.append({"path": path, "old": fa.get(path), "new": fb.get(path)})
        if changes:
            res["changed"].append({**label(sid, nn, ns), "changes": changes})
    nm = lambda sid, names: f"{names.get(sid) or sid}"
    res["flows_added"] = [f"{nm(s, nn)} -> {nm(t, nn)}" for s, t in sorted(nf - of, key=str)]
    res["flows_removed"] = [f"{nm(s, on)} -> {nm(t, on)}" for s, t in sorted(of - nf, key=str)]
    if layout:
        for sid in sorted(set(ob) & set(nb)):
            if ob[sid] != nb[sid]:
                res["moved"].append({"id": sid, "name": nn.get(sid, ""), "old": ob[sid], "new": nb[sid]})
    return res


def markdown(res, old_name, new_name, full):
    out = [f"# Process diff: {old_name} -> {new_name}", ""]
    total = sum(len(v) for v in res.values())
    if not total:
        return "\n".join(out + ["No changes in shapes, settings, flows or Process fields."])
    if res["process"]:
        out += ["## Process", ""]
        for c in res["process"]:
            out.append(f"- {c['field']}: `{short(c['old'], full)}` -> `{short(c['new'], full)}`")
        out.append("")
    for key, title in (("added", "Shapes added"), ("removed", "Shapes removed")):
        if res[key]:
            out += [f"## {title}", ""] + [f"- {s['type'] or 'shape'} '{s['name']}' ({s['id']})" for s in res[key]] + [""]
    if res["changed"]:
        out += ["## Shapes changed", ""]
        for s in res["changed"]:
            out.append(f"### {s['type'] or 'shape'} '{s['name']}' ({s['id']})")
            for c in s["changes"]:
                out.append(f"- {c['path']}: `{short(c['old'], full)}` -> `{short(c['new'], full)}`")
            out.append("")
    for key, title in (("flows_added", "Flows added"), ("flows_removed", "Flows removed")):
        if res[key]:
            out += [f"## {title}", ""] + [f"- {f}" for f in res[key]] + [""]
    if res["moved"]:
        out += ["## Shapes moved (x, y, width, height)", ""] + \
               [f"- '{m['name']}' ({m['id']}): {m['old']} -> {m['new']}" for m in res["moved"]] + [""]
    return "\n".join(out).rstrip() + "\n"


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.strip().splitlines()[0])
    ap.add_argument("old")
    ap.add_argument("new")
    ap.add_argument("--json", action="store_true", help="print JSON instead of Markdown")
    ap.add_argument("--layout", action="store_true", help="also list shapes whose position or size changed")
    ap.add_argument("--full", action="store_true", help="do not shorten long values")
    args = ap.parse_args(argv)
    try:
        old, new = load(args.old), load(args.new)
    except (OSError, ValueError, json.JSONDecodeError) as e:
        print(f"ERROR: {e}", file=sys.stderr)
        return 2
    res = diff(old, new, args.layout)
    if args.json:
        print(json.dumps(res, indent=2, ensure_ascii=False, default=str))
    else:
        print(markdown(res, f"{old.get('Name')} v{old.get('Version', '?')}",
                       f"{new.get('Name')} v{new.get('Version', '?')}", args.full))
    return 1 if any(res.values()) else 0


if __name__ == "__main__":
    raise SystemExit(main())
