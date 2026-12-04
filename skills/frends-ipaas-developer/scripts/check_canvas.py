#!/usr/bin/env python3
"""Check sequence-flow integrity and canvas layout of Frends Process exports.

Usage: python3 check_canvas.py export.json [export.json ...] [--quiet]

Reads a Platform API export (the proprietary full-Process JSON: BPMN in Processes[0].Bpmn,
ElementParameters as a JSON string) or a saved MCP get_process_data result (bpmnXml,
elementParametersJson), also when it is wrapped in an MCP content list
([{"type": "text", "text": "<json>"}]), and reports, per file:

Integrity
  I1 sequence flow refs that do not resolve, or cross a container boundary
  I2 incoming/outgoing lists that disagree with the sequenceFlow elements
  I3 flow nodes without an ElementParameters entry, and entries without a BPMN element
     (globalErrorHandler excepted; plain sequence flows need no entry)
  I4 non-terminal nodes without an outgoing flow (terminal: endEvent, intermediateThrowEvent)
  I5 nodes unreachable from a start event of their container
  I6 gateways with fewer than two outgoing flows, or without a default flow
  I7 exception-handler rules for every subProcess with a Catch among its targets
  I8 semantic elements without a DI shape/edge, and DI entries without a semantic element

Layout (geometry from BPMNShape/BPMNEdge; labels are not checked)
  L1 edge segments passing through an unrelated shape. Unrelated = not the edge's source or
     target and not a container that holds the edge. Touching a boundary is allowed (2 px).
  L2 diagonal segments (both dx and dy larger than 1 px) on sequence flows and associations
  L3 edge endpoints not on the boundary of their source/target (rectangle for tasks and
     containers, circle for events, diamond for gateways; 2 px tolerance)
  L4 shapes not fully inside their parent container
  L5 overlapping sibling shapes (same parent, text annotations excluded)
  L6 annotations overlapping a shape, another annotation or a sequence-flow segment, and
     association segments passing through a shape other than their own source
  L7 lanes. The lane y of the top level and of each container is the centre y of its topmost
     start event; a container in a chain counts at its own lane y, so a nested lane that does
     not line up with the lane around it is reported. Top level: the main flow from the
     trigger, taking at each step the outgoing flow closest to the lane (Throws last, ties:
     leftmost);
     every node on it off the lane (> 2 px) is reported. Containers: the same walk, stopped
     where the flow first steps off the lane (decision trees in a scope may step down;
     a nested container off the lane is still reported).
     Gaps (left edge minus right edge of the previous node) outside 45..120 px are reported.

Exit code 0 when every count is zero, 1 otherwise.
"""
import json
import sys
import xml.etree.ElementTree as ET
from collections import defaultdict

NS = {
    "bpmn2": "http://www.omg.org/spec/BPMN/20100524/MODEL",
    "bpmndi": "http://www.omg.org/spec/BPMN/20100524/DI",
    "dc": "http://www.omg.org/spec/DD/20100524/DC",
    "di": "http://www.omg.org/spec/DD/20100524/DI",
}
B = "{%s}" % NS["bpmn2"]
TOL = 2
GAP_MIN, GAP_MAX = 45, 120
NON_NODES = {"sequenceFlow", "textAnnotation", "association", "incoming", "outgoing",
             "standardLoopCharacteristics", "multiInstanceLoopCharacteristics",
             "signalEventDefinition", "errorEventDefinition", "conditionExpression", "text"}
TERMINAL = {"endEvent", "intermediateThrowEvent"}
CATEGORIES = [
    ("I", "integrity issues"),
    ("L1", "edge through unrelated shape"),
    ("L2", "diagonal segment"),
    ("L3", "endpoint off boundary"),
    ("L4", "shape outside parent"),
    ("L5", "overlapping siblings"),
    ("L6", "annotation overlap"),
    ("L7", "lane y / gap"),
]


def unwrap(doc):
    """The process document inside an MCP tool result: a content list or {"content": [...]}
    holding the JSON as text. A plain document is returned as it is."""
    if isinstance(doc, dict) and isinstance(doc.get("content"), list):
        doc = doc["content"]
    if isinstance(doc, list):
        for item in doc:
            if isinstance(item, dict) and isinstance(item.get("text"), str):
                try:
                    inner = json.loads(item["text"])
                except ValueError:
                    continue
                if isinstance(inner, dict) and ("Processes" in inner or "bpmnXml" in inner):
                    return inner
        raise SystemExit("no Process export or get_process_data result in this MCP content list")
    return doc


