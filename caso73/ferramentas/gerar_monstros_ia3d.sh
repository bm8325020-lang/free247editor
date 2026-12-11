#!/bin/bash
# Os 4 monstros do susto, gerados pela nossa IA 3D: humanoides, de frente, corpo inteiro.
cd "$(dirname "$0")/../../ia3d" && . .venv/bin/activate
gera() {  # nome semente "descricao"
  r=$(python -m frontend.interface "$3" --motor triposr --altura 2.1 --faces 20000 --semente "$2" 2>/dev/null | tr -d '\n')
  arq=$(echo "$r" | sed -n 's/.*"arquivo": "\([^"]*\)".*/\1/p')
  if [ -n "$arq" ]; then cp "$arq" "../caso73/modelos/$1.glb"; echo "OK $1 <- $arq"; else echo "ERRO $1: $r"; fi
}
gera criatura_boca 5 "humanoid emaciated monster with huge gaping mouth full of crooked teeth, rotting grey green skin, very long thin arms"
gera criatura_sorriso 6 "tall thin humanoid monster with wide grin full of sharp teeth, pale purple drowned skin, sunken eyes, long fingers"
gera criatura_esqueleto 7 "humanoid skeletal ghoul monster, grey yellow skin stretched over ribs, open jaw with teeth, long claws"
gera criatura_rastejante 8 "hunched humanoid creature of raw red flesh, open mouth with rows of teeth, long clawed arms"
echo FIM MONSTROS
