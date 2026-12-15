"""Mundos (pacotes de cenas). Cada um define SHOTS, NO_HUD e GUIDE (o que o roteirista pode usar)."""
import importlib

WORLDS = {'livre': 'scenes_livre', 'farol': 'scenes_farol', 'apocalipse': 'scenes_apoc'}

def get(name):
    return importlib.import_module(WORLDS.get(name, 'scenes_farol'))