def tag(el):
    return el.tag.split("}")[1]


class Model:
    def __init__(self, path):
        doc = unwrap(json.load(open(path, encoding="utf-8")))
        if "Processes" in doc:  # Platform API export
            p = doc["Processes"][0]
            self.name = p.get("Name", path)
            ep, bpmn = p["ElementParameters"], p["Bpmn"]
        else:  # MCP get_process_data result
            self.name = doc.get("name", path)
            ep, bpmn = doc["elementParametersJson"], doc["bpmnXml"]
        self.ep = json.loads(ep) if isinstance(ep, str) else ep
        self.root = ET.fromstring(bpmn)
        self.nodes = {}  # id -> (tag, parent id or None, name)
        self.flows = {}  # id -> (source, target, parent)
        self.annotations = {}
        self.associations = {}  # id -> (source, target)
        self.decl_in = defaultdict(list)
        self.decl_out = defaultdict(list)
        self.default = {}
        proc = self.root.find("bpmn2:process", NS)
        self._walk(proc, None)
        self.shapes = {}
        self.edges = {}
        self.di_ids = []
        for s in self.root.iter("{%s}BPMNShape" % NS["bpmndi"]):
            b = s.find("dc:Bounds", NS)
            self.shapes[s.get("bpmnElement")] = tuple(float(b.get(k)) for k in ("x", "y", "width", "height"))
            self.di_ids.append(s.get("bpmnElement"))
        for e in self.root.iter("{%s}BPMNEdge" % NS["bpmndi"]):
            self.edges[e.get("bpmnElement")] = [(float(w.get("x")), float(w.get("y"))) for w in e.findall("di:waypoint", NS)]
            self.di_ids.append(e.get("bpmnElement"))

    def _walk(self, el, parent):
        for c in el:
            t = tag(c)
            cid = c.get("id")
            if t == "sequenceFlow":
                self.flows[cid] = (c.get("sourceRef"), c.get("targetRef"), parent)
            elif t == "textAnnotation":
                self.annotations[cid] = (c.findtext("bpmn2:text", "", NS) or "").strip()
            elif t == "association":
                self.associations[cid] = (c.get("sourceRef"), c.get("targetRef"))
            elif t not in NON_NODES and cid:
                self.nodes[cid] = (t, parent, c.get("name"))
                for i in c.findall("bpmn2:incoming", NS):
                    self.decl_in[cid].append(i.text)
                for o in c.findall("bpmn2:outgoing", NS):
                    self.decl_out[cid].append(o.text)
                if c.get("default"):
                    self.default[cid] = c.get("default")
                if t == "subProcess":
                    self._walk(c, cid)

    def ancestors(self, nid):
        out = []
        p = self.nodes.get(nid, (None, None))[1]
        while p:
            out.append(p)
            p = self.nodes[p][1]
        return out

    def label(self, nid):
        n = self.nodes.get(nid)
        return f"{nid} ({n[2]})" if n and n[2] else nid


# ---------- geometry ----------

def seg_hits_rect(p, q, r, tol=TOL):
    """True when segment pq enters the interior of rectangle r shrunk by tol."""
    x, y, w, h = r
    x0, y0, x1, y1 = x + tol, y + tol, x + w - tol, y + h - tol
    if x1 <= x0 or y1 <= y0:
        return False
    (px, py), (qx, qy) = p, q
    t0, t1 = 0.0, 1.0
    dx, dy = qx - px, qy - py
    for pk, qk in ((-dx, px - x0), (dx, x1 - px), (-dy, py - y0), (dy, y1 - py)):
        if pk == 0:
            if qk <= 0:
                return False
        else:
            t = qk / pk
            if pk < 0:
                t0 = max(t0, t)
            else:
                t1 = min(t1, t)
            if t0 >= t1:
                return False
    return t1 - t0 > 1e-9


def rects_overlap(a, b, tol=0):
    return (a[0] + tol < b[0] + b[2] and b[0] + tol < a[0] + a[2]
            and a[1] + tol < b[1] + b[3] and b[1] + tol < a[1] + a[3])


def inside(child, parent):
    return (child[0] >= parent[0] and child[1] >= parent[1]
            and child[0] + child[2] <= parent[0] + parent[2]
            and child[1] + child[3] <= parent[1] + parent[3])


