#!/bin/bash
# Gera com a nossa IA 3D (ia3d) as criaturas e os objetos de cenario do CASO 73.
# Uso: bash caso73/ferramentas/gerar_lote_ia3d.sh   (roda um por vez; ~1,5 min cada, so CPU)
cd "$(dirname "$0")/../../ia3d" && . .venv/bin/activate
gera() {  # nome altura faces "descricao"
  r=$(python -m frontend.interface "$4" --motor triposr --altura "$2" --faces "$3" --semente 3 2>/dev/null | tr -d '\n')
  arq=$(echo "$r" | sed -n 's/.*"arquivo": "\([^"]*\)".*/\1/p')
  if [ -n "$arq" ]; then cp "$arq" "../caso73/modelos/$1.glb"; echo "OK $1 <- $arq"; else echo "ERRO $1: $r"; fi
}
gera criatura_boca 2.1 20000 "emaciated hunched monster with huge gaping mouth full of long crooked teeth, rotting grey green skin, very long thin arms"
gera criatura_sorriso 2.1 20000 "thin tall monster with wide grin full of sharp teeth, pale purple drowned skin, sunken black eyes, long fingers"
gera criatura_esqueleto 2.1 20000 "skeletal crawling ghoul monster on all fours, grey yellow skin stretched over bones, open jaw with teeth"
gera criatura_rastejante 2.1 20000 "hunched creature made of raw red flesh, open mouth with rows of teeth, long clawed arms"
gera poste 5.2 4000 "old concrete street light pole with lamp arm"
gera fusca 1.5 8000 "old red volkswagen beetle car"
gera moto 1.1 6000 "red delivery motorcycle with box on back"
gera cadeira_balanco 1.0 5000 "cadeira de balanco de madeira velha"
gera oratorio 0.6 5000 "small wooden home altar cabinet with saint statues and candles"
gera filtro_barro 0.45 3000 "brazilian clay water filter, terracotta"
gera maquina_costura 0.85 6000 "antique sewing machine on wooden table with iron legs"
gera mesinha 0.45 3000 "small 1970s wooden coffee table"
echo FIM LOTE
