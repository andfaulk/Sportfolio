"""Generates data/legacy_tree.json (the branching Legacy Tree).

Edit names, effects and costs here, then run:
    python tools/gen_legacy_tree.py

Layout: a central "Rookie" hub with a ring of global nodes, one branch per
sport radiating outward, and "crossover" nodes between neighbouring branches
that need both sports' branches open. Positions are in tree units (the view
pans and zooms, so the scale is arbitrary).
"""
import json
import math
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "data" / "legacy_tree.json"

# Branch direction (degrees, 0 = right, 90 = down) for each sport.
SPORTS = {
    "baseball": {
        "angle": 210, "name": "Baseball",
        "root": "Cage Rat",
        "train": ["Batting Practice", "Film Study", "Five-Tool Player"],
        "biz": ["Bobblehead Night", "Fan Club", "Franchise Face"],
        "legacy": ["Scouting Network", "Legacy Fans", "Varsity Letter"],
    },
    "golf": {
        "angle": 330, "name": "Golf",
        "root": "Range Regular",
        "train": ["Putting Drills", "Caddie Wisdom", "Ice in the Veins"],
        "biz": ["Country Club Pass", "Gallery Following", "Green Jacket Money"],
        "legacy": ["Pro-Am Invitations", "Old Money Fans", "Junior Champion"],
    },
    "curling": {
        "angle": 90, "name": "Curling",
        "root": "Hurry Hard",
        "train": ["Sweeping Cardio", "Reading the Ice", "Hammer Throw"],
        "biz": ["Pants Sponsorship", "Bonspiel Fame", "Granite Empire"],
        "legacy": ["Club Connections", "Lifelong Curlers", "Junior Rink"],
    },
}

HUB_RING = [  # angle, id, name, desc, effect, value, cost
    (210, "hub_reps", "Quick Learner", "+15% reps in every sport.", "reps_mult", 0.15, 1),
    (270, "hub_money", "Fame Engine", "+15% money from every sport.", "money_mult", 0.15, 1),
    (330, "hub_fans", "Crowd Magnet", "+15% fans from every win.", "fans_mult", 0.15, 1),
    (30, "hub_couch", "Comfy Couch", "+2 hours of offline earnings.", "offline_cap", 2, 2),
    (90, "hub_celeb", "Celebrity", "New sports start with double the celebrity bump.", "celebrity", 1.0, 2),
    (150, "hub_bargain", "Garage Sale Finds", "New sports cost 25% less to unlock.", "unlock_cost", 0.25, 2),
]

# Big global nodes between branches; need both neighbouring branches open.
CROSS = [  # angle, id, name, desc, effect, value, cost, (branch a, branch b)
    (270, "x_bb_golf", "Two-Sport Star", "+50% money from every sport.", "money_mult", 0.5, 8, ("baseball", "golf")),
    (30, "x_golf_curl", "Country Club Curler", "+50% reps in every sport.", "reps_mult", 0.5, 8, ("golf", "curling")),
    (150, "x_curl_bb", "Seventh-Inning Sweep", "+50% fans from every win.", "fans_mult", 0.5, 8, ("curling", "baseball")),
]


def polar(angle_deg, r, perp=0.0):
    a = math.radians(angle_deg)
    d = (math.cos(a), math.sin(a))
    p = (-d[1], d[0])
    return [round(d[0] * r + p[0] * perp, 1), round(d[1] * r + p[1] * perp, 1)]


nodes = []


COST_MULT = 2.5  # global tuning knob for every node's Legacy cost


def add(**kw):
    kw["cost"] = int(round(kw["cost"] * COST_MULT))
    kw.setdefault("sport", "")
    kw.setdefault("requires", [])
    kw.setdefault("links", [])
    nodes.append(kw)
    return kw["id"]


add(id="rookie", name="Rookie", desc="Where every legend starts.", branch="hub",
    pos=[0, 0], cost=0, effect="none", value=0, kind="start")

for angle, nid, name, desc, effect, value, cost in HUB_RING:
    add(id=nid, name=name, desc=desc, branch="hub", pos=polar(angle, 90),
        cost=cost, effect=effect, value=value, kind="small", links=["rookie"])