def on_boundary(pt, r, kind):
    x, y, w, h = r
    cx, cy = x + w / 2, y + h / 2
    px, py = pt
    if kind == "event":
        return abs(((px - cx) ** 2 + (py - cy) ** 2) ** 0.5 - w / 2) <= TOL
    if kind == "gateway":
        return abs(abs(px - cx) / (w / 2) + abs(py - cy) / (h / 2) - 1) * (w / 2) <= TOL
    inx = x - TOL <= px <= x + w + TOL
    iny = y - TOL <= py <= y + h + TOL
    on_v = (abs(px - x) <= TOL or abs(px - x - w) <= TOL) and iny
    on_h = (abs(py - y) <= TOL or abs(py - y - h) <= TOL) and inx
    return on_v or on_h


def kind_of(t):
    if t.endswith("Event"):
        return "event"
    if t.endswith("Gateway"):
        return "gateway"
    return "rect"


def fmt_pt(p):
    return f"({p[0]:g},{p[1]:g})"


# ---------- checks ----------

def check(path):
    m = Model(path)
    issues = {k: [] for k, _ in CATEGORIES}
    I = issues["I"]

    # I1, I2
    actual_in, actual_out = defaultdict(list), defaultdict(list)
    for f, (s, t, par) in m.flows.items():
        for end in (s, t):
            if end not in m.nodes:
                I.append(f"I1 {f}: reference {end} does not resolve")
        if s in m.nodes and t in m.nodes:
            ps, pt = m.nodes[s][1], m.nodes[t][1]
            if not (ps == pt == par):
                I.append(f"I1 {f}: {s} -> {t} crosses a container boundary")
        actual_in[t].append(f)
        actual_out[s].append(f)
    for n in m.nodes:
        if sorted(m.decl_in[n]) != sorted(actual_in[n]):
            I.append(f"I2 {m.label(n)}: <incoming> {m.decl_in[n]} vs flows {actual_in[n]}")
        if sorted(m.decl_out[n]) != sorted(actual_out[n]):
            I.append(f"I2 {m.label(n)}: <outgoing> {m.decl_out[n]} vs flows {actual_out[n]}")

    # I3
    ep_ids = {e["Id"] for e in m.ep}
    for n in m.nodes:
        if n not in ep_ids:
            I.append(f"I3 {m.label(n)}: no ElementParameters entry")
    for e in m.ep:
        if e["Id"] not in m.nodes and e["Id"] not in m.flows and e["Type"] != 18:
            I.append(f"I3 ElementParameters {e['Id']} has no BPMN element")

    # I4, I5, I6
    for n, (t, par, _) in m.nodes.items():
        if t not in TERMINAL and not actual_out[n]:
            I.append(f"I4 {m.label(n)} ({t}) has no outgoing flow")
        if t.endswith("Gateway"):
            if len(actual_out[n]) < 2:
                I.append(f"I6 {m.label(n)} has {len(actual_out[n])} outgoing flow(s)")
            if n not in m.default:
                I.append(f"I6 {m.label(n)} has no default flow")
            elif m.default[n] not in actual_out[n]:
                I.append(f"I6 {m.label(n)} default {m.default[n]} is not one of its flows")
    seen = set()
    stack = [n for n, (t, _, _) in m.nodes.items() if t == "startEvent"]
    while stack:
        n = stack.pop()
        if n in seen:
            continue
        seen.add(n)
        for f in actual_out[n]:
            stack.append(m.flows[f][1])
        if m.nodes[n][0] == "subProcess":
            stack += [c for c, (t, p, _) in m.nodes.items() if p == n and t == "startEvent"]
    for n in m.nodes:
        if n not in seen:
            I.append(f"I5 {m.label(n)} unreachable from a start event")
    containers = {n for n, (t, _, _) in m.nodes.items() if t == "subProcess"}
    for c in containers:
        starts = [n for n, (t, p, _) in m.nodes.items() if p == c and t == "startEvent"]
        if len(starts) != 1:
            I.append(f"I5 container {m.label(c)} has {len(starts)} start events")

    # I7 exception-handler rules
    for sp in containers:
        outs = m.decl_out[sp]
        targets = [m.flows[f][1] for f in outs if f in m.flows]
        kinds = [m.nodes[t][0] for t in targets if t in m.nodes]
        if "intermediateCatchEvent" not in kinds:
            continue
        lbl = m.label(sp)
        if len(outs) != 2 or sorted(kinds) != ["endEvent", "intermediateCatchEvent"]:
            I.append(f"I7 rule 1: {lbl} outgoing targets {kinds}")
            continue
        if kinds[0] != "intermediateCatchEvent":
            I.append(f"I7 rule 2: {lbl} lists the end event before the Catch")
        catch = targets[kinds.index("intermediateCatchEvent")]
        end = targets[kinds.index("endEvent")]
        co = actual_out[catch]
        if len(co) != 1:
            I.append(f"I7 rule 3: Catch {catch} has {len(co)} outgoing flows")
        else:
            nxt = m.flows[co[0]][1]
            no = actual_out[nxt]
            if len(no) != 1 or m.flows[no[0]][1] != end:
                I.append(f"I7 rule 3: catch branch node {m.label(nxt)} does not flow straight to {end}")

    # I8
    sem = set(m.nodes) | set(m.flows) | set(m.annotations) | set(m.associations)
    for n in sem:
        if n not in m.shapes and n not in m.edges:
            I.append(f"I8 {n} has no DI")
    for d in m.di_ids:
        if d not in sem and d != m.root.find("bpmn2:process", NS).get("id"):
            I.append(f"I8 DI entry for {d} has no semantic element")
    dup = [d for d in set(m.di_ids) if m.di_ids.count(d) > 1]
    for d in dup:
        I.append(f"I8 {d} has {m.di_ids.count(d)} DI entries")

    # ---------- layout ----------
    flow_nodes = [n for n in m.nodes if n in m.shapes]

    # L1, L2, L3 on sequence flows
    for f, (s, t, par) in m.flows.items():
        pts = m.edges.get(f)
        if not pts or s not in m.shapes or t not in m.shapes:
            continue
        related = {s, t} | set(m.ancestors(s)) | set(m.ancestors(t))
        hit = set()
        for p, q in zip(pts, pts[1:]):
            if abs(p[0] - q[0]) > 1 and abs(p[1] - q[1]) > 1:
                issues["L2"].append(f"{f} {m.label(s)} -> {m.label(t)}: {fmt_pt(p)}-{fmt_pt(q)}")
            for n in flow_nodes:
                if n not in related and n not in hit and seg_hits_rect(p, q, m.shapes[n]):
                    hit.add(n)
                    issues["L1"].append(f"{f} {m.label(s)} -> {m.label(t)}: segment {fmt_pt(p)}-{fmt_pt(q)} crosses {m.label(n)}")
        if not on_boundary(pts[0], m.shapes[s], kind_of(m.nodes[s][0])):
            issues["L3"].append(f"{f}: start {fmt_pt(pts[0])} not on {m.label(s)} {m.shapes[s]}")
        if not on_boundary(pts[-1], m.shapes[t], kind_of(m.nodes[t][0])):
            issues["L3"].append(f"{f}: end {fmt_pt(pts[-1])} not on {m.label(t)} {m.shapes[t]}")

    # associations: L3 endpoints, L6 crossings
    for a, (s, t) in m.associations.items():
        pts = m.edges.get(a)
        if not pts:
            continue
        ann = t if t in m.annotations else s
        node = s if ann == t else t
        if node in m.shapes and not on_boundary(pts[0], m.shapes[node], kind_of(m.nodes[node][0])):
            issues["L3"].append(f"{a}: start {fmt_pt(pts[0])} not on {m.label(node)}")
        if ann in m.shapes and not on_boundary(pts[-1], m.shapes[ann], "rect"):
            issues["L3"].append(f"{a}: end {fmt_pt(pts[-1])} not on {ann}")
        related = {node} | set(m.ancestors(node))
        for p, q in zip(pts, pts[1:]):
            if abs(p[0] - q[0]) > 1 and abs(p[1] - q[1]) > 1:
                issues["L2"].append(f"{a} (association): {fmt_pt(p)}-{fmt_pt(q)}")
            for n in flow_nodes:
                if n not in related and seg_hits_rect(p, q, m.shapes[n]):
                    issues["L6"].append(f"{a}: association segment {fmt_pt(p)}-{fmt_pt(q)} crosses {m.label(n)}")

    # L4, L5
    by_parent = defaultdict(list)
    for n in flow_nodes:
        par = m.nodes[n][1]
        by_parent[par].append(n)
        if par and par in m.shapes and not inside(m.shapes[n], m.shapes[par]):
            issues["L4"].append(f"{m.label(n)} {m.shapes[n]} not inside {m.label(par)} {m.shapes[par]}")
    for par, kids in by_parent.items():
        for i, a in enumerate(kids):
            for b in kids[i + 1:]:
                if rects_overlap(m.shapes[a], m.shapes[b]):
                    issues["L5"].append(f"{m.label(a)} {m.shapes[a]} overlaps {m.label(b)} {m.shapes[b]}")

    # L6 annotation boxes
    anns = [a for a in m.annotations if a in m.shapes]
    for i, a in enumerate(anns):
        ra = m.shapes[a]
        for n in flow_nodes:
            if rects_overlap(ra, m.shapes[n]):
                issues["L6"].append(f"{a} {ra} overlaps shape {m.label(n)}")
        for b in anns[i + 1:]:
            if rects_overlap(ra, m.shapes[b]):
                issues["L6"].append(f"{a} overlaps annotation {b}")
        for f, pts in m.edges.items():
            if f not in m.flows:
                continue
            if any(seg_hits_rect(p, q, ra) for p, q in zip(pts, pts[1:])):
                issues["L6"].append(f"{a} {ra} overlaps sequence flow {f}")

    # L7 lanes. The lane y of the top level and of every container is the centre y of its
    # topmost start event; a container counts at that y in the lane that holds it.
    # Top level: walk the main flow and report every node off the lane, plus gaps.
    # Containers: walk the straight lane from the start until the flow first steps off it
    # (decision trees inside scopes may step down by design); report gaps on that stretch and
    # report the container when its lane differs from the lane of the chain that enters it.
    lanes = []
    lane_of = {}
    for par in [None] + sorted(containers):
        starts = [n for n in by_parent.get(par, []) if m.nodes[n][0] == "startEvent"]
        if starts:
            starts.sort(key=lambda n: (m.shapes[n][1], m.shapes[n][0]))
            lane_of[par] = (starts[0], m.shapes[starts[0]][1] + m.shapes[starts[0]][3] / 2)
    cy = lambda n: lane_of[n][1] if n in lane_of else m.shapes[n][1] + m.shapes[n][3] / 2
    for par in [None] + sorted(containers):
        if par not in lane_of:
            continue
        first, lane = lane_of[par]
        where = m.label(par) if par else "top level"
        chain, n = [first], first
        while True:
            outs = [m.flows[f][1] for f in actual_out[n] if m.flows[f][1] in m.shapes]
            outs = [t for t in outs if t not in chain]
            if not outs:
                break
            outs.sort(key=lambda t: (m.nodes[t][0] == "intermediateThrowEvent", abs(cy(t) - lane), m.shapes[t][0]))
            nxt = outs[0]
            if par is not None and nxt not in containers and abs(cy(nxt) - lane) > TOL:
                break
            chain.append(nxt)
            n = nxt
        gaps = []
        for a, b in zip(chain, chain[1:]):
            g = m.shapes[b][0] - (m.shapes[a][0] + m.shapes[a][2])
            gaps.append(int(g))
            if g < GAP_MIN or g > GAP_MAX:
                issues["L7"].append(f"{where}: gap {g:g} px between {m.label(a)} and {m.label(b)}")
        for c in chain:
            if abs(cy(c) - lane) > TOL:
                what = "lane" if c in containers else "centre y"
                issues["L7"].append(f"{where}: {m.label(c)} {what} {cy(c):g} off lane {lane:g}")
        lanes.append((where, lane, len(chain), gaps))
    return m, issues, lanes


def main(argv):
    quiet = "--quiet" in argv
    paths = [a for a in argv if not a.startswith("--")]
    if not paths:
        print(__doc__)
        return 2
    rows, bad = [], False
    for path in paths:
        m, issues, lanes = check(path)
        counts = [len(issues[k]) for k, _ in CATEGORIES]
        bad |= any(counts)
        rows.append((path.rsplit("/", 1)[-1], counts))
        print(f"== {path}  [{m.name}]  nodes={len(m.nodes)} flows={len(m.flows)} annotations={len(m.annotations)}")
        if not quiet:
            for k, title in CATEGORIES:
                for line in issues[k]:
                    print(f"  {k:<2} {line}")
            for where, lane, n, gaps in lanes:
                print(f"  lane {where}: y={lane:g}, {n} nodes, gaps {gaps}")
    w = max(len(r[0]) for r in rows)
    print()
    print("file".ljust(w) + "".join(f"{k:>5}" for k, _ in CATEGORIES))
    for name, counts in rows:
        print(name.ljust(w) + "".join(f"{c:>5}" for c in counts))
    print("legend: " + "; ".join(f"{k} {t}" for k, t in CATEGORIES))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
