"""Servidor local: interface web + API. So biblioteca padrao do Python.
    python -m backend.server        -> http://localhost:8730"""
import json
import mimetypes
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

from backend import banco
from backend.generation_manager import Gerenciador, RAIZ

PORTA = 8730
_ger = None


class Tratador(BaseHTTPRequestHandler):
    def _json(self, obj, codigo=200):
        corpo = json.dumps(obj, ensure_ascii=False).encode()
        self.send_response(codigo)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(corpo)))
        self.end_headers()
        self.wfile.write(corpo)

    def do_GET(self):
        caminho = urlparse(self.path).path
        if caminho in ("/", "/index.html"):
            return self._arquivo(RAIZ / "frontend" / "index.html")
        if caminho == "/api/geracoes":
            return self._json(banco.listar())
        if caminho.startswith("/exports/"):
            alvo = (RAIZ / caminho.lstrip("/")).resolve()
            if (RAIZ / "exports").resolve() in alvo.parents and alvo.is_file():
                return self._arquivo(alvo)
        self._json({"erro": "nao encontrado"}, 404)

    def do_POST(self):
        if urlparse(self.path).path != "/api/gerar":
            return self._json({"erro": "nao encontrado"}, 404)
        n = int(self.headers.get("Content-Length", 0))
        try:
            dados = json.loads(self.rfile.read(n) or b"{}")
            texto = str(dados["texto"]).strip()[:300]
            assert texto
        except Exception:
            return self._json({"erro": "mande {\"texto\": \"...\"}"}, 400)
        id_ = _ger.pedir(texto, motor=dados.get("motor", "triposr"), estilo=dados.get("estilo", "realista"),
                         faces=int(dados.get("faces", 6000)), semente=int(dados.get("semente", 0)))
        self._json({"id": id_})

    def _arquivo(self, p: Path):
        dados = p.read_bytes()
        tipo = "model/gltf-binary" if p.suffix == ".glb" else (mimetypes.guess_type(p.name)[0] or "application/octet-stream")
        self.send_response(200)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(dados)))
        self.end_headers()
        self.wfile.write(dados)

    def log_message(self, *a):
        pass


def main():
    global _ger
    _ger = Gerenciador()
    print(f"IA 3D rodando em http://localhost:{PORTA}")
    ThreadingHTTPServer(("127.0.0.1", PORTA), Tratador).serve_forever()


if __name__ == "__main__":
    main()
