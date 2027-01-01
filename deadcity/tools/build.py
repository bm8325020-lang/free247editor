#!/usr/bin/env python3
"""Builds UltimoSinal.rbxl: project sources + asset packs -> generated map and models -> final place.

Needs a running `rustudio` editor reachable through the MCP client in $RUSTUDIO_CLIENT (a folder with mcp.py).
Usage: build.py WORK_PLACE OUT_PLACE unavailable_mesh_ids.json
"""
import json, os, re, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.environ["RUSTUDIO_CLIENT"])
import mcp
work, out, bad = sys.argv[1:4]
m = mcp.M()
def call(name, **a):
    r = m.call(name, **a)
    t = re.sub(r"\s+—\s+mcp:\d+", "", mcp.text(r))
    print(name, t[:2500])
    if r.get("isError"): sys.exit(1)
call("open_place", file=work, discard_changes=True)
call("run_luau", code=open(f"{here}/build_bodies.luau").read().replace("@BODIES@", open(f"{here}/characters/bodies.json").read()).replace("@PICTURES@", open(f"{here}/characters/pictures.json").read()), target="edit", timeout=60)
call("run_luau", code=open(f"{here}/build_models.luau").read(), target="edit", timeout=60)
core = open(f"{here}/build_map.luau").read().replace("@BAD_IDS@", " ".join(json.load(open(bad))))
decals = json.load(open(f"{here}/unavailable_decal_ids.json"))
town = open(f"{here}/build_town.luau").read()
for piece in ("camp", "opening"):
    town = town.replace(f"--@{piece.upper()}@", open(f"{here}/build_{piece}.luau").read())
core = core.replace("--@KIT@", open(f"{here}/build_kit.luau").read()).replace("--@TOWN@", town).replace("@BAD_DECALS@", " ".join(decals))
call("run_luau", code=core, target="edit", timeout=300)
call("run_luau", code='game.ServerStorage.Packs:Destroy() for _, d in game:GetDescendants() do if d.Name=="Packs" then d:Destroy() end end', target="edit", timeout=60)
call("run_luau", code=open(f"{here}/build_materials.luau").read(), target="edit", timeout=60)
call("save_place", file=out)