# Link the ring.
ring_ids = [h[1] for h in HUB_RING]
for i, nid in enumerate(ring_ids):
    nxt = ring_ids[(i + 1) % len(ring_ids)]
    next(n for n in nodes if n["id"] == nid)["links"].append(nxt)

hub_by_angle = {h[0]: h[1] for h in HUB_RING}

for sid, s in SPORTS.items():
    ang = s["angle"]
    nm = s["name"]
    root = add(id=f"{sid}_root", name=s["root"], branch=sid, sport=sid, kind="root",
               desc=f"Open the {nm} branch. +25% {nm} reps. Unlocks {nm} if you don't own it yet.",
               pos=polar(ang, 190), cost=1, effect="reps_mult", value=0.25,
               links=[hub_by_angle[ang]])
    # Training path: reps, win chance, keystone.
    t = s["train"]
    t1 = add(id=f"{sid}_t1", name=t[0], branch=sid, sport=sid, kind="small", desc=f"+30% {nm} reps.",
             pos=polar(ang, 270, -70), cost=2, effect="reps_mult", value=0.3, links=[root])
    t2 = add(id=f"{sid}_t2", name=t[1], branch=sid, sport=sid, kind="small", desc=f"+5% {nm} win chance.",
             pos=polar(ang, 350, -110), cost=4, effect="win_bonus", value=0.05, links=[t1])
    add(id=f"{sid}_t3", name=t[2], branch=sid, sport=sid, kind="keystone", desc=f"x2 {nm} reps and +5% win chance.",
        pos=polar(ang, 440, -140), cost=10, effect="reps_mult", value=1.0, extra={"win_bonus": 0.05}, links=[t2])
    # Business path: money, fans, keystone.
    b = s["biz"]
    b1 = add(id=f"{sid}_b1", name=b[0], branch=sid, sport=sid, kind="small", desc=f"+30% {nm} income.",
             pos=polar(ang, 270, 70), cost=2, effect="money_mult", value=0.3, links=[root])
    b2 = add(id=f"{sid}_b2", name=b[1], branch=sid, sport=sid, kind="small", desc=f"+30% {nm} fans per win.",
             pos=polar(ang, 350, 110), cost=4, effect="fans_mult", value=0.3, links=[b1])
    add(id=f"{sid}_b3", name=b[2], branch=sid, sport=sid, kind="keystone", desc=f"x2 {nm} income and +50% fans.",
        pos=polar(ang, 440, 140), cost=10, effect="money_mult", value=1.0, extra={"fans_mult": 0.5}, links=[b2])
    # Legacy path (middle): makes retiring from this sport better.
    lg = s["legacy"]
    l1 = add(id=f"{sid}_l1", name=lg[0], branch=sid, sport=sid, kind="small", desc=f"{nm} venue climbs cost 30% less.",
             pos=polar(ang, 300), cost=3, effect="venue_cost", value=0.3, links=[root, t1, b1])
    l2 = add(id=f"{sid}_l2", name=lg[1], branch=sid, sport=sid, kind="small", desc=f"Half as many {nm} casual fans fade when you retire.",
             pos=polar(ang, 400), cost=5, effect="fade_reduce", value=0.5, links=[l1])
    add(id=f"{sid}_l3", name=lg[2], branch=sid, sport=sid, kind="keystone",
        desc=f"After retiring from {nm}, restart at High School instead of the Backyard.",
        pos=polar(ang, 500), cost=12, effect="head_start", value=1, links=[l2])

for angle, nid, name, desc, effect, value, cost, (a, b) in CROSS:
    add(id=nid, name=name, desc=desc + f" Needs the {SPORTS[a]['name']} and {SPORTS[b]['name']} branches.",
        branch="cross", pos=polar(angle, 260), cost=cost, effect=effect, value=value,
        kind="keystone", requires=[a, b], links=[hub_by_angle[angle], f"{a}_root", f"{b}_root"])

doc = {
    "_comment": "Generated by tools/gen_legacy_tree.py. Links are undirected. A node can be bought when its branch is open, "
                "every branch in 'requires' is open, and it links to a node you own. 'sport' scopes the effect to one sport; "
                "empty means every sport. 'extra' holds additional effects on the same node.",
    "nodes": nodes,
}
OUT.write_text(json.dumps(doc, indent=1), encoding="utf-8")
print(f"Wrote {len(nodes)} nodes to {OUT}")
