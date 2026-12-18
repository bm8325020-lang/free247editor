"""Linha de comando.
    python -m frontend.interface "cadeira de madeira velha" --estilo ps1 --faces 3000
    python -m frontend.interface --historico"""
import argparse
import json

from backend import banco


def main():
    p = argparse.ArgumentParser(description="Gera um modelo 3D (GLB) a partir de texto.")
    p.add_argument("texto", nargs="?")
    p.add_argument("--motor", default="triposr", choices=["triposr", "triposg", "trellis", "trellis2", "hunyuan3d"])
    p.add_argument("--estilo", default="jogo", choices=["jogo", "realista", "ps1", "cartoon"])
    p.add_argument("--faces", type=int, default=6000)
    p.add_argument("--altura", type=float, default=None, help="altura final em metros")
    p.add_argument("--semente", type=int, default=0)
    p.add_argument("--imagem", default=None, help="usar esta imagem/foto em vez de gerar pelo texto")
    p.add_argument("--historico", action="store_true")
    a = p.parse_args()
    if a.historico or not a.texto:
        for g in banco.listar(20):
            print(f"#{g['id']:>4} {g['status']:<10} {g['segundos'] or '-':>7}s {g['faces'] or '-':>6} faces  {g['texto']}")
        return
    from backend.generation_manager import Gerenciador
    r = Gerenciador().gerar_agora(a.texto, motor=a.motor, estilo=a.estilo, faces=a.faces, altura_m=a.altura, semente=a.semente, imagem=a.imagem)
    print(json.dumps({k: r[k] for k in ("id", "status", "segundos", "faces", "arquivo", "erro")}, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
