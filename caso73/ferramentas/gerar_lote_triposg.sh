#!/bin/bash
# Gera com a ia3d (motor TripoSG, MIT) as criaturas e objetos do CASO 73 com forma detalhada.
# Uso: bash caso73/ferramentas/gerar_lote_triposg.sh [nome ...]   (sem nome = todos)
# ~5-7 min cada, so CPU. Um por vez (o TripoSG usa ~10 GB de RAM).
cd "$(dirname "$0")/../../ia3d" && . .venv/bin/activate
declare -A ALT FAC DESC
def() { ALT[$1]=$2; FAC[$1]=$3; DESC[$1]=$4; ORDEM+=("$1"); }
# criaturas QUASE HUMANAS: gente comum com uma coisa errada (mete mais medo que monstro)
def criatura_rastejante 1.7 20000 "pale thin woman in dirty white nightgown standing hunched, long black hair covering her face, arms too long reaching her knees, barefoot"
def criatura_boca 2.2 20000 "very tall thin pale man in old brown 1970s suit, arms too long, mouth stretched too wide open, empty black eyes"
def criatura_sorriso 1.8 20000 "ordinary middle aged man in white shirt and grey pants standing still, unnaturally wide smile with too many teeth, eyes too far apart"
def criatura_esqueleto 1.9 20000 "emaciated grey naked man standing hunched, skin tight over ribs, head tilted sideways, sunken eyeless face"
def poste 7.5 6000 "brazilian grey concrete utility pole with crossarm and street lamp arm"
def abajur 1.6 4000 "1970s floor lamp with fabric lampshade and wooden pole"
def guarda_roupa 1.9 5000 "old 1970s brown wooden wardrobe with two doors"
def cama_casal 0.9 5000 "old wooden double bed with white sheets and headboard"
def comoda 0.9 4000 "small old wooden nightstand with drawers"
[ $# -gt 0 ] && ORDEM=("$@")
for n in "${ORDEM[@]}"; do
  r=$(python -m frontend.interface "${DESC[$n]}" --motor triposg --altura "${ALT[$n]}" --faces "${FAC[$n]}" --semente 3 2>/dev/null | tr -d '\n')
  arq=$(echo "$r" | sed -n 's/.*"arquivo": "\([^"]*\)".*/\1/p')
  if [ -n "$arq" ]; then
    cp "$arq" "../caso73/modelos/$n.glb"; echo "OK $n <- $arq"
  else
    echo "ERRO $n: $r"
  fi
done
echo FIM LOTE
