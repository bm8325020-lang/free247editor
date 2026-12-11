"""Pesos salvos com o transformers 4.x -> nomes do transformers 5 (ViT e DINOv2).
O transformers 5 renomeou as camadas de atencao e de MLP; os checkpoints do TripoSR
e do Hunyuan3D ainda usam os nomes antigos."""
import re

import torch

_TROCAS = [
    (r"\.attention\.attention\.query\.", ".attention.q_proj."),
    (r"\.attention\.attention\.key\.", ".attention.k_proj."),
    (r"\.attention\.attention\.value\.", ".attention.v_proj."),
    (r"\.attention\.output\.dense\.", ".attention.o_proj."),
    (r"\.mlp\.fc1\.", ".mlp.up_proj."),
    (r"\.mlp\.fc2\.", ".mlp.down_proj."),
    (r"\.mlp\.weights_out\.", ".mlp.down_proj."),
]


def converter(ckpt: dict, alvo: dict) -> dict:
    novo = {}
    for k, v in ckpt.items():
        if k in alvo:
            novo[k] = v
            continue
        if ".mlp.weights_in." in k:      # SwiGLU fundido -> gate + up
            g, u = torch.chunk(v, 2, dim=0)
            for nome, parte in (("gate_proj", g), ("up_proj", u)):
                k2 = k.replace(".mlp.weights_in.", f".mlp.{nome}.")
                if k2 in alvo:
                    novo[k2] = parte
            continue
        k2 = k
        for a, b in _TROCAS:
            k2 = re.sub(a, b, k2)
        if k2 in alvo:
            novo[k2] = v
    faltando = [k for k in alvo if k not in novo]
    if faltando:
        raise RuntimeError(f"pesos sem correspondencia ({len(faltando)}): {faltando[:4]}")
    return novo
