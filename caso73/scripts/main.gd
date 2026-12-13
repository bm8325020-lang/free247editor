extends Node3D
## CASO 73 — prototipo: Prologo "Vem dormir aqui".
## Aviso inicial, menu, chegada na casa, pedir pizza no telefone de disco,
## relance no quintal, dinheiro que some, entregador e o primeiro susto forte.

const Casa := preload("res://scripts/casa.gd")
const Jogador := preload("res://scripts/jogador.gd")
const Hud := preload("res://scripts/hud.gd")
const Noite := preload("res://scripts/noite.gd")
const DiretorTerror := preload("res://scripts/terror/diretor_terror.gd")
const Perturbacao := preload("res://scripts/terror/perturbacao.gd")
const Presenca := preload("res://scripts/terror/presenca.gd")
const Memoria := preload("res://scripts/terror/memoria.gd")
const Cadeias := preload("res://scripts/terror/cadeias.gd")
const AudioTerror := preload("res://scripts/terror/audio_terror.gd")
const Descobertas := preload("res://scripts/terror/descobertas.gd")
const Analise := preload("res://scripts/terror/analise.gd")
const Dupla := preload("res://scripts/dupla.gd")
const Celular := preload("res://scripts/celular.gd")
const Pistas := preload("res://scripts/terror/pistas.gd")
const Medo := preload("res://scripts/terror/medo.gd")
const Sinais := preload("res://scripts/terror/sinais.gd")
const PortaSegurar := preload("res://scripts/terror/porta_segurar.gd")

var casa: Node3D
var noite: Node
# terror psicologico (scripts/terror/): diretor de tensao, objetos que mexem, presenca, audio
var terror: Node
var perturb: Node
var presenca: Node
var memoria: Node
var cadeias: Node
var medo: Node
var dupla: Node
var celular: Node
var pistas: Node
var sinais: Node
var porta_seg: Node
var audio_terror: Node
var chuva: Node
var descobertas: Node
var analise: Node
var ato_atual := 0              # 0 prologo, 1..3 atos, 4 forro (o diretor so age nos atos 1-3)
var _esperando_obj := false     # o jogador esta livre, atras de um objetivo
var jog: CharacterBody3D
var hud: CanvasLayer
var rafa: Node3D
var entregador: Node3D
var susto_rosto: Node3D
var susto_rostos: Array[Node3D] = []
var _rosto_ultimo := 0
var _rosto_forcado := -1   # so nos testes
var coisa_tv: Node3D
var chuveiro: AudioStreamPlayer3D
var diretor_ativo := false
var _eventos_usados: Array = []
var _ultimo_susto_ms := -100000
# Ato 3: a cacada
const COMODOS := ["sala", "cozinha", "corredor", "quarto", "banheiro", "cima", "salao"]
const _ENERGIA_COMODO := {"sala": 1.6, "cozinha": 0.85, "corredor": 0.6, "quarto": 0.75, "banheiro": 0.8, "cima": 0.6, "salao": 0.9}
const VEL_COISA := 1.15
var caca_ativa := false
var coisa_caca: Node3D
var luz_acesa := {}
var _versao_luzes := 0
var _caca_rota: Array[Vector3] = []
var _caca_recalc := 0.0
var _caca_espera := 0.0
var _caca_volta := 0.0
var _pego := false
var fita_extra_achada := false
var escondido := false
var lendo := false
var pia_livre := false          # depois do prologo a torneira abre e fecha quando quiser
var _som_torneira: AudioStreamPlayer3D
var recortes_lidos := {}   # indice -> true (nesta partida)

## Recortes de jornal de 1973 (opcionais). Jornal e nomes ficticios.
const RECORTES_TXT := [
	"12/04/1973. Moradores da Vila Esperança relatam pedras caindo dentro de uma casa da Rua 7, com portas e janelas fechadas. A polícia passou duas noites no local e não encontrou ninguém.",
	"19/04/1973. Roupas pegaram fogo dentro do guarda-roupa, sem fósforo nem fio por perto. A mãe diz que o fogo \"apareceu do nada\" e que a filha mais nova viu \"um homem alto\" na cozinha.",
	"24/04/1973. O pesquisador que acompanha o caso afirma que os fenômenos só acontecem com a menina de 11 anos em casa. \"Ela não faz nada. Alguma coisa faz por ela.\"",
	"02/05/1973. Um padre ficou quarenta minutos na casa. Saiu pálido e não quis falar com a reportagem. Vizinhos contam que as luzes da casa ficaram acesas a noite inteira.",
	"15/05/1973. A família deixou a casa da Rua 7. Na mudança, um vizinho fotografou a fachada: \"Na janela da sala tinha alguém.\" A casa já estava vazia.",
]
var _caca_perdeu := 0.0
var _esc_toque := false
var coisa_forro: Node3D
var _forro_caca := false

var amb_fora: AudioStreamPlayer
var amb_dentro: AudioStreamPlayer
var musica: AudioStreamPlayer
var tensao: AudioStreamPlayer
var perseguicao: AudioStreamPlayer
var geladeira: AudioStreamPlayer3D
var tv_som: AudioStreamPlayer3D
var _acao_pendente := ""
var _ultima_acao := ""
var _teste := ""
var camada_ui: Node = null   # onde a interface e desenhada (resolucao real); definido pela raiz


func _ready() -> void:
	randomize()
	_buses()
	casa = Casa.new()
	add_child(casa)
	casa.construir()
	jog = Jogador.new()
	add_child(jog)
	jog.interagiu.connect(_on_interagiu)
	hud = Hud.new()
	hud.filtro_pai = self
	(camada_ui if camada_ui != null else self).add_child(hud)
	hud.jogador = jog
	noite = Noite.new(self)
	add_child(noite)
	hud.lanterna_tocada.connect(noite.alternar_lanterna)
	hud.toque_tela.connect(_on_toque_esconderijo)
	jog.barulho.connect(noite.ouviu)
	_personagens()
	_sons()
	terror = DiretorTerror.new(self)
	add_child(terror)
	perturb = Perturbacao.new(self)
	add_child(perturb)
	presenca = Presenca.new(self)
	add_child(presenca)
	memoria = Memoria.new(self)
	add_child(memoria)
	cadeias = Cadeias.new(self)
	add_child(cadeias)
	audio_terror = AudioTerror.new(self)
	add_child(audio_terror)
	chuva = Chuva.new(self)
	add_child(chuva)
	chuva.ligar(amb_fora.stream, amb_dentro.stream)
	analise = Analise.new(self)
	add_child(analise)
	descobertas = Descobertas.new(self)
	add_child(descobertas)
	celular = Celular.new(self)
	add_child(celular)
	pistas = Pistas.new(self)
	add_child(pistas)
	dupla = Dupla.new(self)
	add_child(dupla)
	medo = Medo.new(self)
	add_child(medo)
	sinais = Sinais.new(self)
	add_child(sinais)
	porta_seg = PortaSegurar.new(self)
	add_child(porta_seg)
	hud.virar_tocado.connect(_virar_tras)
	hud.relatorio = analise.relatorio
	if OS.has_feature("web"):
		_teste = str(JavaScriptBridge.eval("window.location.hash", true)).trim_prefix("#")
	for a in OS.get_cmdline_user_args():
		_teste = a.trim_prefix("--")
	_iniciar()


func _iniciar() -> void:
	match _teste:
		"teste-susto":
			await _teste_susto()
		"teste-rafa":
			hud.preto(0.0)
			jog.controle = false
			jog.position = Vector3(4.3, 0, 3.9)
			jog.definir_direcao(48, -8)
			rafa.position = Vector3(1.3, 0, 0.8)
			await espera(1.0)
			print("TOUR 0")
			npc_andar(rafa, [Vector3(3.3, 0, 2.6)], 1.1)
			await espera(1.2)
			print("TOUR 1")
			await espera(2.5)
			print("TOUR 2")
			await espera(2.0)
		"teste-espia":
			# fica olhando cada vao de porta com a Coisa la
			hud.preto(0.0)
			var vistas := [[Vector3(4.25, 0, -3.6), Vector3(3.3, 1.6, -1.45)],
				[Vector3(2.0, 0, 3.4), Vector3(5.2, 1.6, 3.22)], [Vector3(2.4, 0, 2.6), Vector3(3.62, 1.6, -0.2)]]
			_espia_teste = true
			for k in 3:
				jog.position = vistas[k][0]
				await jog.virar_para(vistas[k][1], 0.01)
				_espiar(k)
				await espera(0.3)
				print("TOUR ", k)
				await espera(3.0)
				_espia.visible = false
			print("FIM ESPIA")
		"teste-sustos":
			# os 3 jeitos do susto forte, com captura no meio de cada um
			hud.preto(0.0)
			jog.position = Vector3(2.5, 0, 3.0)
			jog.definir_direcao(0)
			_susto_congela = 3.5
			var nk := int(OS.get_environment("CASO73_ROSTOS")) if OS.get_environment("CASO73_ROSTOS") != "" else 3
			for k in nk:
				_rosto_forcado = k if nk > 3 else k + 1
				await impacto_coisa(0 if nk > 3 else k)
				await espera(0.5)
				hud.preto(0.0)
				jog.definir_direcao(0)
			print("FIM SUSTOS")
		"teste-rosto":
			hud.preto(0.0)
			jog.position = Vector3(2.5, 0, 3.0)
			jog.definir_direcao(0)
			susto_rosto.visible = true
			susto_rosto.position = Vector3(0, -1.76, -0.62)
			PS1.tingir(susto_rosto, Color(0.8, 0.76, 0.74), 0.07)
			print("TOUR 0")
			await espera(3.0)
			susto_rosto.position = Vector3(0, -1.8, -1.4)
			print("TOUR 1")
			await espera(3.0)
		"teste-tour2":
			await _teste_tour2()
		"teste-truco-auto":
			_auto_toque()
			_amb_dentro(true)
			rafa.visible = true
			await _truco()
			print("FIM TRUCO")
		"teste-modelos":
			await _teste_modelos()
		"teste-tour":
			await _teste_tour()
		"teste-casa":
			hud.preto(0.0)
			jog.position = Vector3(2.5, 0, 3.6)
			jog.definir_direcao(150)
			_amb_dentro(true)
		"teste-ato1", "teste-ato1-auto":
			if _teste.ends_with("auto"):
				Engine.time_scale = 3.0
				_auto_toque()
			hud.preto(1.0)
			await ato1()
			await final_ato1()
		"teste-ato2", "teste-ato2-auto":
			if _teste.ends_with("auto"):
				Engine.time_scale = 3.0
				_auto_toque()
			hud.preto(1.0)
			_estado_pos_ato1()
			await ato2()
			await final_parcial("FIM DO ATO 2", "O ATO 3 VEM AÍ  —  A MADRUGADA")
		"teste-vizinha-tour":
			hud.preto(0.0)
			_estado_pos_ato2()
			luz_geral(false)
			jog.controle = false
			jog.lanterna.visible = true
			casa.moto.visible = true
			rafa.visible = true
			rafa.position = casa.rafa_rua.position
			npc_virar_para(rafa, Vector3(13.6, 0, 9.0), 0.05)
			casa.porta_viz.rotation_degrees.y = 80.0
			casa.porta_quarto_viz.rotation_degrees.y = 80.0
			casa.portao_viz.rotation_degrees.y = -95.0
			_amb_dentro(false)
			var vistas := [
				[Vector3(8.5, 0, 12.5), Vector3(12.6, 1.4, 13.4)],     # rua: Rafa, moto, casas
				[Vector3(8.0, 0, 15.0), Vector3(12.0, 1.5, 6.0)],      # frente da casa da vizinha
				[Vector3(12.6, 0, 1.6), Vector3(9.4, 1.4, 2.0)],       # sala: parede de fotos
				[Vector3(10.4, 0, 3.6), Vector3(12.8, 0.6, 2.5)],      # sala: velas e jornais
				[Vector3(14.4, 0, 1.6), Vector3(15.2, 1.6, 4.4)],      # cozinha: janela
				[Vector3(11.0, 0, -4.0), Vector3(9.85, 1.1, -5.55)],   # quarto: ela no canto
				[Vector3(1.0, 0, 13.0), Vector3(-2.75, 0.8, 17.25)],   # rua: o Fusca
				[Vector3(14.0, 0, -2.6), Vector3(16.1, 0.6, -5.45)],   # quartinho: maquina de costura
			]
			for i in vistas.size():
				casa.vulto_viz.visible = i == 4
				jog.position = vistas[i][0]
				await get_tree().physics_frame
				await jog.virar_para(vistas[i][1], 0.05)
				await espera(1.5)
				print("TOUR ", i)
				await espera(2.0)
		"teste-ala-tour":
			hud.preto(0.0)
			jog.controle = false
			jog.lanterna.visible = true
			_amb_dentro(true)
			luz_geral(false)
			var y2: float = casa.Y2
			# fisica: anda da sala pela passagem ate o salao e a biblioteca
			jog.position = Vector3(2.4, 0.05, 2.0)
			await get_tree().physics_frame
			await jog.andar_ate(Vector3(1.4, 0, 1.6), 2.2)
			await jog.andar_ate(Vector3(1.4, 0, 0.95), 2.2)
			await jog.andar_ate(Vector3(0.6, 0, 0.6), 2.2)
			await jog.andar_ate(Vector3(-1.5, 0, 0.6), 2.2)
			print("ALA passou x=", snappedf(jog.global_position.x, 0.01), " zona=", _zona(jog.global_position))
			await jog.andar_ate(Vector3(-5.5, 0, 2.25), 2.2)
			await jog.andar_ate(Vector3(-10.5, 0, 2.6), 2.2)
			print("ALA biblioteca x=", snappedf(jog.global_position.x, 0.01), " zona=", _zona(jog.global_position))
			jog.lanterna.light_energy = 3.0
			var vistas_a := [
				[Vector3(0.9, 0, 0.6), Vector3(-5.0, 1.3, 2.4)],            # da sala para o salao
				[Vector3(-0.8, 0, 3.8), Vector3(-6.0, 1.2, 1.0)],           # salao, canto da frente
				[Vector3(-7.4, 0, 1.0), Vector3(-1.0, 1.3, 3.0)],           # salao, do outro lado
				[Vector3(-7.4, 0, 2.25), Vector3(-12.0, 1.2, 2.0)],         # pela passagem, biblioteca
				[Vector3(-12.0, 0, 3.8), Vector3(-9.5, 1.0, 1.2)],          # biblioteca, a mesa
				[Vector3(-4.2, 0, 0.9), Vector3(-4.2, 1.0, -4.5)],          # passagem para os hospedes
				[Vector3(-1.0, 0, -0.8), Vector3(-5.5, 0.8, -4.8)],         # hospedes
				[Vector3(-0.5, y2, 0.7), Vector3(-12.0, y2 + 1.4, 0.7)],    # corredor de cima, olhando para o oratorio
				[Vector3(-4.55, y2, 0.8), Vector3(-4.0, y2 + 0.8, 4.2)],    # suite, pela porta
				[Vector3(-10.05, y2, 0.8), Vector3(-11.8, y2 + 0.5, 3.6)],  # quarto de crianca, pela porta
				[Vector3(-4.0, 0, 14.0), Vector3(-6.0, 3.5, 4.5)],          # fachada da ala vista da rua
				[Vector3(-12.0, 0, 8.0), Vector3(-2.0, 2.0, 4.5)],          # fachada, do quintal
			]
			var de_vista := int(OS.get_environment("CASO73_DE")) if OS.get_environment("CASO73_DE") != "" else 0
			for i in range(de_vista, vistas_a.size()):
				_amb_dentro(i < 10)
				jog.position = vistas_a[i][0]
				await get_tree().physics_frame
				await jog.virar_para(vistas_a[i][1], 0.05)
				await espera(1.0)
				print("TOUR ", i)
				var pasta := OS.get_environment("CASO73_SHOT")
				if pasta != "":
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/v%02d.png" % [pasta, i])
				await espera(0.5)
		"teste-tanque":
			hud.preto(0.0)
			jog.controle = false
			jog.lanterna.visible = true
			jog.lanterna.light_energy = 2.0
			casa.fita2.visible = true
			jog.lanterna.visible = OS.get_environment("CASO73_VULTO") == ""
			luz_geral(true)
			var D := OS.get_environment("CASO73_SHOT")
			casa.vulto_quintal.visible = OS.get_environment("CASO73_VULTO") != ""
			var vt := [[Vector3(7.3, 0, -0.2), Vector3(8.55, 0.7, -0.6)], [Vector3(6.1, 0, 1.2), Vector3(6.12, 0.98, 0.4)],
				[Vector3(6.6, 0, 0.9), Vector3(7.0, 1.08, 0.2)], [Vector3(7.0, 0, 1.4), Vector3(7.05, 1.45, -2.0)]]
			for i in vt.size():
				jog.position = vt[i][0]
				await get_tree().physics_frame
				await jog.virar_para(vt[i][1], 0.05)
				await espera(0.8)
				if D != "":
					await RenderingServer.frame_post_draw
					get_tree().root.get_texture().get_image().save_png("%s/tanque%d.png" % [D, i])
			get_tree().quit()
		"teste-rafa-olha":
			hud.preto(0.0)
			jog.controle = false
			_amb_dentro(true)
			rafa.visible = true
			rafa.position = Vector3(2.4, 0, 2.9)
			rafa.rotation_degrees = Vector3.ZERO
			npc_virar_para(rafa, Vector3(2.4, 0, 0.0), 0.05)
			var D2 := OS.get_environment("CASO73_SHOT")
			var vr := [Vector3(1.4, 0, 1.6), Vector3(3.6, 0, 1.8)]
			for i in vr.size():
				jog.position = vr[i]
				await get_tree().physics_frame
				await jog.virar_para(rafa.position + Vector3(0, 1.5, 0), 0.05)
				await espera(1.8)
				if D2 != "":
					await RenderingServer.frame_post_draw
					get_tree().root.get_texture().get_image().save_png("%s/olha%d.png" % [D2, i])
			get_tree().quit()
		"teste-fone":
			hud.preto(0.0)
			jog.controle = false
			rafa.visible = false
			jog.position = Vector3(1.3, 0, 3.6)
			await get_tree().physics_frame
			await jog.virar_para(Vector3(0.4, 0.8, 3.95), 0.05)
			var D3 := OS.get_environment("CASO73_SHOT")
			await espera(0.6)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/fone0.png" % D3)
			await fone_ouvido(true)
			await espera(0.4)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/fone1.png" % D3)
			await fone_ouvido(false)
			await espera(0.4)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/fone2.png" % D3)
			get_tree().quit()
		"teste-pausa":
			hud.preto(0.0)
			jog.position = Vector3(3.8, 0, 3.8)
			await espera(0.5)
			hud.pausar()
			await get_tree().create_timer(0.5, true).timeout
			if OS.get_environment("CASO73_SHOT") != "":
				await RenderingServer.frame_post_draw
				get_tree().root.get_texture().get_image().save_png(OS.get_environment("CASO73_SHOT") + "/pausa.png")
			get_tree().quit()
		"teste-vistoria":
			# vistoria visual: tudo aceso, portas abertas, uma foto por canto da casa
			hud.preto(0.0)
			hud.controles_visiveis = false
			jog.controle = false
			_amb_dentro(true)
			luz_geral(true)
			jog.lanterna.visible = true
			jog.lanterna.light_energy = 2.0
			for d in [casa.porta_corredor, casa.porta_banheiro, casa.porta_quarto]:
				d.rotation_degrees.y = 160
			var Y: float = casa.Y2
			var vv := [
				[Vector3(1.7, 0, 9.0), Vector3(3.0, 2.5, 3.0)],         # 00 fachada
				[Vector3(-6.0, 0, 8.5), Vector3(-6.0, 2.5, 3.0)],       # 01 fachada ala oeste
				[Vector3(4.2, 0, 4.0), Vector3(1.0, 1.0, 1.0)],         # 02 sala
				[Vector3(1.2, 0, 3.8), Vector3(4.5, 1.0, 1.0)],         # 03 sala, outro lado
				[Vector3(2.0, 0, 1.4), Vector3(3.5, 1.5, 0.3)],         # 04 escada de baixo
				[Vector3(5.6, 0, 3.8), Vector3(7.5, 1.0, 0.5)],         # 05 cozinha
				[Vector3(7.5, 0, 0.6), Vector3(5.2, 1.0, 3.8)],         # 06 cozinha, mesa
				[Vector3(4.2, 0, 1.0), Vector3(4.2, 1.2, -3.5)],        # 07 corredor
				[Vector3(3.6, 0, -1.0), Vector3(1.0, 0.8, -2.5)],       # 08 quarto do Rafa
				[Vector3(3.0, 0, -4.0), Vector3(1.0, 1.0, -5.0)],       # 09 banheiro
				[Vector3(5.0, 0, -1.2), Vector3(7.5, 0.8, -3.5)],       # 10 quarto dos pais
				[Vector3(-0.8, 0, 3.8), Vector3(-6.5, 1.0, 1.0)],       # 11 salao
				[Vector3(-7.0, 0, 0.8), Vector3(-1.0, 1.3, 3.5)],       # 12 salao, outro lado
				[Vector3(-8.6, 0, 3.8), Vector3(-12.5, 1.0, 1.0)],      # 13 biblioteca
				[Vector3(-12.5, 0, 0.6), Vector3(-8.5, 1.0, 3.8)],      # 14 biblioteca, outro lado
				[Vector3(-1.0, 0, -0.8), Vector3(-6.0, 0.8, -5.0)],     # 15 hospedes
				[Vector3(-7.0, 0, -5.0), Vector3(-1.0, 0.8, -1.0)],     # 16 hospedes, outro lado
				[Vector3(1.0, Y, 0.7), Vector3(8.0, Y + 1.0, 0.7)],     # 17 em cima, leste
				[Vector3(-0.5, Y, 0.7), Vector3(-12.5, Y + 1.0, 0.7)],  # 18 corredor de cima, oeste
				[Vector3(-1.0, Y, 1.8), Vector3(-6.5, Y + 0.6, 3.8)],   # 19 suite
				[Vector3(-8.0, Y, 1.8), Vector3(-12.5, Y + 0.6, 3.8)],  # 20 quarto de crianca
				[Vector3(3.0, 0, -6.5), Vector3(-10.0, 1.0, -6.5)],     # 21 quintal dos fundos
				[Vector3(8.5, 0, 12.5), Vector3(14.0, 1.4, 6.0)],       # 22 casa da vizinha
				[Vector3(12.6, 0, 1.6), Vector3(9.4, 1.4, 2.0)],        # 23 sala da vizinha
			]
			var pasta_v := OS.get_environment("CASO73_SHOT")
			for i in vv.size():
				jog.position = vv[i][0]
				await get_tree().physics_frame
				await jog.virar_para(vv[i][1], 0.05)
				await espera(0.8)
				print("VISTORIA ", i)
				if pasta_v != "":
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/v%02d.png" % [pasta_v, i])
			get_tree().quit()
		"teste-sobrado-tour":
			hud.preto(0.0)
			jog.controle = false
			jog.lanterna.visible = true
			_amb_dentro(true)
			# fisica da escada: anda do pe da escada ate o patamar de cima
			jog.position = Vector3(4.1, 0.05, 0.5)
			await get_tree().physics_frame
			await jog.andar_ate(Vector3(3.6, 0, 0.5), 2.2)
			await jog.andar_ate(Vector3(0.45, 0, 0.5), 2.2)
			print("ESCADA y=", snappedf(jog.global_position.y, 0.01), " (esperado ~", casa.Y2, ")")
			var y2: float = casa.Y2
			var vistas := [
				[Vector3(3.2, 0, 3.6), Vector3(2.0, 1.6, 0.4)],          # sala: a escada
				[Vector3(4.3, 0, 0.6), Vector3(1.0, 3.6, 0.5)],          # pe da escada olhando para cima
				[Vector3(0.45, y2, 1.4), Vector3(9.0, y2 + 1.3, 1.0)],   # corredor de cima (vulto no fim)
				[Vector3(1.6, y2, 1.4), Vector3(1.2, y2 + 0.9, 4.0)],    # porta do quarto dos pais
				[Vector3(2.6, y2, 2.4), Vector3(0.5, y2 + 0.9, 3.6)],    # quarto dos pais
				[Vector3(7.4, y2, 2.0), Vector3(7.4, y2 + 2.6, 1.0)],    # alcapao do sotao
				[Vector3(6.3, y2, 1.0), Vector3(7.4, y2 + 0.4, 3.4)],   # pela fresta do quarto trancado
				[Vector3(6.0, 0, 13.0), Vector3(7.3, 4.3, 4.5)],         # fachada vista da rua (vulto na janela)
			]
			# o relance do pe da escada (evento do diretor)
			jog.position = Vector3(4.3, 0, 0.6)
			await get_tree().physics_frame
			await jog.virar_para(Vector3(2.5, 1.5, 0.6), 0.05)
			_relance_escada()
			await espera(0.05)
			await jog.virar_para(Vector3(0.6, casa.Y2 + 1.5, 1.0), 0.3)
			print("RELANCE ESCADA visivel=", casa.vulto_corredor2.visible)
			await espera(1.0)
			print("RELANCE ESCADA depois=", casa.vulto_corredor2.visible)
			for ev in ["passos_cima", "trancado_bate"]:
				await _evento(ev)
				print("EVENTO ", ev, " ok")
			print("ZONA cima=", _zona(Vector3(5, casa.Y2, 1)), " sala=", _zona(Vector3(2, 0, 2)))
			casa.porta_trancado.rotation_degrees.y = -34.0
			for i in vistas.size():
				casa.vulto_corredor2.visible = i == 2
				casa.vulto_janela.visible = i == 7
				_amb_dentro(i != 7)
				jog.position = vistas[i][0]
				await get_tree().physics_frame
				await jog.virar_para(vistas[i][1], 0.05)
				await espera(1.5)
				print("TOUR ", i)
				await espera(2.0)
		"teste-vizinha", "teste-vizinha-auto":
			if _teste.ends_with("auto"):
				Engine.time_scale = 3.0
				_auto_toque()
			hud.preto(1.0)
			_estado_pos_ato2()
			await vizinha()
			await ato3()
			await forro()
		"teste-ato3", "teste-ato3-auto":
			if _teste.ends_with("auto"):
				Engine.time_scale = 3.0
				_auto_toque()
			hud.preto(1.0)
			_estado_pos_ato2()
			await ato3()
			await forro()
		"teste-forro", "teste-forro-auto", "teste-fica-auto", "teste-arquivo-auto", "video-forro-auto":
			if _teste.ends_with("auto"):
				Engine.time_scale = 1.0 if _teste.begins_with("video") else 3.0
				_auto_toque()
			hud.preto(1.0)
			_estado_pos_ato2()
			for c in COMODOS:
				luz_acesa[c] = false
				acender(c)
			if _teste == "teste-fica-auto":
				apagar("cozinha")
			if _teste == "teste-arquivo-auto":
				fita_extra_achada = true
			_soltar_coisa(Vector3(7.2, 0, -4.2))
			caca_ativa = false
			coisa_caca.visible = false
			await forro()
		"teste-forro-tour":
			await _teste_forro_tour()
		"teste-pontos":
			await _teste_pontos()
		"teste-noite-ia":
			# a Coisa sozinha com o jogador parado/andando: patrulha, ouve, ve, voz, casa muda
			Engine.time_scale = 4.0
			hud.preto(0.0)
			_estado_pos_ato2()
			for c in COMODOS:
				luz_acesa[c] = false
			luz_geral(false)
			noite.preparar()
			noite._prox_muda = 5.0
			noite._prox_voz = 30.0
			_soltar_coisa(Vector3(-11.0, 0, 2.5))
			jog.controle = true
			var lugares := [Vector3(2.4, 0, 2.6), Vector3(7.0, 0, 2.4), Vector3(4.25, 0, -2.5), Vector3(-3.0, 0, 1.2)]
			for i in 40:
				jog.position = lugares[(i / 6) % lugares.size()]
				if i % 6 == 3:
					jog.barulho.emit(jog.global_position)
				if i == 20:
					noite.alternar_lanterna()
				await espera(2.0)
				print("IA t=", i * 2, " estado=", noite.estado, " zona_coisa=", _zona(coisa_caca.global_position), " dist=", snappedf(coisa_caca.global_position.distance_to(jog.global_position), 0.1), " vis=", coisa_caca.visible, " bat=", snappedf(noite.bateria, 0.01))
			get_tree().quit()
		"teste-noite-fotos":
			hud.preto(0.0)
			_estado_pos_ato2()
			for c in COMODOS:
				luz_acesa[c] = false
			luz_geral(false)
			noite.preparar()
			jog.controle = true
			var pasta := OS.get_environment("CASO73_SHOT")
			var fotos := []
			for id in noite.itens:
				fotos.append([noite.itens[id]["tipo"], noite.itens[id]["pos"]])
			var vistas := [["porta", Vector3(6.6, casa.Y2, 0.9), Vector3(6.7, casa.Y2 + 0.9, 2.0)]]
			for f in fotos.slice(0, 4):
				vistas.append([f[0], f[1], f[1]])
			for i in vistas.size():
				var v: Array = vistas[i]
				noite._teleportar(Vector3(v[1].x, casa.Y2 if v[1].y > 1.0 else 0.0, v[1].z), 1.0 if i > 0 else 0.0)
				await get_tree().physics_frame
				await jog.virar_para(v[2], 0.05)
				await espera(0.6)
				await RenderingServer.frame_post_draw
				get_tree().root.get_texture().get_image().save_png("%s/n%d_%s.png" % [pasta, i, v[0]])
			# o quarto da menina por dentro
			noite.cadeado_aberto = true
			casa.porta_trancado.rotation_degrees.y = 95
			(casa.get_meta("cadeado_no") as Node3D).visible = false
			jog.position = Vector3(6.6, casa.Y2, 2.4)
			await get_tree().physics_frame
			await jog.virar_para(Vector3(7.8, casa.Y2 + 0.7, 3.8), 0.05)
			await espera(0.6)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/n8_quarto.png" % pasta)
			jog.position = Vector3(7.8, casa.Y2, 3.3)
			await get_tree().physics_frame
			await jog.virar_para(Vector3(5.0, casa.Y2 + 1.3, 3.3), 0.05)
			await espera(0.6)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/n9_desenhos.png" % pasta)
			for vv in [["relogio", Vector3(-2.6, 0, 2.6), Vector3(-0.4, 1.2, 1.75)], ["cadeira_rodas", Vector3(-3.2, 0, -1.0), Vector3(-5.6, 0.5, -2.2)], ["carrinho", Vector3(7.2, 0, -2.0), noite.carrinho.global_position + Vector3(0, 0.5, 0)]]:
				jog.position = vv[1]
				await get_tree().physics_frame
				await jog.virar_para(vv[2], 0.05)
				await espera(0.6)
				await RenderingServer.frame_post_draw
				get_tree().root.get_texture().get_image().save_png("%s/n12_%s.png" % [pasta, vv[0]])
			jog.position = Vector3(8.6, casa.Y2, 2.3)
			await get_tree().physics_frame
			await jog.virar_para(Vector3(5.9, casa.Y2 + 0.3, 4.0), 0.05)
			await espera(0.6)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/n11_moveis.png" % pasta)
			hud.cadeado(3)
			await espera(1.0)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/n10_cadeado.png" % pasta)
			get_tree().quit()
		"teste-noite-auto", "teste-noite":
			if _teste.ends_with("auto"):
				Engine.time_scale = 3.0
				_auto_toque()
			hud.preto(0.0)
			_estado_pos_ato2()
			for c in COMODOS:
				luz_acesa[c] = false
			luz_geral(false)
			jog.lanterna.visible = true
			jog.position = Vector3(2.0, 0, -0.8)
			await _noite_escura()
			print("TESTE NOITE OK")
			get_tree().quit()
		"teste-pia-tour":
			await _teste_pia_tour()
		"teste-coisa-tour":
			await _teste_coisa_tour()
		"teste-recortes":
			await _teste_recortes()
		"teste-esconder", "teste-esconder-solta":
			# escondido debaixo do beliche: a Coisa vem, fareja e vai embora sem pegar
			Engine.time_scale = 3.0
			hud.preto(0.0)
			_estado_pos_ato2()
			for c in COMODOS:
				luz_acesa[c] = false
			luz_geral(false)
			jog.position = Vector3(1.6, 0, -2.0)
			jog.controle = true
			_soltar_coisa(Vector3(4.25, 0, -3.0))
			_esconder("box" if OS.has_feature("web") and randf() < 0.0 else "beliche")
			for i in 12:
				await espera(2.0)
				if i < 3:
					print("TOUR ", i)
				var dshot := OS.get_environment("CASO73_SHOT")
				if dshot != "" and i <= 2:
					await RenderingServer.frame_post_draw
					get_tree().root.get_texture().get_image().save_png("%s/esc%d.png" % [dshot, i])
				print("ESC ", coisa_caca.position, " ", _zona(coisa_caca.position), " perdeu ", snappedf(_caca_perdeu, 0.1))
			hud.toque_tela.emit()
			await espera(2.0)
			print("FIM ESCONDER controle=", jog.controle, " pego=", _pego)
			get_tree().quit()
		"teste-porta", "teste-porta-solta":
			# no quarto, ela chega no corredor: segure a porta (solta = nao segura e deve ser pega)
			Engine.time_scale = 2.0
			hud.preto(0.0)
			_estado_pos_ato2()
			for c in COMODOS:
				luz_acesa[c] = false
			luz_geral(false)
			jog.position = Vector3(1.6, 0, -2.0)
			jog.controle = true
			porta_seg._recarga = 0.0
			_soltar_coisa(Vector3(4.25, 0, -3.4))
			var t0 := 0.0
			while porta_seg.resultado == "" and t0 < 90.0:
				await espera(1.0)
				t0 += 1.0
				if int(t0) % 10 == 0:
					print("DBG t=", t0, " zc=", _zona(coisa_caca.global_position), " zj=", _zona(jog.global_position), " rec=", snappedf(porta_seg._recarga, 1.0), " caca=", caca_ativa, " vis=", coisa_caca.visible, " ctrl=", jog.controle, " lendo=", lendo, " pos=", coisa_caca.position)
				if porta_seg.ocupado and t0 < 25.0:
					var dshot2 := OS.get_environment("CASO73_SHOT")
					if dshot2 != "" and not FileAccess.file_exists(dshot2 + "/porta.png"):
						await espera(2.5)
						await RenderingServer.frame_post_draw
						get_tree().root.get_texture().get_image().save_png(dshot2 + "/porta.png")
			print("RESULTADO PORTA ", porta_seg.resultado, " pego=", _pego, " t=", t0)
			get_tree().quit()
		"teste-tras":
			# segue atras e o botao de olhar para tras: o vulto aparece 3,5 m atras
			hud.preto(0.0)
			_estado_pos_ato2()
			jog.position = Vector3(0.7, 0, 2.2)
			jog.definir_direcao(90, 0)
			jog.controle = true
			presenca.estado = "seguindo"
			await espera(0.5)
			_virar_tras()
			await espera(0.4)
			var dsh := OS.get_environment("CASO73_SHOT")
			if dsh != "":
				await RenderingServer.frame_post_draw
				get_tree().root.get_texture().get_image().save_png(dsh + "/tras.png")
			await espera(1.0)
			print("YAW ", snappedf(jog.yaw_graus(), 1.0))
			get_tree().quit()
		"teste-medo":
			# ela cacando a varios metros, depois perto: confere p, coracao, bordas
			hud.preto(0.0)
			_estado_pos_ato2()
			for c in COMODOS:
				luz_acesa[c] = false
			luz_geral(false)
			jog.position = Vector3(1.6, 0, -2.0)
			jog.controle = true
			_soltar_coisa(Vector3(8.0, 0, -4.0))
			await espera(0.5)
			print("MEDO longe p=", snappedf(medo.p, 0.01))
			coisa_caca.position = Vector3(5.3, 0, -3.0)
			await espera(1.6)
			print("MEDO perto p=", snappedf(medo.p, 0.01), " hud=", snappedf(hud.medo, 0.01))
			var dsm := OS.get_environment("CASO73_SHOT")
			if dsm != "":
				await RenderingServer.frame_post_draw
				get_tree().root.get_texture().get_image().save_png(dsm + "/medo.png")
			get_tree().quit()
		"teste-dupla":
			await noite_dupla()
		"teste-lobby":
			hud.preto(1.0)
			dupla.lobby()
			var dl := OS.get_environment("CASO73_SHOT")
			await espera(1.0)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png(dl + "/lobby1.png")
			for bt in hud.find_children("*", "Button", true, false):
				if (bt as Button).text == "CRIAR SALA":
					(bt as Button).pressed.emit()
			await espera(3.0)
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png(dl + "/lobby2.png")
			get_tree().quit()
		"teste-terror":
			await _teste_terror()
		"teste-chuva":
			await _teste_chuva()
		"teste-descobertas":
			await _teste_descobertas()
		"teste-relatorio":
			# a tela do relatorio no menu de pausa, com alguns dados
			hud.preto(0.0)
			_estado_pos_ato2()
			ato_atual = 2
			jog.controle = true
			for i in 8:
				await espera(1.0)
			analise.marcar("evento", "rangido")
			analise.objetivo("Pegue a lanterna na cozinha")
			await espera(3.0)
			analise.objetivo_fim()
			hud.pausar()
			for b in hud.find_children("*", "Button", true, false):
				if (b as Button).text == "RELATÓRIO DA PARTIDA":
					(b as Button).pressed.emit()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var dr := OS.get_environment("CASO73_SHOT")
			if dr != "":
				get_tree().root.get_texture().get_image().save_png(dr + "/relatorio.png")
			print("RELATORIO\n", analise.relatorio())
			get_tree().quit()
		"teste-perturbacao":
			await _teste_perturbacao()
		"teste-diretor":
			hud.preto(0.0)
			jog.position = Vector3(4.25, 0, -1.0)
			jog.definir_direcao(0)
			for ev in _EVENTOS:
				print("EVENTO ", ev)
				await _evento(ev)
				await espera(0.5)
			print("DIRETOR OK")
		"teste-caca":
			# jogador parado na sala acesa: a Coisa deve apagar a luz e pegar ele
			Engine.time_scale = 3.0
			hud.preto(0.0)
			_estado_pos_ato2()
			for c in COMODOS:
				luz_acesa[c] = false
			acender("sala")
			jog.position = Vector3(2.6, 0, 2.0)
			jog.controle = true
			_soltar_coisa(Vector3(7.2, 0, -4.2))
			for i in 20:
				await espera(3.0)
				print("CACA ", coisa_caca.position, " ", _zona(coisa_caca.position), " vis ", coisa_caca.visible, " rota ", _caca_rota.size(), " esp ", _caca_espera)
			print("FIM CACA")
		"teste-ato3-tour":
			await _teste_ato3_tour()
		"teste-icone":
			# cena para o icone do app: a Coisa na porta do corredor aceso
			hud.preto(0.0)
			hud.controles_visiveis = false
			_estado_pos_ato2()
			jog.controle = false
			for c in COMODOS:
				luz_acesa[c] = false
			luz_geral(false)
			casa.luz_corredor.light_energy = 0.9
			jog.lanterna.visible = false
			_soltar_coisa(Vector3(4.25, 0, -1.0))
			caca_ativa = false
			for z in [1.6, 0.9]:
				jog.position = Vector3(4.25, 0, z)
				await get_tree().physics_frame
				await jog.virar_para(Vector3(4.25, 1.75, -1.0), 0.05)
				await espera(1.5)
				print("TOUR ", z)
				await espera(2.0)
		"teste-ato2-tour":
			await _teste_ato2_tour()
		"teste-pistas2":
			var pasta := OS.get_environment("CASO73_SHOT")
			hud.preto(0.0)
			_estado_pos_ato1()
			luz_geral(true)
			jog.controle = false
			# vizinha no muro
			jog.position = Vector3(1.7, 0, 9.2)
			casa.zuleica.visible = true
			casa.zuleica.position = Vector3(2.0, 0, 12.5)
			npc_virar_para(casa.zuleica, jog.position, 0.05)
			var poste := OmniLight3D.new()
			poste.light_color = Color(1.0, 0.75, 0.45)
			poste.light_energy = 1.6
			poste.omni_range = 3.5
			poste.position = Vector3(2.4, 3.0, 13.0)
			casa.add_child(poste)
			await jog.virar_para(casa.zuleica.global_position + Vector3(0, 1.35, 0), 0.05)
			await espera(0.6)
			await _foto(pasta, "p1_zuleica_muro")
			# bilhete
			casa.zuleica.visible = false
			rafa.visible = false
			pistas.bilhete()
			jog.position = Vector3(1.75, 0, 3.4)
			await jog.virar_para(Vector3(1.75, 0.0, 4.2), 0.05)
			await espera(0.5)
			await _foto(pasta, "p2_bilhete")
			# celular do Edson no quintal
			pistas.celular_edson()
			jog.position = Vector3(6.6, 0, -2.9)
			await jog.virar_para(Vector3(7.4, 0.0, -3.6), 0.05)
			await espera(0.5)
			await _foto(pasta, "p3_celular_edson")
			# janela acesa vista da rua, casa apagada
			luz_geral(false)
			for c in COMODOS:
				luz_acesa[c] = false
			pistas.janela_cima()
			jog.position = Vector3(1.7, 0, 11.6)
			await jog.virar_para(Vector3(7.3, casa.Y2 + 1.5, 4.5), 0.05)
			jog.controle = true
			await espera(2.5)
			await _foto(pasta, "p4_janela")
			print("PISTA janela vista=", pistas.vistas.has("janela"))
			while lendo:
				await get_tree().process_frame
			# celular com lanterna e camera
			celular.ativo = true
			celular.hora = "01:37"
			jog.position = Vector3(0.6, 0, 3.0)
			await jog.virar_para(Vector3(7.0, 1.4, 3.0), 0.05)
			celular.abrir()
			await espera(0.4)
			await _foto(pasta, "p5_celular_ferramentas")
			celular._luz(true)
			celular.fechar()
			await espera(0.4)
			await _foto(pasta, "p6_luz_celular")
			celular.forcar_vulto = true
			_auto_toque()
			celular.tirar_foto()
			await espera(1.2)
			await _foto(pasta, "p7_foto_vulto")
			while celular._tirando:
				await get_tree().process_frame
			await espera(0.5)
			_epilogo("amanhecer")
			await espera(1.5)
			await _foto(pasta, "p8_epilogo")
			hud.toque_tela.emit()
			await espera(1.0)
			await _foto(pasta, "p9_epilogo2")
			get_tree().quit()
		"teste-visual":
			await _teste_visual()
		"teste-memoria":
			await _teste_memoria()
		"teste-celular":
			var pasta := OS.get_environment("CASO73_SHOT")
			hud.preto(0.0)
			jog.position = Vector3(2.0, 0, 6.0)
			_celular_prologo()
			celular.msg("Mãe", "Chegou?", ["Cheguei, mãe. Casa de vó kkk", "Tô no portão"], ["Juízo.", "Juízo. Te amo."], true)
			await espera(1.5)
			await _foto(pasta, "cel1_toast")
			celular.abrir()
			await espera(0.5)
			await _foto(pasta, "cel2_lista")
			celular.fechar()
			celular.mostrar("Mãe")
			await espera(0.5)
			await _foto(pasta, "cel3_mae")
			celular.fechar_mostrar()
			celular.hora = "01:37"
			_rafa_mensagens(1)
			await espera(9.0)
			celular.mostrar("Rafa")
			await espera(0.5)
			await _foto(pasta, "cel4_rafa_falso")
			celular.fechar_mostrar()
			print("CELULAR nao_lidas=", celular.total_nao_lidas())
			hud.tela_texto(["Olá, Visitante.", "Faz tempo que eu acompanho o que você faz."], [22, 14], [Color(0.85, 0.2, 0.15), Color(0.85, 0.82, 0.75)])
			await espera(1.0)
			await _foto(pasta, "cel5_carta")
			get_tree().quit()
		"teste-auto":
			Engine.time_scale = 3.0
			hud.toque_tela.connect(func() -> void: pass)
			_auto_toque()
			await abertura()
			await prologo()
		_:
			var ato: int = await abertura()
			match ato:
				99:
					await noite_dupla()
				1:
					hud.preto(1.0)
					await ato1()
					await ato2()
					await vizinha()
					await ato3()
					await forro()
				2:
					hud.preto(1.0)
					_estado_pos_ato1()
					await ato2()
					await vizinha()
					await ato3()
					await forro()
				3:
					hud.preto(1.0)
					_estado_pos_ato2()
					await ato3()
					await forro()
				_:
					await prologo()


func _foto(pasta: String, nome: String) -> void:
	await RenderingServer.frame_post_draw
	if pasta != "":
		get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])


# ---------------------------------------------------------------- audio

func _buses() -> void:
	for nome in ["Amb", "Musica", "Sfx", "Susto", "Chuva"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nome)
		AudioServer.set_bus_send(i, "Master")
	# a chuva de fora passa por um passa-baixa que fecha quando o jogador entra em casa
	var ic := AudioServer.get_bus_index("Chuva")
	AudioServer.set_bus_send(ic, "Amb")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(ic, lp)
	# reverb leve nos efeitos dentro de casa
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.35
	rv.wet = 0.12
	rv.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), rv)


const LOOPS := ["garoa", "chuva_telhado", "geladeira", "tv", "pad_medo", "tensao", "drone", "rua",
	"chuveiro", "fita", "ventilador", "torcida", "fogo", "rosnado_coisa", "perseguicao"]


## Carrega um som (os do ElevenLabs sao .mp3; os sintetizados, .wav) e liga o loop dos ambientes.
func carregar_som(arquivo: String) -> AudioStream:
	var st: AudioStream
	if ResourceLoader.exists("res://sons/%s.mp3" % arquivo):
		st = load("res://sons/%s.mp3" % arquivo)
	else:
		st = load("res://sons/%s.wav" % arquivo)
	if arquivo in LOOPS:
		if st is AudioStreamWAV:
			var w := st as AudioStreamWAV
			if w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_begin = 0
				w.loop_end = int(w.get_length() * w.mix_rate)
		elif st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = true
	return st


func _player(arquivo: String, bus: String, vol: float, tocar := true) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = carregar_som(arquivo)
	p.bus = bus
	p.volume_db = vol
	add_child(p)
	if tocar:
		p.play()
	return p


func _player3d(arquivo: String, pos: Vector3, vol: float, alcance: float = 8.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = carregar_som(arquivo)
	p.bus = "Sfx"
	p.volume_db = vol
	p.max_distance = alcance
	p.unit_size = 1.5
	p.position = pos
	add_child(p)
	return p


func som(arquivo: String, vol: float = 0.0, bus: String = "Sfx") -> AudioStreamPlayer:
	var p := _player(arquivo, bus, vol)
	p.finished.connect(p.queue_free)
	return p


func som3d(arquivo: String, pos: Vector3, vol: float = 0.0) -> void:
	var p := _player3d(arquivo, pos, vol)
	p.finished.connect(p.queue_free)
	p.play()


func _sons() -> void:
	# chuva viva (ver scripts/terror/chuva.gd): camadas sincronizadas dentro de cada player,
	# entao volume(amb_fora, ...) segue valendo como volume geral
	amb_fora = AudioStreamPlayer.new()
	amb_fora.stream = Chuva.montar_streams()
	amb_fora.bus = "Chuva"
	amb_fora.volume_db = -60
	add_child(amb_fora)
	amb_dentro = AudioStreamPlayer.new()
	amb_dentro.stream = Chuva.montar_calha()
	amb_dentro.bus = "Amb"
	amb_dentro.volume_db = -60
	add_child(amb_dentro)
	musica = _player("pad_medo", "Musica", -60, false)
	tensao = _player("tensao", "Musica", -60, false)
	perseguicao = _player("perseguicao", "Musica", -60, false)
	geladeira = _player3d("geladeira", Vector3(8.55, 1.0, 0.55), -14, 5)
	tv_som = _player3d("tv", Vector3(4.4, 0.9, 2.2), -18, 4)
	var rua := _player3d("rua", Vector3(5, 1, 14), -6, 14)
	rua.play()
	geladeira.play()
	tv_som.play()


func volume(p: Node, alvo_db: float, tempo: float) -> void:
	if p is AudioStreamPlayer and not (p as AudioStreamPlayer).playing:
		(p as AudioStreamPlayer).play()
	create_tween().tween_property(p, "volume_db", alvo_db, tempo)


func _amb_dentro(dentro: bool) -> void:
	volume(amb_fora, -26.0 if dentro else -8.0, 1.5)
	volume(amb_dentro, -10.0 if dentro else -30.0, 1.5)


func _process(_dt: float) -> void:
	if jog == null:
		return
	if casa.fogo.visible:
		casa.luz_fogo.light_energy = randf_range(1.4, 2.6)
	_rafa_cabeca_tick(_dt)
	noite.tick(_dt)
	if caca_ativa:
		_cacar(_dt)
	if _forro_caca:
		_caca_forro(_dt)
	# garoa: abafa quando entra em casa
	var dentro := jog.global_position.z < 4.5
	if amb_fora.playing and amb_fora.volume_db > -50:
		amb_fora.volume_db = lerp(amb_fora.volume_db, -26.0 if dentro else -8.0, 0.03)
		amb_dentro.volume_db = lerp(amb_dentro.volume_db, -10.0 if dentro else -30.0, 0.03)


# ---------------------------------------------------------------- personagens

## O Rafa mais humano: a cabeca dele acompanha voce quando voce esta perto e na frente dele.
## (De costas, parado, olhando a parede: a cabeca nao vira. Isso fica para os momentos estranhos.)
var _rafa_olhar: LookAtModifier3D
var rafa_olha := true      # os momentos "o Rafa nao e o Rafa" desligam


func _rafa_cabeca() -> void:
	var sks := rafa.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var m := LookAtModifier3D.new()
	m.bone_name = "Head"
	var eixo := OS.get_environment("CASO73_EIXO")
	m.forward_axis = int(eixo) if eixo != "" else SkeletonModifier3D.BONE_AXIS_MINUS_Z
	m.primary_rotation_axis = Vector3.AXIS_Y
	m.use_secondary_rotation = true
	m.duration = 0.45
	m.transition_type = Tween.TRANS_SINE
	m.ease_type = Tween.EASE_IN_OUT
	m.use_angle_limitation = true
	m.symmetry_limitation = true
	m.primary_limit_angle = deg_to_rad(140.0)
	m.secondary_limit_angle = deg_to_rad(50.0)
	m.influence = 0.0
	sk.add_child(m)
	m.target_node = m.get_path_to(jog.camera)
	_rafa_olhar = m


func _rafa_cabeca_tick(dt: float) -> void:
	if _rafa_olhar == null:
		return
	var alvo := 0.0
	if rafa.visible and rafa_olha:
		var para: Vector3 = jog.camera.global_position - rafa.global_position
		para.y = 0.0
		var frente: Vector3 = rafa.global_transform.basis.z
		frente.y = 0.0
		if para.length() < 5.5 and frente.normalized().dot(para.normalized()) > 0.2:
			alvo = 0.85
	_rafa_olhar.influence = move_toward(_rafa_olhar.influence, alvo, dt * 1.5)


var _rosto_altura: Array[float] = []
var _vela_forro: OmniLight3D


## Pega o fone e leva ao ouvido (lado direito da tela, inclinado) / devolve ao gancho.
func fone_ouvido(no_ouvido: bool) -> void:
	var f: Node3D = casa.fone
	if f == null:
		return
	if no_ouvido:
		var g := f.global_transform
		f.get_parent().remove_child(f)
		jog.camera.add_child(f)
		f.global_transform = g
		var alvo := Transform3D(Basis.from_euler(Vector3(deg_to_rad(10), deg_to_rad(-20), deg_to_rad(80))), Vector3(-0.17, -0.05, -0.22))   # mao esquerda, ouvido esquerdo, conchas viradas pro rosto
		var tw := create_tween()
		tw.tween_property(f, "transform", alvo, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await tw.finished
	else:
		var tw2 := create_tween()
		tw2.tween_property(f, "position", f.position + Vector3(0.05, -0.25, 0.05), 0.3)
		await tw2.finished
		f.get_parent().remove_child(f)
		casa.fone_pai.add_child(f)
		f.transform = casa.fone_gancho


func _personagens() -> void:
	var arq_rafa := "res://modelos/rafa_anim.glb" if ResourceLoader.exists("res://modelos/rafa_anim.glb") else "res://modelos/rafa.glb"
	rafa = casa.modelo("rafa", arq_rafa, 1.74, Vector3(1.45, 0, 3.6), 180)
	anim(rafa, "idle")
	_rafa_cabeca()
	entregador = casa.modelo("entregador", "res://modelos/entregador.glb", 1.78, Vector3(1.7, 0, 11.2), 180)
	entregador.visible = false
	_rosto_entregador()
	# rosto do susto: a Coisa bem perto da camera (fica escondida)
	# varias criaturas: cada susto forte sorteia uma (a Coisa e as geradas pela ia3d)
	# Susto colado na tela: so a Coisa (o monstro da historia) e o alto de boca. As outras
	# criaturas da ia3d tem defeito de forma que de perto aparece (sorriso parecia um homem
	# comum; esqueleto e rastejante viravam borrao). Elas continuam como vultos de longe.
	for c in [casa.COISA, "res://modelos/criatura_boca.glb"]:
		# quase humanos: altura de gente (o da boca e alto demais de proposito)
		var alt: float = 2.0 if c == casa.COISA else (2.2 if c.ends_with("criatura_boca.glb") else 1.85)
		var r: Node3D = PS1.modelo(c, alt) if ResourceLoader.exists(c) else Node3D.new()
		_rosto_altura.append(alt)
		r.visible = false
		for mi in r.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jog.camera.add_child(r)
		susto_rostos.append(r)
	susto_rosto = susto_rostos[0]
	# a Coisa que aparece na imagem da TV (atras do sofa)
	coisa_tv = casa.modelo("coisa_tv", casa.COISA, 2.25, Vector3(0.25, 0, 2.3), 90)
	PS1.tingir(coisa_tv, Color(0.5, 0.5, 0.52))
	coisa_tv.visible = false


## Toca uma animacao do modelo (procura pelo nome: "walk", "idle", "look").
## Devolve false se o modelo nao tem animacoes.
func anim(npc: Node3D, nome: String) -> bool:
	var ap := _anim_player(npc)
	if ap == null:
		return false
	for a in ap.get_animation_list():
		if nome in a.to_lower():
			var an := ap.get_animation(a)
			an.loop_mode = Animation.LOOP_LINEAR
			# tira o deslocamento horizontal da raiz (o codigo e que move o personagem)
			for tr in range(an.get_track_count() - 1, -1, -1):
				if an.track_get_type(tr) == Animation.TYPE_POSITION_3D or an.track_get_type(tr) == Animation.TYPE_SCALE_3D:
					an.remove_track(tr)
			ap.play(a, 0.25)
			return true
	return false


func _anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for f in n.get_children():
		var r := _anim_player(f)
		if r != null:
			return r
	return null


## Faz um personagem andar por pontos (com animacao de andar, se tiver).
func npc_andar(npc: Node3D, pontos: Array, vel: float = 1.3) -> void:
	var animado := anim(npc, "walk")
	for p in pontos:
		var alvo: Vector3 = p
		var d := alvo - npc.position
		d.y = 0
		if d.length() < 0.01:
			continue
		var yaw := atan2(d.x, d.z)
		var tw := create_tween()
		tw.tween_property(npc, "rotation:y", lerp_angle(npc.rotation.y, yaw, 1.0), 0.25)
		await tw.finished
		var dur := d.length() / vel
		var t := 0.0
		var ini := npc.position
		while t < dur:
			t += get_process_delta_time()
			var k: float = min(t / dur, 1.0)
			npc.position = ini.lerp(alvo, k)
			if not animado:
				npc.position.y = abs(sin(t * 7.5)) * 0.035
				npc.rotation.z = sin(t * 7.5) * 0.025
			await get_tree().process_frame
		npc.position = alvo
		npc.rotation.z = 0
	if animado:
		anim(npc, "idle")


func npc_virar_para(npc: Node3D, alvo: Vector3, tempo: float = 0.4) -> void:
	var d := alvo - npc.position
	var yaw := atan2(d.x, d.z)
	var tw := create_tween()
	tw.tween_property(npc, "rotation:y", lerp_angle(npc.rotation.y, yaw, 1.0), tempo)
	await tw.finished


# ---------------------------------------------------------------- fluxo

func _on_interagiu(acao: String) -> void:
	analise.marcar("interacao", acao)
	if descobertas.trata(acao):
		return
	if pistas.trata(acao):
		return
	if noite.trata(acao):
		return
	if acao == "pia" and pia_livre:
		torneira(not casa.torneira_aberta)
		return
	if acao.begins_with("recorte_"):
		_ler_recorte(int(acao.trim_prefix("recorte_")))
		return
	if acao == "fita_extra":
		_pegar_fita_extra()
		return
	if acao.begins_with("esconder_"):
		_esconder(acao.trim_prefix("esconder_"))
		return
	_ultima_acao = acao


## Esconderijos da cacada: debaixo do beliche ou atras da cortina do box.
## Escondido, ela nao te pega: vem ate o comodo, fareja e vai embora.
func _esconder(onde: String) -> void:
	if escondido or not jog.controle:
		return
	escondido = true
	analise.marcar("esconder")
	# ela aprende: no esconderijo de sempre, ela ouve de mais longe
	_esc_manjado = memoria.manjado(onde)
	memoria.escondeu(onde)
	_caca_perdeu = 0.0
	jog.controle = false
	hud.controles_visiveis = false
	var pos_antes := jog.global_position
	var cab_antes: Vector3 = jog.cabeca.position
	var yaw_antes: float = jog.yaw_graus()
	await hud.fade(1.0, 0.3)
	if onde == "beliche":
		jog.position = Vector3(1.45, 0, -2.3)
		jog.cabeca.position = Vector3(-0.85, 0.16, 0)
		jog.definir_direcao(-90, 4)
	else:
		jog.position = Vector3(0.75, 0, -4.6)
		jog.cabeca.position = Vector3(0, 1.5, -0.95)
		jog.definir_direcao(180, -4)
	print("ESCONDIDO ", onde)
	var cor := _player("coracao", "Sfx", -14)
	cor.finished.connect(cor.play)
	await hud.fade(0.0, 0.3)
	hud.objetivo("Escondido. Toque para sair.")
	await espera(1.0)
	var descoberto := await _prender_respiracao(cor)
	cor.queue_free()
	await hud.fade(1.0, 0.25)
	jog.cabeca.position = cab_antes
	jog.position = pos_antes if onde != "beliche" else Vector3(1.45, 0, -2.3)
	jog.definir_direcao(yaw_antes)
	await hud.fade(0.0, 0.3)
	hud.objetivo("")
	_versao_luzes += 1     # refaz o objetivo das luzes
	hud.controles_visiveis = true
	escondido = false
	print("SAIU DO ESCONDERIJO")
	if descoberto and caca_ativa and not _pego:
		if _teste.ends_with("auto"):
			print("PEGO (ignorado no teste)")
			_coisa_foge()
		else:
			_pegar()
			return
	jog.controle = true


## Escondido, com ela perto: segure a tela para prender a respiracao.
## O folego acaba em ~12 s. Soltar com pouco ar (ou o ar acabar) sai um arfar alto;
## se ela estiver colada no esconderijo, te acha. Longe dela, um toque sai.
## Devolve true se ela te descobriu.
var _esc_manjado := false
var _arranhou := false


func _prender_respiracao(cor: AudioStreamPlayer) -> bool:
	_arranhou = false
	var resp := _player("respiracao", "Sfx", -18)
	resp.finished.connect(resp.play)
	var folego := 1.0
	var solto := 0.0          # tempo respirando com ela perto
	var segurava := false
	var sem_ar := false       # o ar acabou: precisa recuperar antes de prender de novo
	var era_perto := false
	var descoberto := false
	_esc_toque = false
	hud.segurando = false
	while true:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		var dist := 99.0
		if coisa_caca != null and coisa_caca.visible:
			dist = Vector2(coisa_caca.global_position.x - jog.global_position.x, coisa_caca.global_position.z - jog.global_position.z).length()
		var perto := caca_ativa and dist < (5.0 if _esc_manjado else 3.5)
		if perto and _esc_manjado and not _arranhou:
			_arranhou = true
			som3d("rangido", jog.global_position + Vector3(0, 0.3, 0), -4)
			print("ESCONDERIJO MANJADO: ela sabe que voce usa este")
		if _teste.ends_with("auto") or _teste == "teste-esconder":
			hud.segurando = perto and folego > 0.05 and _teste != "teste-esconder-solta"
		if perto != era_perto:
			era_perto = perto
			hud.objetivo("SEGURE A TELA: PRENDA A RESPIRAÇÃO" if perto else "Escondido. Toque para sair.")
			print("ELA PERTO: prender a respiracao" if perto else "ELA SE AFASTOU folego %.2f" % folego)
		var prende: bool = perto and hud.segurando and not sem_ar
		if prende:
			folego -= dt / 12.0
			solto = 0.0
			resp.volume_db = move_toward(resp.volume_db, -60.0, 120.0 * dt)
			cor.volume_db = move_toward(cor.volume_db, -4.0, 20.0 * dt)
			if folego <= 0.0:
				folego = 0.0
				sem_ar = true
				if _arfar(dist):
					descoberto = true
					break
		else:
			if segurava and perto and folego < 0.2:
				if _arfar(dist):
					descoberto = true
					break
			folego = minf(1.0, folego + dt / 4.0)
			if folego > 0.3:
				sem_ar = false
			resp.volume_db = move_toward(resp.volume_db, -10.0 if perto else -18.0, 40.0 * dt)
			cor.volume_db = move_toward(cor.volume_db, -14.0, 20.0 * dt)
			if perto:
				solto += dt
				if dist < 2.0 and solto > 1.2:
					print("DESCOBERTO (respirando com ela perto)")
					descoberto = true
					break
			else:
				solto = 0.0
		segurava = prende
		hud.folego = folego if perto else -1.0
		if not perto and _esc_toque:
			break
		_esc_toque = false
	hud.folego = -1.0
	hud.segurando = false
	resp.queue_free()
	if descoberto:
		hud.objetivo("")
		som("susto_forte", 0.0, "Susto")
		hud.flash_vermelho()
		jog.tremer(0.8)
		Input.vibrate_handheld(400)
		await espera(0.6)
	return descoberto


## O ar escapa. Devolve true se ela estava perto o bastante para achar voce.
func _arfar(dist: float) -> bool:
	som("arfar", -2.0)
	print("ARFOU dist ", snappedf(dist, 0.1))
	if noite.ativa:
		noite.ouviu(jog.global_position)
	return dist < 2.0


func _on_toque_esconderijo() -> void:
	_esc_toque = true


## Abre/fecha a torneira da cozinha com som: rangido do registro + agua correndo em loop.
func torneira(aberta: bool) -> void:
	if aberta == casa.torneira_aberta:
		return
	som3d("torneira", casa.BICO, -10)
	casa.abrir_torneira(aberta)
	if aberta:
		if _som_torneira == null:
			_som_torneira = _player3d("agua", casa.BICO, -6, 7.0)
			_som_torneira.finished.connect(func() -> void:
				if casa.torneira_aberta:
					_som_torneira.play())
		_som_torneira.play()
	elif _som_torneira != null:
		_som_torneira.stop()
	casa.interagiveis["pia"].set_meta("rotulo", "FECHAR TORNEIRA" if aberta else "ABRIR TORNEIRA")
	print("TORNEIRA ", aberta)


## Le um recorte de jornal. Durante a leitura a Coisa para (nao e justo morrer lendo).
func _ler_recorte(i: int) -> void:
	if lendo or escondido or not jog.controle:
		return
	lendo = true
	jog.controle = false
	hud.controles_visiveis = false
	casa.recortes[i].visible = false
	casa.interagiveis["recorte_%d" % i].set_meta("ativo", false)
	recortes_lidos[i] = true
	_salvar_recorte(i)
	som("clique", -8)
	print("RECORTE ", i, " lidos=", recortes_lidos.size())
	await hud.mostrar_imagem(load("res://texturas/recorte%d.png" % (i + 1)), RECORTES_TXT[i])
	hud.cartao("RECORTE %d DE 5" % recortes_lidos.size(), "", 1.2)
	hud.controles_visiveis = true
	jog.controle = true
	lendo = false


## Liga (ou desliga) os recortes que ainda nao foram lidos nesta partida.
func _recortes_ativos(sim: bool) -> void:
	for i in casa.recortes.size():
		var ok := sim and not recortes_lidos.has(i)
		casa.recortes[i].visible = ok
		casa.interagiveis["recorte_%d" % i].set_meta("ativo", ok)


## Quais recortes ja foram achados em qualquer partida (para os creditos).
func recortes_achados() -> Array:
	var c := ConfigFile.new()
	if c.load(_ARQ_PROGRESSO) != OK:
		return []
	return c.get_value("jogo", "recortes", [])


func _salvar_recorte(i: int) -> void:
	if _teste != "":
		return
	var c := ConfigFile.new()
	c.load(_ARQ_PROGRESSO)
	var lista: Array = c.get_value("jogo", "recortes", [])
	if not lista.has(i):
		lista.append(i)
	c.set_value("jogo", "recortes", lista)
	c.save(_ARQ_PROGRESSO)


## A fita secreta (atras do vaso do banheiro): libera o final "Arquivo".
func _pegar_fita_extra() -> void:
	fita_extra_achada = true
	casa.fita_extra.visible = false
	casa.interagiveis["fita_extra"].set_meta("ativo", false)
	som("clique", -6)
	print("FITA EXTRA")
	hud.cartao("FITA SEM DATA", "ETIQUETA ARRANCADA", 1.2)


## Liga um interagivel e espera o jogador usa-lo. Mostra o objetivo com marcador.
func esperar_usar(acao: String, texto: String, rotulo: String = "") -> void:
	var sb: StaticBody3D = casa.interagiveis[acao]
	sb.set_meta("ativo", true)
	if rotulo != "":
		sb.set_meta("rotulo", rotulo)
	hud.objetivo(texto, sb.global_position)
	analise.objetivo(texto)
	print("OBJETIVO ", texto)
	_ultima_acao = ""
	_esperando_obj = true
	if _teste.ends_with("auto"):
		if acao == "rafa_forro" and _zona(jog.global_position) != "cima" and jog.global_position.x > casa.FORRO.x - 1.0:
			# no forro as caixas fazem zigue-zague: passa por entre elas
			var zz := 0.9
			for x in [3.0, 5.6, 8.2, 10.8, 13.4]:
				if jog.global_position.x < casa.FORRO.x + x:
					await jog.andar_ate(_f(Vector3(x, 0, zz)), 2.2)
				zz = -zz
			await jog.andar_ate(sb.get_meta("auto_pos"), 2.2)
		elif sb.has_meta("auto_pos"):
			await _auto_ir(sb.get_meta("auto_pos"), 0.0)
		else:
			await _auto_ir(sb.global_position)
		await jog.virar_para(sb.global_position, 0.4)
		await espera(0.5)
		print("FOCO ", jog.foco != null)
		_ultima_acao = acao
	while _ultima_acao != acao:
		await get_tree().process_frame
	_esperando_obj = false
	analise.objetivo_fim()
	terror.segurar(terror.CFG["pausa_objetivo"])
	sb.set_meta("ativo", false)
	hud.objetivo("")


func esperar_chegar(pos: Vector3, raio: float, texto: String) -> void:
	hud.objetivo(texto, pos + Vector3(0, 1.0, 0))
	analise.objetivo(texto)
	print("OBJETIVO ", texto)
	_esperando_obj = true
	if _teste.ends_with("auto"):
		await _auto_ir(pos, 0.0)
	while Vector2(jog.global_position.x - pos.x, jog.global_position.z - pos.z).length() > raio:
		await get_tree().process_frame
	_esperando_obj = false
	analise.objetivo_fim()
	terror.segurar(terror.CFG["pausa_objetivo"])
	hud.objetivo("")


func espera(s: float) -> void:
	await get_tree().create_timer(s, false).timeout


func fala(nome: String, texto: String, extra: float = 0.0) -> void:
	analise.marcar("fala")
	await hud.fala(nome, texto, extra)


# ---------------------------------------------------------------- abertura

func abertura() -> int:
	hud.preto(1.0)
	jog.controle = false
	hud.controles_visiveis = false
	await espera(0.6)
	await hud.tela_texto(
		["BASEADO EM FATOS REAIS",
		"Em 1973, uma família de Guarulhos (SP) relatou meses de fenômenos que ninguém conseguiu explicar.",
		"AVISO: este jogo é extremamente perturbador. Contém sustos intensos, sons altos e imagens que podem causar medo e pânico em pessoas sensíveis.",
		"Jogue com fone de ouvido. Por sua conta e risco."],
		[26, 15, 14, 14],
		[Color(0.85, 0.2, 0.15), Color(0.85, 0.85, 0.8), Color(0.95, 0.75, 0.55), Color(0.7, 0.7, 0.7)])
	await espera(0.5)
	volume(musica, -14.0, 3.0)
	var salvo := ato_salvo()
	# modo historia corrido: sem escolha de ato. "CONTINUAR" volta ao ultimo ponto salvo.
	var opcoes := ["MODO HISTÓRIA", "NOITE EM DUPLA"]
	var atos := [0, 99]
	if salvo > 0:
		opcoes.insert(0, "CONTINUAR")
		atos.insert(0, salvo)
	var i: int = await hud.escolher("CASO 73", opcoes, "", _teste.ends_with("auto"))
	if atos[i] == 0:
		await _carta()
	volume(musica, -60.0, 2.0)
	await espera(1.0)
	return atos[i]


## A carta (estilo "Garagem de Mistvale"): o jogo pergunta seu nome e quem viveu a historia escreve para VOCE.
## Para youtuber: o nome dele na tela, no comeco do video.
func _carta() -> void:
	var nome := nome_jogador()
	if not _teste.ends_with("auto"):
		nome = await _pedir_nome(nome)
	await hud.tela_texto(
		["Olá, %s." % nome,
		"Faz tempo que eu acompanho o que você faz. Acho que tá na hora de alguém saber o que aconteceu naquela casa.",
		"Eu nunca contei essa história inteira pra ninguém. Nem pro Rafa.",
		"Ele me mandou um áudio numa sexta de garoa, chamando pra dormir lá. Os pais dele tinham viajado. Rua Itapetininga, 73. Eu fui porque não queria estar em casa naquela noite: meu pai ia buscar as coisas dele.",
		"Eu só fui saber depois o que aconteceu naquela rua em 1973.",
		"Talvez, se você transformar isso num jogo, alguém entenda melhor do que eu. Essa é a minha história."],
		[22, 14, 14, 14, 14, 14],
		[Color(0.85, 0.2, 0.15), Color(0.85, 0.82, 0.75), Color(0.85, 0.82, 0.75), Color(0.85, 0.82, 0.75), Color(0.85, 0.82, 0.75), Color(0.95, 0.75, 0.55)])


## Ato 1, rotina: o celular so pega na varanda. La fora, a vizinha parada no quintal dela,
## olhando. Parece suspeita (o Rafa acha que ela pegou o dinheiro). E o motivo de voce estar ali.
func _celular_varanda() -> void:
	celular.msg("Mãe", "Filho, seu pai passou aqui. Levou o resto das coisas dele.",
		["Ele falou alguma coisa?", "Tá bom, mãe."],
		["Perguntou de você. Falei que você tava no Rafa. Aproveita a noite, tá?", "Te amo. Aproveita a noite."])
	await fala("RAFA", "Teu celular vibrou? Duvido. Aqui dentro não pega nada.")
	await fala("RAFA", "Vai lá na varanda. Lá às vezes pega.")
	await esperar_usar("porta", "Vá até a varanda ver o celular", "ABRIR")
	som3d("porta_abre", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(true)
	await esperar_chegar(Vector3(1.7, 0, 9.2), 0.9, "Vá até o portão, lá pega melhor")
	hud.objetivo("Abra o CELULAR e responda sua mãe")
	print("OBJETIVO Abra o CELULAR e responda sua mãe")
	var t := 0.0
	while t < 45.0 and (celular.respostas.has("Mãe") or not celular._fila.is_empty()):
		t += get_process_delta_time()
		if _teste.ends_with("auto") and t > 1.0:
			celular.auto_responder()
		await get_tree().process_frame
	while celular.aberto:
		await get_tree().process_frame
	hud.objetivo("")
	await espera(2.5)
	# a vizinha, no quintal dela, olhando por cima do muro
	var z_vis: bool = casa.zuleica.visible
	var z_pos: Vector3 = casa.zuleica.position
	var z_rot: Vector3 = casa.zuleica.rotation_degrees
	casa.zuleica.visible = true
	casa.zuleica.position = Vector3(2.0, 0, 12.5)
	npc_virar_para(casa.zuleica, jog.position, 0.05)
	# luz do poste caindo nela
	var poste := OmniLight3D.new()
	poste.light_color = Color(1.0, 0.75, 0.45)
	poste.light_energy = 1.6
	poste.omni_range = 3.5
	poste.position = Vector3(2.4, 3.0, 13.0)
	casa.add_child(poste)
	jog.controle = false
	som3d("passo_molhado_2", Vector3(2.0, 0.2, 12.5), -8)
	await jog.virar_para(casa.zuleica.global_position + Vector3(0, 1.35, 0), 1.3)
	await fala("", "Do outro lado do portão, na calçada, uma senhora. Parada na garoa, sem guarda-chuva. Olhando pra você.")
	await fala("VOCÊ", "...Boa noite.")
	await espera(1.5)
	await fala("", "Ela não responde. Só olha. Depois levanta os olhos pra janela de cima da casa do Rafa.")
	await jog.virar_para(Vector3(7.3, casa.Y2 + 1.5, 4.5), 1.0)
	await espera(1.4)
	casa.zuleica.visible = false
	som3d("porta_fecha", Vector3(11.45, 1.0, 4.4), -6)
	await jog.virar_para(Vector3(2.0, 1.35, 12.5), 0.5)
	await fala("", "Quando você olha de volta, a calçada está vazia. Lá do lado, a porta da casa dela bate.")
	poste.queue_free()
	casa.zuleica.position = z_pos
	casa.zuleica.rotation_degrees = z_rot
	casa.zuleica.visible = z_vis
	jog.controle = true
	await esperar_chegar(Vector3(1.45, 0, 3.8), 0.6, "Volte para dentro")
	await esperar_usar("porta", "Feche a porta", "FECHAR")
	som3d("porta_fecha", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(false)
	jog.controle = false
	await jog.virar_para(rafa.global_position + Vector3(0, 1.4, 0), 0.8)
	await fala("RAFA", "Viu a velha aí do lado? Dona Zuleica.")
	await fala("RAFA", "Ela fica olhando pra cá o dia inteiro. Lembra o dinheiro que sumiu da mesa? Minha mãe jura que é ela.")
	await fala("VOCÊ", "Como ela ia entrar aqui?")
	await fala("RAFA", "Sei lá. Tem cara de quem tem a chave de tudo nessa rua.")
	await espera(0.6)
	await fala("RAFA", "E aí, era tua mãe?")
	await fala("VOCÊ", "Meu pai foi buscar as coisas dele lá em casa. Ela não queria que eu tivesse lá pra ver.")
	await espera(1.0)
	await fala("RAFA", "...Foi mal, mano.")
	await fala("RAFA", "Por isso que eu te chamei. Aqui tu não precisa pensar nisso. É pizza, truco e eu te humilhando no videogame.")
	jog.controle = true


## O historico que ja estava no celular quando o jogo comeca.
func _celular_prologo() -> void:
	celular.hora = "20:04"
	celular.historico("Mãe", "Seu pai vem buscar o resto das coisas hoje à noite.", false, "18:12")
	celular.historico("Mãe", "Se quiser dormir fora, pode. Acho até melhor.", false, "18:13")
	celular.historico("Mãe", "Vai dormir no Rafa hoje?", false, "19:40")
	celular.historico("Mãe", "vou sim mãe", true, "19:52")
	celular.historico("Mãe", "Leva escova de dente. Me manda mensagem quando chegar. E antes de dormir.", false, "19:53")
	celular.historico("Rafa", "(áudio 0:06)", false, "20:01")
	celular.historico("Rafa", "(áudio 0:04)", false, "20:01")
	celular.historico("Rafa", "Itapetininga 73. portão preto", false, "20:02")
	celular.historico("Rafa", "colando", true, "20:03")
	celular.ativo = true


## De madrugada, com o Rafa sumido: mensagens "do Rafa" chegam SEM SINAL nenhum.
func _rafa_mensagens(parte: int) -> void:
	match parte:
		1:
			await espera(4.0)
			celular.msg("Rafa", "mano", [], [], true)
			await espera(3.0)
			celular.msg("Rafa", "to aqui. nao acende a luz", ["Rafa?? Cadê você?", "Para de brincadeira, mano"], ["vem sozinho", "vem sozinho"], true)
		2:
			await espera(5.0)
			celular.msg("Rafa", "vc achou as fitas", [], [], true)
			await espera(4.0)
			celular.msg("Rafa", "agora sobe", ["Onde você tá??", "Isso não é você"], ["em cima", "sou eu mano. sobe"], true)


## O amanhecer: o Rafa de verdade nunca mandou mensagem nenhuma.
func _virada_celular() -> void:
	await fala("VOCÊ", "Era você me mandando mensagem? De madrugada?")
	await fala("RAFA", "Mensagem? Mano... meu celular morreu antes de você chegar. Tá na gaveta desde as oito.")
	await fala("", "Você abre a conversa com o Rafa.")
	celular.mostrar("Rafa")
	await espera(3.5 if not _teste.ends_with("auto") else 0.5)
	celular.fechar_mostrar()
	# as mensagens presas a noite inteira chegam de uma vez
	celular.entregar_tudo()
	celular.msg("Mãe", "FILHO ME RESPONDE", ["Tô bem, mãe. Te explico depois."], ["Graças a Deus. Vem pra casa. Seu pai tá aqui comigo, ele veio de madrugada quando você não respondia."], true)
	await espera(2.0)
	celular.msg("Bella Napoli", "Bom dia. O Edson apareceu! Acharam ele no ponto de ônibus da esquina, sem os sapatos. Tá no hospital, mas tá bem.", [], [], true)
	await espera(2.5)
	celular.msg("Bella Napoli", "Ele disse que ficou a noite inteira parado no portão de vocês. Que alguém chamava o nome dele lá de dentro, com a voz da filha dele. Desculpa qualquer coisa.", [], [], true)


func nome_jogador() -> String:
	var c := ConfigFile.new()
	if c.load(_ARQ_PROGRESSO) != OK:
		return "você"
	return str(c.get_value("jogo", "nome", "você"))


func _pedir_nome(atual: String) -> String:
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 12)
	hud.add_child(caixa)
	var t := Label.new()
	t.text = "Qual é o seu nome?"
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(t)
	var campo := LineEdit.new()
	campo.text = "" if atual == "você" else atual
	campo.placeholder_text = "seu nome (ou do seu canal)"
	campo.max_length = 24
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.custom_minimum_size = Vector2(280, 38)
	campo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	campo.add_theme_font_size_override("font_size", 18)
	caixa.add_child(campo)
	var ok := Button.new()
	ok.text = "CONTINUAR"
	ok.custom_minimum_size = Vector2(200, 36)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.add_theme_font_size_override("font_size", 16)
	caixa.add_child(ok)
	var feito := [false]
	ok.pressed.connect(func() -> void: feito[0] = true)
	campo.text_submitted.connect(func(_t: String) -> void: feito[0] = true)
	while not feito[0]:
		await get_tree().process_frame
	var nome := campo.text.strip_edges()
	if nome == "":
		nome = "você"
	caixa.queue_free()
	var c := ConfigFile.new()
	c.load(_ARQ_PROGRESSO)
	c.set_value("jogo", "nome", nome)
	c.save(_ARQ_PROGRESSO)
	return nome


const _ARQ_PROGRESSO := "user://progresso.cfg"


func ato_salvo() -> int:
	var c := ConfigFile.new()
	if c.load(_ARQ_PROGRESSO) != OK:
		return 0
	return int(c.get_value("jogo", "ato", 0))


func salvar_ato(n: int) -> void:
	if _teste != "":
		return
	if n <= ato_salvo():
		return
	var c := ConfigFile.new()
	c.load(_ARQ_PROGRESSO)
	c.set_value("jogo", "ato", n)
	c.save(_ARQ_PROGRESSO)


# ---------------------------------------------------------------- prologo

func prologo() -> void:
	# 1. mensagem de audio do Rafa
	som("notificacao", -4)
	await espera(0.8)
	await fala("RAFA (audio)", "Mano, meus pais viajaram. Vem dormir aqui hoje? A gente pede pizza.")
	await fala("RAFA (audio)", "Rua Itapetininga, 73. Casa do portão preto.")
	await hud.cartao("PRÓLOGO", "VEM DORMIR AQUI  —  20:04", 2.0)
	_celular_prologo()

	# 2. chegada na rua, com garoa
	jog.position = Vector3(1.7, 0.1, 13.2)
	jog.definir_direcao(0, -4)
	volume(amb_fora, -8.0, 2.0)
	volume(amb_dentro, -30.0, 2.0)
	volume(musica, -24.0, 6.0)
	await hud.fade(0.0, 2.5)
	hud.controles_visiveis = true
	jog.controle = true
	celular.msg("Mãe", "Chegou?", ["Cheguei, mãe. Casa de vó kkk", "Tô no portão"], ["Juízo. E me manda mensagem antes de dormir.", "Juízo. Te amo."])
	await esperar_usar("portao", "Chame o Rafa no portão", "CHAMAR")
	jog.controle = false
	await fala("VOCÊ", "RAFA!")
	await espera(0.6)
	som3d("porta_abre", Vector3(1.45, 1.0, 4.5), 0)
	await _abrir_porta(true)
	await npc_andar(rafa, [Vector3(1.45, 0, 5.4), Vector3(1.7, 0, 9.4)])
	await fala("RAFA", "Chegou rápido, hein. Entra aí.")
	# ele olha para dentro da casa duas vezes antes de abrir
	await npc_virar_para(rafa, Vector3(1.45, 0, 4.5), 0.5)
	await espera(0.9)
	await npc_virar_para(rafa, Vector3(1.7, 0, 13), 0.3)
	await espera(0.4)
	await npc_virar_para(rafa, Vector3(1.45, 0, 4.5), 0.3)
	await espera(0.6)
	await npc_virar_para(rafa, Vector3(1.7, 0, 13), 0.3)
	som3d("portao", Vector3(1.7, 1.0, 10.1), 0)
	await _abrir_portao(true)
	npc_andar(rafa, [Vector3(1.45, 0, 5.6), Vector3(1.45, 0, 3.8), Vector3(2.6, 0, 2.4)])
	jog.controle = true
	await esperar_chegar(Vector3(1.45, 0, 4.0), 0.7, "Entre na casa")
	_abrir_portao(false)
	som3d("portao_fecha", Vector3(1.7, 1.0, 10.1), -4)

	# 3. dentro de casa
	await npc_virar_para(rafa, jog.position, 0.4)
	await fala("RAFA", "Meus pais acharam essa casa baratinha. Mó cara de casa de vó, né?")
	await fala("RAFA", "Pode fechar a porta, que a garoa entra.")
	await esperar_usar("porta", "Feche a porta", "FECHAR")
	som3d("porta_fecha", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(false)
	volume(musica, -18.0, 4.0)
	await fala("RAFA", "Bora pedir a pizza? Meu celular não pega aqui dentro, sei lá por quê.")
	await fala("RAFA", "Usa o telefone ali. O número da pizzaria tá no ímã da geladeira.")
	npc_andar(rafa, [Vector3(2.0, 0, 2.2), Vector3(1.25, 0, 2.2)])

	# 4. numero na geladeira
	await esperar_usar("geladeira", "Pegue o número da pizzaria na geladeira", "LER ÍMÃ")
	await fala("", "PIZZARIA BELLA NAPOLI — 2408-1973")
	await fala("VOCÊ", "Mil novecentos e setenta e três... que número bizarro.")

	# 5. telefone de disco
	await esperar_usar("telefone", "Ligue para a pizzaria no telefone da sala", "DISCAR")
	jog.controle = false
	await jog.virar_para(Vector3(0.4, 0.8, 3.95), 0.6)
	som("fone", -4)
	await fone_ouvido(true)
	for i in 3:
		som("disco", -6)
		await espera(1.7)
	await espera(0.5)
	var chamando := som("toque_telefone", -22)
	chamando.pitch_scale = 0.8
	await espera(3.0)
	chamando.stop()
	await fala("ATENDENTE", "Bella Napoli, boa noite.")
	await fala("VOCÊ", "Boa noite. Uma calabresa grande, por favor.")
	await fala("ATENDENTE", "Endereço?")
	await fala("VOCÊ", "Rua Itapetininga, setenta e três.")
	await espera(1.2)
	await fala("ATENDENTE", "...")
	await fala("ATENDENTE", "Setenta e três. Tudo bem. Uns quarenta minutos.")
	celular.msg("Bella Napoli", "Pedido #73 confirmado. Calabresa grande. Entregador: Edson. Previsão 40 min.")
	await fone_ouvido(false)
	som("fone", -4)
	jog.controle = true

	# 6. o dinheiro na mesa
	await fala("RAFA", "Vou deixar o dinheiro em cima da mesa da cozinha, beleza?")
	await npc_andar(rafa, [Vector3(2.4, 0, 3.0), Vector3(4.6, 0, 3.7), Vector3(5.6, 0, 3.7), Vector3(6.6, 0, 3.55)])
	casa.dinheiro.visible = true
	som3d("passo_1", Vector3(6.8, 1.0, 2.75), -8)
	await espera(0.5)
	npc_andar(rafa, [Vector3(5.6, 0, 3.7), Vector3(4.6, 0, 3.7), Vector3(2.0, 0, 2.6), Vector3(1.25, 0, 2.2)])
	await fala("RAFA", "Pega uma água pra gente lá? Os copos tão no escorredor.")

	# 7. relance pela janela da cozinha
	await esperar_usar("pia", "Pegue água na pia da cozinha", "PEGAR ÁGUA")
	jog.controle = false
	await jog.virar_para(Vector3(7.05, 1.45, -2.0), 0.7)
	torneira(true)
	await espera(1.5)
	casa.vulto_quintal.visible = true
	await espera(0.7)
	som("stinger", -2)
	volume(musica, -30.0, 0.5)
	jog.tremer(0.25)
	await espera(1.2)
	torneira(false)
	# daqui para frente a torneira abre e fecha quando o jogador quiser
	pia_livre = true
	casa.interagiveis["pia"].set_meta("ativo", true)
	casa.interagiveis["pia"].set_meta("rotulo", "ABRIR TORNEIRA")
	jog.controle = true
	# some quando o jogador desvia o olhar (ou depois de um tempo)
	var t := 0.0
	while t < 6.0 and jog.vendo(Vector3(7.75, 1.7, -4.1), 28.0, false):
		t += get_process_delta_time()
		await get_tree().process_frame
	casa.vulto_quintal.visible = false
	await espera(0.4)
	await fala("VOCÊ", "Rafa... tem alguém no seu quintal.")
	await fala("RAFA", "Quê? Deve ser o lençol no varal, mano.")
	volume(musica, -18.0, 4.0)

	# 8. campainha e o dinheiro sumido
	await espera(2.0)
	som3d("campainha", Vector3(1.7, 1.5, 10.0), 2)
	await espera(1.5)
	await fala("RAFA", "Chegou! Pega o dinheiro aí na mesa?")
	casa.dinheiro.visible = false
	await esperar_usar("mesa", "Pegue o dinheiro na mesa da cozinha", "PEGAR DINHEIRO")
	await fala("VOCÊ", "Rafa... cadê o dinheiro?")
	await fala("RAFA", "Tá aí na mesa, mano.")
	await fala("VOCÊ", "Não tá.")
	await espera(0.8)
	await fala("RAFA", "...deve ter caído. Paga no cartão, depois eu te passo.")

	# 9. o entregador
	entregador.visible = true
	await esperar_chegar(Vector3(1.45, 0, 4.0), 0.8, "Atenda o entregador no portão")
	som3d("porta_abre", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(true)
	await esperar_chegar(Vector3(1.7, 0, 9.3), 0.6, "Vá até o portão")
	jog.controle = false
	await jog.virar_para(entregador.global_position + Vector3(0, 1.55, 0), 0.7)
	await espera(1.0)
	await fala("VOCÊ", "Boa noite. Vou pagar no cartão.")
	await espera(1.5)
	await fala("", "(ele não diz nada)")
	await fala("ENTREGADOR", "Setenta e três.")
	await fala("VOCÊ", "...isso. Setenta e três.")
	await fala("", "Você paga. Ele entrega a pizza sem tirar os olhos de você.")
	jog.controle = true
	await esperar_chegar(Vector3(1.45, 0, 3.8), 0.6, "Volte para dentro")
	await esperar_usar("porta", "Feche a porta", "FECHAR")
	som3d("porta_fecha", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(false)
	# o entregador fica parado no portao, de costas, sem moto
	entregador.rotation_degrees.y = 0
	entregador.position = Vector3(1.7, 0, 10.6)
	await espera(1.0)
	await fala("RAFA", "Ele já foi? Nem ouvi a moto.")

	# 10. o susto
	await esperar_usar("janela", "Olhe pela janela da sala", "OLHAR")
	await susto_entregador()
	await ato1()
	await ato2()
	await vizinha()
	await ato3()
	await forro()


func susto_entregador() -> void:
	jog.controle = false
	# silencio antes do susto
	volume(musica, -60.0, 1.5)
	volume(amb_dentro, -40.0, 2.0)
	volume(amb_fora, -40.0, 2.0)
	casa.tv_ligada = false
	tv_som.stop()
	geladeira.stop()
	await jog.virar_para(Vector3(1.7, 1.2, 10.6), 1.0)
	jog.controle = true
	hud.controles_visiveis = true
	volume(tensao, -26.0, 4.0)
	await espera(2.5)
	await fala("", "Ele continua parado no portão. De costas. Sem moto.")
	# a luz da sala pisca e ele some
	som("pisca", -4)
	_piscar(casa.luz_sala, 1.0)
	_piscar(casa.luz_varanda, 1.0)
	await espera(0.6)
	entregador.visible = false
	await espera(0.8)
	await fala("VOCÊ", "...Rafa?")
	volume(tensao, -60.0, 0.3)
	# so o coracao, e a luz da sala apaga
	var cor := _player("coracao", "Sfx", -10)
	cor.finished.connect(cor.play)
	casa.luz_sala.light_energy = 0.0
	casa.luz_varanda.light_energy = 0.0
	som("pisca", -10)
	# espera o jogador virar de costas para a janela
	var yaw0: float = jog.yaw_graus()
	var t := 0.0
	while t < 12.0:
		t += get_process_delta_time()
		if abs(wrapf(jog.yaw_graus() - yaw0, -180.0, 180.0)) > 110.0:
			break
		await get_tree().process_frame
	cor.stop()
	await _grito()
	cor.queue_free()


func _grito() -> void:
	await _susto_variante()
	await espera(2.4)
	# respiracao ofegante que vai acalmando (toca uma vez, sem loop)
	var resp := _player("respiracao", "Sfx", -8)
	casa.luz_sala.light_energy = 1.6
	casa.tv_ligada = true
	tv_som.play()
	geladeira.play()
	await hud.fade(0.0, 1.5)
	await fala("RAFA", "MANO?! Que grito foi esse?")
	await fala("VOCÊ", "Tinha... tinha alguma coisa aqui. Na minha cara.")
	await fala("RAFA", "...")
	await fala("RAFA", "Mano. Eu preciso te contar uma coisa sobre essa casa.")
	if resp.playing:
		var tw := create_tween()
		tw.tween_property(resp, "volume_db", -60.0, 1.5)
		await tw.finished
	resp.queue_free()


## O susto forte. Tres jeitos diferentes, sem repetir o anterior, para o jogador
## nunca saber o que vem:
##   0 investida: silencio total e a Coisa avanca de frente
##   1 clarao: apagao; ela aparece num clarao longe, some, e no proximo ja esta na sua cara
##   2 virada: a respiracao dela atras de voce, a camera vira sozinha e ela esta la
## Antes do golpe, todo o som do jogo corta (o silencio e o que prepara o susto).
var _susto_ultimo := -1
var _susto_congela := 0.0   # so nos testes: segura o quadro do susto para a captura


## [SUSTO] "Vira e ela esta ali" com variante sorteada, para o jogador nao aprender o padrao:
##   direto     - vira e ela esta na cara (o classico)
##   atrasado   - vira, nao tem nada; respira... passos atras, e ai sim
##   de_novo    - vira, nao tem nada; um sussurro ATRAS de novo: vira outra vez e ela esta la
## Nao repete a mesma variante duas vezes seguidas.
var _variante_ultima := ""


func _susto_variante() -> void:
	var ops := ["direto", "atrasado", "de_novo"]
	ops.erase(_variante_ultima)
	var v: String = ops.pick_random()
	if OS.get_environment("CASO73_VARIANTE") != "":
		v = OS.get_environment("CASO73_VARIANTE")
	_variante_ultima = v
	print("SUSTO variante ", v)
	match v:
		"atrasado":
			await espera(randf_range(2.2, 3.4))
			var atras: Vector3 = jog.global_position + jog.cabeca.global_transform.basis.z * 1.2 + Vector3(0, 0.1, 0)
			som3d("passos_atras", atras, -2)
			await espera(0.7)
			await impacto_coisa()
		"de_novo":
			await espera(1.1)
			var atras2: Vector3 = jog.global_position + jog.cabeca.global_transform.basis.z * 0.9 + Vector3(0, 1.5, 0)
			som3d("sussurro", atras2, 2)
			var yaw0: float = jog.yaw_graus()
			var t := 0.0
			while t < 6.0 and not _teste.ends_with("auto"):
				t += get_process_delta_time()
				if absf(wrapf(jog.yaw_graus() - yaw0, -180.0, 180.0)) > 100.0:
					break
				await get_tree().process_frame
			await impacto_coisa()
		_:
			await impacto_coisa()


func impacto_coisa(jeito: int = -1, som_nome: String = "") -> void:
	_ultimo_susto_ms = Time.get_ticks_msec()
	analise.marcar("susto")
	jog.controle = false
	if jeito < 0:
		var op := [0, 1, 2].filter(func(j: int) -> bool: return j != _susto_ultimo)
		jeito = op[randi() % op.size()]
	_susto_ultimo = jeito
	# criatura diferente da ultima
	# a Coisa e quem mais aparece (e o monstro da historia); o alto de boca, de vez em quando
	var k := 0 if (randf() < 0.65 or _rosto_ultimo == 1) else 1
	if _rosto_forcado >= 0:
		k = _rosto_forcado
	# virando para tras com parede perto: as criaturas grandes nao cabem, vai a Coisa (feita para colar na camera)
	if jeito == 2 and k != 0:
		var cam0: Camera3D = jog.camera
		var atras0 := cam0.global_position + cam0.global_transform.basis.z * 3.0
		var q0 := PhysicsRayQueryParameters3D.create(cam0.global_position, atras0)
		q0.exclude = [jog.get_rid()]
		var hit0: Dictionary = cam0.get_world_3d().direct_space_state.intersect_ray(q0)
		if hit0 and cam0.global_position.distance_to(hit0.position) < 2.6:
			k = 0
	_rosto_ultimo = k
	susto_rosto = susto_rostos[k]
	# as criaturas da ia3d sao corcundas e de bracos abertos: ficam um pouco mais longe
	# quase humanos em pe: olho um pouco acima do olho do jogador, a 1,6 m
	var perto := Vector3(0, -1.72, -0.78) if k == 0 else Vector3(0, 0.08 - 0.93 * _rosto_altura[k], -1.6)
	print("SUSTO ", jeito, " criatura ", k)
	_silencio(true)
	# no susto ela tem que ser VISTA: pele clara, contorno forte e luz dura de baixo
	PS1.tingir(susto_rosto, Color(0.72, 0.74, 0.66), 0.03)
	# a Coisa tem textura clara; as criaturas da ia3d ja tem cor de pele escura
	PS1.parametro(susto_rosto, "escuro", 0.5 if _rosto_ultimo == 0 else 0.6)
	if _rosto_ultimo != 0:
		# as da ia3d tem defeito de forma: de perto, quase silhueta. So o contorno e o rosto pegam luz.
		PS1.parametro(susto_rosto, "emissao", 0.0)
		PS1.parametro(susto_rosto, "contraste", 1.5)
		PS1.parametro(susto_rosto, "cor", Color(0.42, 0.4, 0.4))
	PS1.parametro(susto_rosto, "borda_cor", Vector3(0.38, 0.44, 0.42))
	PS1.parametro(susto_rosto, "tremor", 0.03)
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.85, 0.95, 0.85)
	luz.light_energy = 1.7
	luz.omni_range = 3.5
	luz.position = Vector3(0.15, -0.75, -0.15)
	jog.camera.add_child(luz)
	match jeito:
		1:
			# apagao... clarao com ela longe... escuro... e ela colada
			hud.preto(1.0)
			await espera(0.7)
			susto_rosto.position = Vector3(0, -1.85, -2.6)
			susto_rosto.visible = true
			hud.preto(0.0)
			som("pisca", -2.0, "Susto")
			await espera(0.09)
			hud.preto(1.0)
			susto_rosto.visible = false
			await espera(0.55)
			hud.preto(0.0)
			susto_rosto.position = Vector3(0, -1.78, -0.85)
		2:
			# a respiracao dela bem atras, e a camera vira sozinha
			var atras: Vector3 = jog.camera.global_position + jog.camera.global_transform.basis.z * 2.0
			var r := _player3d("rosnado_coisa", atras, 4, 6)
			r.bus = "Susto"     # os outros sons estao cortados
			r.play()
			await espera(1.1)
			r.queue_free()
			await jog.virar_para(Vector3(atras.x, jog.camera.global_position.y, atras.z), 0.16)
			susto_rosto.position = Vector3(0, -1.78, -0.9)
		3:
			# o jogador virou: ela ja esta ali, e avanca ate colar o rosto na camera
			susto_rosto.position = Vector3(0, perto.y, -1.1)
		_:
			await espera(0.35)
			susto_rosto.position = Vector3(0, -1.8, -1.4)
	susto_rosto.visible = true
	susto_rosto.rotation_degrees = Vector3.ZERO
	if som_nome != "":
		som(som_nome, 9.0, "Susto")
		som("susto_forte2", 2.0, "Susto")
	else:
		som(["susto_forte", "susto_forte2", "susto_forte3"][jeito], 6.0, "Susto")
	hud.flash_vermelho()
	jog.tremer(1.8)
	Input.vibrate_handheld(800)
	var tw := create_tween()
	if jeito == 3:
		perto.z = -0.5        # na cara: so o rosto enche a tela
		perto.x = -0.1        # a cabeca dela fica fora do eixo do corpo: centraliza o rosto
	elif k != 0:
		# nao deixar a criatura atravessar a parede: encosta antes dela
		var cam: Camera3D = jog.camera
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * 3.0)
		q.exclude = [jog.get_rid()]
		var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			var d: float = cam.global_position.distance_to(hit.position)
			perto.z = -clampf(d - 1.0, 0.8, 2.0)
	tw.tween_property(susto_rosto, "position", perto, 0.1).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	var fov: float = jog.camera.fov
	jog.camera.fov = fov - 16
	var t := 0.0
	while t < 0.95:
		t += get_process_delta_time()
		var tr := 0.3 if jeito == 3 else 1.0     # colada na camera, tremer muito vira borrao
		susto_rosto.rotation_degrees = Vector3(randf_range(-5, 5), randf_range(-6, 6), randf_range(-9, 9)) * tr
		await get_tree().process_frame
	if _susto_congela > 0.0:
		print("TOUR ", jeito)
		if OS.get_environment("CASO73_SHOT") != "":
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/susto_%d_%d.png" % [OS.get_environment("CASO73_SHOT"), _rosto_ultimo, jeito])
		await espera(_susto_congela)
	susto_rosto.visible = false
	luz.queue_free()
	jog.camera.fov = fov
	hud.preto(1.0)
	som("pos_susto", -4.0, "Susto")
	_silencio(false)


## Corta (ou devolve aos poucos) todo o som que nao e o do susto.
func _silencio(ligar: bool) -> void:
	for nome in ["Amb", "Musica", "Sfx"]:
		var b := AudioServer.get_bus_index(nome)
		if ligar:
			AudioServer.set_bus_mute(b, true)
		else:
			AudioServer.set_bus_mute(b, false)
			var alvo := AudioServer.get_bus_volume_db(b)
			AudioServer.set_bus_volume_db(b, -40.0)
			create_tween().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(b, v), -40.0, alvo, 3.0)


func _piscar(luz: OmniLight3D, dur: float) -> void:
	var base := luz.light_energy
	var t := 0.0
	while t < dur:
		luz.light_energy = base * (0.0 if randf() < 0.5 else 1.0)
		var p := randf_range(0.03, 0.12)
		t += p
		await espera(p)
	luz.light_energy = base


func final_prototipo() -> void:
	hud.objetivo("")
	jog.controle = false
	await hud.fade(1.0, 2.0)
	volume(musica, -16.0, 2.0)
	await hud.cartao("FIM DO PROTÓTIPO", "O ATO 1 VEM AÍ  —  CASO 73", 4.0)
	await hud.tela_texto(["Obrigado por testar.", "Conte o que te assustou e o que não assustou."],
		[20, 14], [Color(0.85, 0.82, 0.75), Color(0.6, 0.6, 0.6)], "TOQUE PARA JOGAR DE NOVO")
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- ato 1

## Ato 1 — "Casa velha faz barulho": pizza, videogame, o quadro na TV, o rasgo no sofa,
## a coberta no quarto, a ligacao da velha, o banheiro e a primeira fita.
func ato1() -> void:
	salvar_ato(1)
	ato_atual = 1
	jog.controle = false
	await hud.fade(1.0, 1.5)
	casa.dinheiro.visible = false
	entregador.visible = false
	casa.luz_varanda.light_energy = 0.7
	casa.porta_quarto.rotation_degrees.y = 160.0     # porta do quarto do Rafa entreaberta
	await hud.cartao("20:51", "", 2.0)
	celular.hora = "20:51"
	pistas.bilhete()
	jog.position = Vector3(2.9, 0, 3.3)
	jog.definir_direcao(130, -14)
	rafa.visible = true
	rafa.position = Vector3(3.4, 0, 2.3)
	anim(rafa, "idle")
	npc_virar_para(rafa, jog.position, 0.1)
	volume(musica, -24.0, 3.0)
	_amb_dentro(true)
	await hud.fade(0.0, 1.5)
	hud.controles_visiveis = true
	jog.controle = true

	# 1. pizza e a historia da casa
	await fala("RAFA", "Senta aí, come primeiro. Depois eu te conto.")
	await esperar_usar("pizza", "Coma um pedaço de pizza", "COMER")
	await fala("", "A pizza está fria. Fria demais pra quem acabou de chegar.")
	await npc_virar_para(rafa, jog.position, 0.3)
	await fala("RAFA", "Então. Sabe por que meus pais pagaram tão pouco nessa casa?")
	await fala("RAFA", "Aconteceu um bagulho aqui em mil novecentos e setenta e pouco. Saiu até no jornal.")
	await fala("VOCÊ", "Que bagulho?")
	await fala("RAFA", "Pedra caindo do nada no telhado. Coisa pegando fogo sozinha. Gente vendo um bicho no quintal.")
	await fala("RAFA", "Meu pai diz que é tudo invenção.")
	await fala("RAFA", "...Esquece. Bora num truco. Quem perder lava a louça.")

	# 2. truco na mesa da cozinha (e a terceira mao)
	npc_andar(rafa, [Vector3(3.6, 0, 3.0), Vector3(4.4, 0, 3.7), Vector3(5.6, 0, 3.7), Vector3(5.9, 0, 1.5), Vector3(7.0, 0, 1.45)])
	await esperar_usar("mesa", "Sente na mesa da cozinha para jogar truco", "SENTAR")
	await _truco()
	npc_andar(rafa, [Vector3(5.9, 0, 1.5), Vector3(5.6, 0, 3.7), Vector3(4.4, 0, 3.7), Vector3(3.4, 0, 2.3)])
	await _celular_varanda()
	await fala("RAFA", "Bora jogar bola no videogame. Pra desestressar.")

	# 3. videogame no sofa
	await esperar_usar("sofa", "Sente no sofá para jogar", "SENTAR")
	jog.controle = false
	hud.controles_visiveis = false
	await sentar(true)
	rafa.position = Vector3(3.0, 0, 3.4)
	npc_virar_para(rafa, Vector3(4.5, 1, 2.2), 0.2)
	var foto := await capturar_tv()
	var tor := _player("torcida", "Sfx", -20)
	hud.glitch_tv.connect(_on_glitch_tv)
	await hud.fade(1.0, 0.4)
	hud.preto(0.0)
	var gols: int = await hud.penaltis(foto, 2)
	hud.glitch_tv.disconnect(_on_glitch_tv)
	tor.stop()
	tor.queue_free()
	if gols >= 2:
		await fala("RAFA", "Sorte. Pura sorte.")
	else:
		await fala("RAFA", "Hahaha! Tá enferrujado, hein.")
	await fala("RAFA", "Que foi? Ficou branco.")
	await fala("VOCÊ", "A TV... mostrou essa sala. Em preto e branco.")
	await fala("VOCÊ", "E tinha alguém em pé atrás do sofá.")
	await jog.virar_para(Vector3(0.1, 1.6, 2.3), 1.2)
	await espera(1.4)
	await fala("RAFA", "...Não tem ninguém aí, mano.")

	# 4. o rasgo no sofa
	await sentar(false)
	casa.rasgo_sofa.visible = true
	await jog.virar_para(casa.rasgo_sofa.global_position, 0.9)
	som("stinger", -14)
	await fala("", "Tem um rasgo fundo no sofá. Bem onde você estava sentado.")
	await fala("VOCÊ", "Rafa. Isso tava aí antes?")
	await npc_virar_para(rafa, jog.position, 0.3)
	await espera(1.0)
	await fala("RAFA", "...Tava. Acho que tava.")
	await fala("RAFA", "Vou tomar um banho. Pega uma coberta no meu quarto, é a primeira porta do corredor.")
	hud.controles_visiveis = true
	jog.controle = true

	# 5. Rafa vai para o banheiro; o jogador busca a coberta
	som3d("porta_abre", Vector3(4.0, 1.0, 0.0), -4)
	abrir(casa.porta_corredor, 92.0)
	await npc_andar(rafa, [Vector3(4.1, 0, 1.0), Vector3(4.25, 0, -0.8), Vector3(4.25, 0, -4.6)])
	som3d("porta_abre", Vector3(3.5, 1.0, -4.6), -4)
	await abrir(casa.porta_banheiro, 85.0, 0.6)
	await npc_andar(rafa, [Vector3(2.6, 0, -4.6)])
	rafa.visible = false
	som3d("porta_fecha", Vector3(3.5, 1.0, -4.6), -4)
	await abrir(casa.porta_banheiro, 0.0, 0.5)
	chuveiro = _player3d("chuveiro", Vector3(0.7, 1.6, -5.6), -6, 9.0)
	chuveiro.play()
	diretor_ativo = true
	await esperar_usar("coberta", "Pegue uma coberta no quarto do Rafa", "PEGAR COBERTA")
	casa.coberta.visible = false
	casa.quadro_corredor.rotation_degrees.x = 11.0      # o quadro entortou para o outro lado
	# relance: a porta dos pais entreaberta, e algo parado na fresta
	casa.porta_pais.rotation_degrees.y = -50.0
	casa.vulto_corredor.visible = true
	casa.luz_fresta.light_energy = 1.4
	hud.objetivo("Volte para a sala")
	var t := 0.0
	while t < 40.0 and not jog.vendo(Vector3(4.3, 1.7, -6.3), 20.0, false):
		t += get_process_delta_time()
		await get_tree().process_frame
	if t < 40.0:
		await espera(0.5)
	casa.vulto_corredor.visible = false
	casa.luz_fresta.light_energy = 0.0
	casa.porta_pais.rotation_degrees.y = 0.0
	som3d("porta_fecha", Vector3(4.25, 1.0, -6.0), 6)
	som("stinger", -4)
	jog.tremer(0.4)
	await espera(0.8)
	await fala("VOCÊ", "...Rafa?")
	await fala("", "Só o barulho do chuveiro.")

	# 5. a ligacao
	await esperar_chegar(Vector3(2.9, 0, 3.4), 1.6, "Volte para a sala")
	diretor_ativo = false
	await espera(1.2)
	var toque := _player3d("toque_telefone", Vector3(0.4, 0.8, 3.95), 0, 10.0)
	toque.play()
	toque.finished.connect(toque.play)
	await esperar_usar("telefone", "Atenda o telefone", "ATENDER")
	toque.stop()
	toque.queue_free()
	jog.controle = false
	await jog.virar_para(Vector3(0.4, 0.8, 3.95), 0.5)
	som("fone", -4)
	await fone_ouvido(true)
	volume(musica, -60.0, 1.0)
	await fala("VOCÊ", "Alô?")
	var resp := som("respiracao_tel", -2)
	await espera(2.5)
	await fala("", "Alguém respira do outro lado. Devagar.")
	await fala("VOCÊ", "Alô? Quem é?")
	await espera(1.0)
	await fala("VOZ DE MULHER", "Sai dessa casa.", 0.6)
	if is_instance_valid(resp):
		resp.stop()
	som("linha_muda", -10)
	await espera(1.5)
	await fone_ouvido(false)
	som("fone", -4)
	volume(musica, -26.0, 4.0)
	jog.controle = true

	# 6. o banheiro
	await fala("VOCÊ", "RAFA!")
	diretor_ativo = true
	casa.interagiveis["porta_banheiro"].set_meta("rotulo", "BATER")
	await esperar_usar("porta_banheiro", "Chame o Rafa no banheiro", "BATER")
	diretor_ativo = false
	som3d("batida_porta", Vector3(3.5, 1.2, -4.6), 0)
	await espera(1.2)
	await fala("VOCÊ", "Rafa? Uma velha ligou aqui. Mandou a gente sair da casa.")
	await espera(1.5)
	await fala("", "Ele não responde.")
	await esperar_usar("porta_banheiro", "Abra a porta do banheiro", "ABRIR")
	som3d("clique", Vector3(3.5, 1.0, -4.6), 0)
	await fala("", "Trancada.")
	# silencio: o chuveiro desliga de uma vez
	jog.controle = false
	chuveiro.stop()
	volume(amb_dentro, -40.0, 0.5)
	volume(musica, -60.0, 0.5)
	await espera(2.2)
	som3d("rangido", Vector3(3.5, 1.2, -4.6), 0)
	await abrir(casa.porta_banheiro, 70.0, 3.8)
	await fala("VOCÊ", "...Rafa?")
	jog.controle = true
	volume(tensao, -24.0, 4.0)
	await esperar_chegar(Vector3(2.0, 0, -4.6), 0.8, "Entre no banheiro")
	hud.objetivo("")
	# o espelho embacado
	t = 0.0
	while t < 10.0 and not jog.vendo(casa.espelho.global_position, 22.0):
		t += get_process_delta_time()
		await get_tree().process_frame
	await espera(1.0)
	await fala("", "O espelho está embaçado. Tem um risco de dedo de cima a baixo.")
	await fala("", "Mas o chuveiro está seco.")
	# quando ele desvia o olhar, aparece "SAI" escrito no vapor
	t = 0.0
	while t < 8.0 and jog.vendo(casa.espelho.global_position, 30.0):
		t += get_process_delta_time()
		await get_tree().process_frame
	casa.espelho.material_override = PS1.img("espelho_sai", Color(1, 1, 1), 0.1)
	t = 0.0
	while t < 10.0 and not jog.vendo(casa.espelho.global_position, 22.0):
		t += get_process_delta_time()
		await get_tree().process_frame
	som("stinger", -10)
	await espera(1.5)
	# o susto: silencio, a luz apaga, e ela esta na porta quando ele vira
	volume(tensao, -60.0, 0.3)
	som("pisca", -6)
	casa.luz_banheiro.light_energy = 0.0
	await espera(0.5)
	casa.luz_banheiro.light_energy = 0.8
	var yaw0: float = jog.yaw_graus()
	t = 0.0
	while t < 9.0:
		t += get_process_delta_time()
		if abs(wrapf(jog.yaw_graus() - yaw0, -180.0, 180.0)) > 100.0:
			break
		await get_tree().process_frame
	await _susto_variante()
	await espera(2.0)

	# 7. acordando no chao do banheiro
	rafa.visible = true
	rafa.position = Vector3(2.6, 0, -4.9)
	jog.position = Vector3(1.7, 0, -4.5)
	jog.cabeca.position.y = 0.35
	jog.definir_direcao(-90, 30)
	npc_virar_para(rafa, jog.position, 0.1)
	anim(rafa, "idle")
	await fala("RAFA", "MANO! Mano, acorda!")
	await hud.fade(0.0, 1.2)
	await jog.virar_para(rafa.global_position + Vector3(0, 1.6, 0), 0.8)
	await fala("RAFA", "Eu tava no meu quarto. Ouvi você gritando.")
	await fala("VOCÊ", "Você... você não tava no banho?")
	await fala("RAFA", "Banho? Mano, esse chuveiro tá queimado desde que a gente mudou.")
	await espera(1.0)
	var tw := create_tween()
	tw.tween_property(jog.cabeca, "position:y", Jogador.ALTURA_OLHO, 1.2).set_trans(Tween.TRANS_SINE)
	await tw.finished
	# de pe, volta a olhar o rosto do Rafa (antes ficava mirando o teto)
	await jog.virar_para(rafa.global_position + Vector3(0, 1.55, 0), 0.5)
	await fala("RAFA", "...Tem outra coisa. Ontem o guarda-roupa do meu quarto abriu sozinho.")
	await fala("RAFA", "Tinha uma fita lá dentro. Eu não tive coragem de ouvir.")
	volume(musica, -24.0, 4.0)
	volume(amb_dentro, -10.0, 4.0)
	npc_andar(rafa, [Vector3(4.2, 0, -4.6), Vector3(4.2, 0, -1.8), Vector3(3.0, 0, -1.8), Vector3(2.6, 0, -1.0)])
	jog.controle = true
	hud.controles_visiveis = true

	# 8. a fita
	await esperar_usar("guarda_roupa", "Abra o guarda-roupa do Rafa", "ABRIR")
	som3d("rangido", Vector3(1.8, 1.0, -2.8), -8)
	await abrir(casa.porta_guarda, -105.0, 1.4)
	await esperar_usar("guarda_roupa", "Pegue a fita", "PEGAR FITA")
	casa.fita.visible = false
	som("clique", -6)
	await hud.cartao("FITA 1", "27 / 04 / 1973", 1.2)
	await fala("RAFA", "O gravador tá ali na escrivaninha.")
	await esperar_usar("gravador", "Ouça a fita no gravador", "OUVIR")
	jog.controle = false
	await jog.virar_para(Vector3(2.17, 0.8, -0.3), 0.6)
	som("clique", -2)
	volume(musica, -60.0, 1.0)
	var chiado := _player("fita", "Sfx", -14)
	await espera(1.5)
	await fala("PESQUISADOR (fita)", "Gravação número um. Vinte e sete de abril de mil novecentos e setenta e três.")
	await fala("PESQUISADOR (fita)", "Estou na casa da família, em Guarulhos. Hoje caíram pedras no telhado. Ninguém na rua viu de onde vinham.")
	await fala("PESQUISADOR (fita)", "A filha mais nova diz que viu um homem muito alto no quintal. Diz que ele não tinha rosto.")
	await fala("PESQUISADOR (fita)", "Os fenômenos pioram à noite. Principalmente quando a luz...")
	chiado.stop()
	chiado.queue_free()
	# a energia cai
	som("queda_luz", 0)
	for l in [casa.luz_sala, casa.luz_cozinha, casa.luz_quarto, casa.luz_corredor, casa.luz_banheiro, casa.luz_varanda]:
		l.light_energy = 0.0
	casa.tv_ligada = false
	casa.ventilador_ligado = false
	tv_som.stop()
	geladeira.stop()
	await espera(2.0)
	await fala("RAFA", "...a luz caiu.")
	await espera(1.0)
	som3d("passos_forro", jog.global_position + Vector3(0, 2.9, -0.5), 4)
	await espera(3.5)
	await fala("RAFA", "Mano. Tem alguém andando no forro.")


func final_ato1() -> void:
	await final_parcial("FIM DO ATO 1", "O ATO 2 VEM AÍ  —  A LUZ CAIU")


func final_parcial(titulo: String, sub: String) -> void:
	hud.objetivo("")
	jog.controle = false
	diretor_ativo = false
	await hud.fade(1.0, 2.0)
	volume(musica, -16.0, 2.0)
	await hud.cartao(titulo, sub, 4.0)
	await hud.tela_texto(["Obrigado por testar.", "Conte o que te assustou e o que não assustou."],
		[20, 14], [Color(0.85, 0.82, 0.75), Color(0.6, 0.6, 0.6)], "TOQUE PARA JOGAR DE NOVO")
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- ato 2

const _ENERGIA_LUZES := [1.6, 0.85, 0.75, 0.6, 0.8, 0.7, 0.9]


func _luzes_casa() -> Array:
	return [casa.luz_sala, casa.luz_cozinha, casa.luz_quarto, casa.luz_corredor, casa.luz_banheiro, casa.luz_varanda, casa.luz_salao]


func luz_geral(ligada: bool) -> void:
	var ls := _luzes_casa()
	for i in ls.size():
		ls[i].light_energy = _ENERGIA_LUZES[i] if ligada else 0.0
	casa.ventilador_ligado = ligada
	casa.luar_ligado(not ligada)
	if ligada:
		geladeira.play()
	else:
		geladeira.stop()
		casa.tv_ligada = false
		tv_som.stop()


## Deixa a casa como ela fica no fim do Ato 1 (para comecar o Ato 2 direto nos testes).
func _estado_pos_ato1() -> void:
	casa.cartas_mesa.visible = true
	casa.dinheiro.visible = false
	entregador.visible = false
	casa.porta_quarto.rotation_degrees.y = 160.0
	casa.porta_corredor.rotation_degrees.y = 92.0
	casa.porta_banheiro.rotation_degrees.y = casa.porta_banheiro.get_meta("base", 0.0) + 70.0
	casa.porta_guarda.rotation_degrees.y = casa.porta_guarda.get_meta("base", 0.0) - 105.0
	casa.fita.visible = false
	casa.rasgo_sofa.visible = true
	casa.pizza.visible = true
	luz_geral(false)
	_amb_dentro(true)
	volume(musica, -24.0, 1.0)


## Ato 2 — "A luz caiu": lanterna, quadro de luz no quintal, a mao no muro,
## pedras no telhado, pratos voando, fogo na cortina, fitas 2 e 3, o Rafa em transe.
func ato2() -> void:
	salvar_ato(2)
	ato_atual = 2
	jog.controle = false
	diretor_ativo = false
	hud.objetivo("")
	await hud.fade(1.0, 1.2)
	_estado_pos_ato1()
	casa.porta_quarto.rotation_degrees.y = 245.0    # escancarada, encostada na parede
	await hud.cartao("22:14", "", 2.0)
	celular.hora = "22:14"
	celular.msg("Bella Napoli", "Boa noite. O Edson, que levou o pedido #73 aí, não voltou pra pizzaria. Ele chegou aí?",
		["Chegou. A gente pagou e ele foi.", "Ele ficou parado no portão. De costas."],
		["Estranho. Ele não atende o celular. Se vir ele, avisa a gente, por favor.", "Como assim de costas? Ele não atende o celular. Se vir ele, avisa, por favor."])
	pistas.pegadas()
	pistas.capacete()
	pistas.celular_edson()
	jog.position = Vector3(2.4, 0, -1.3)
	rafa.visible = true
	rafa.position = Vector3(1.3, 0, -1.9)
	rafa.rotation_degrees = Vector3(0, 0, 0)
	anim(rafa, "idle")
	await jog.virar_para(rafa.position + Vector3(0, 1.4, 0), 0.05)
	npc_virar_para(rafa, jog.position, 0.1)
	await hud.fade(0.0, 2.0)
	hud.controles_visiveis = true

	# 1. no escuro, o Rafa conta a verdade
	await fala("RAFA", "Mano... isso tá acontecendo desde que a gente mudou pra cá.")
	await fala("RAFA", "Eu te chamei porque não queria ficar sozinho aqui.")
	await fala("VOCÊ", "E teus pais?")
	await fala("RAFA", "Viajaram. Só voltam segunda.")
	await fala("RAFA", "Tem uma lanterna na cozinha, em cima da pia. O quadro de luz fica no quintal, no muro da vizinha.")
	jog.controle = true

	# 2. a lanterna
	await esperar_usar("lanterna", "Pegue a lanterna na cozinha", "PEGAR")
	casa.lanterna_obj.visible = false
	som("lanterna_click", -4)
	jog.lanterna.visible = true
	await espera(0.6)
	await fala("", "Pilha fraca. Mas acende.")
	diretor_ativo = true

	# 3. a porta dos fundos (a mesma que bateu sozinha)
	casa.interagiveis["porta_pais"].set_meta("rotulo", "ABRIR")
	await esperar_usar("porta_pais", "Saia pela porta dos fundos, no fim do corredor", "ABRIR")
	jog.controle = false
	await fala("", "A porta que estava trancada. Agora está só encostada.")
	som3d("rangido", Vector3(4.25, 1.2, -6.0), -4)
	await abrir(casa.porta_pais, -95.0, 1.6)
	jog.controle = true
	_amb_dentro(false)

	# 4. o quadro de luz e a mao
	casa.interagiveis["quadro_luz"].set_meta("auto_pos", Vector3(8.25, 0, -2.3))
	await esperar_usar("quadro_luz", "Ache o quadro de luz no muro do quintal", "ABRIR")
	jog.controle = false
	diretor_ativo = false
	await jog.virar_para(casa.quadro_luz.global_position, 0.5)
	som("clique", -4)
	var tw := create_tween()
	tw.tween_property(casa.tampa_quadro, "rotation_degrees:y", -110.0, 0.5)
	await espera(0.6)
	await fala("", "Todos os disjuntores desligados. Um por um.")
	volume(musica, -60.0, 1.0)
	await espera(1.6)
	await _mao_no_muro()
	await fala("DONA ZULEICA (do outro lado do muro)", "Ele voltou, né?")
	som("sussurro", -14)
	await fala("DONA ZULEICA (do outro lado do muro)", "Igual em setenta e três.")
	await espera(1.0)
	await fala("VOCÊ", "...Dona Zuleica?")
	await espera(1.5)
	await fala("", "Ninguém responde. Do outro lado do muro só tem mato.")
	jog.controle = true
	await esperar_usar("quadro_luz", "Ligue os disjuntores", "LIGAR")
	som("clique", -2)
	await espera(0.3)
	som("pisca", -6)
	luz_geral(true)
	await espera(0.8)
	await fala("", "A luz voltou. Pelo menos a luz.")

	# 5. volta para dentro: pedras e pratos
	# o Rafa nao e mais o Rafa (1): parado de cara pra parede, sem responder
	# de cara pra porta da frente (longe da cortina, que vai pegar fogo)
	rafa.position = Vector3(1.25, 0, 4.12)
	rafa.rotation_degrees = Vector3.ZERO
	anim(rafa, "idle")
	npc_virar_para(rafa, Vector3(1.25, 0, 6.0), 0.05)
	await esperar_chegar(Vector3(3.1, 0, 3.1), 1.4, "Volte para a sala")
	_amb_dentro(true)
	jog.controle = false
	diretor_ativo = false
	await jog.virar_para(rafa.position + Vector3(0, 1.4, 0), 0.8)
	_vacuo(6.0)
	await espera(1.6)
	await fala("VOCÊ", "Rafa?")
	await espera(2.2)
	await fala("VOCÊ", "...Rafa.")
	await espera(1.4)
	npc_virar_para(rafa, jog.position, 0.12)
	await espera(0.5)
	await fala("RAFA", "Que foi?")
	await fala("RAFA", "Conseguiu? Valeu, mano. Valeu mesmo.")
	# (2): ele sabe o que voce viu sozinho
	await fala("RAFA", "A Dona Zuleica falou com você, né?")
	await espera(0.8)
	await fala("VOCÊ", "...Como você sabe disso?")
	await espera(1.0)
	await fala("RAFA", "Sei lá. Chutei.")
	som3d("pedra", Vector3(3.0, 3.0, 2.0), 2)
	await espera(1.2)
	som3d("pedra", Vector3(1.5, 3.0, 3.0), 2)
	await fala("RAFA", "...")
	som3d("pedras", Vector3(2.5, 3.2, 2.0), 6)
	jog.tremer(0.3)
	await fala("VOCÊ", "Isso é... pedra? No telhado?")
	await fala("RAFA", "Igual na história. Igual no jornal.")
	await _pratos_voam()
	await fala("RAFA", "VEIO DA COZINHA! Ninguém tá lá, mano! Ninguém!")

	# 6. a cortina pega fogo
	await espera(0.8)
	_fogo(true)
	await jog.virar_para(casa.fogo.global_position + Vector3(0, 0.4, 0), 0.5)
	jog.tremer(0.4)
	await fala("RAFA", "A CORTINA! TÁ PEGANDO FOGO!")
	await fala("RAFA", "Tem um balde no tanque, lá no quintal! Corre!")
	volume(tensao, -20.0, 2.0)
	jog.controle = true
	await esperar_usar("tanque", "Pegue o balde no tanque, no quintal", "PEGAR BALDE")
	jog.controle = false
	som("agua_balde", -4)
	casa.balde.visible = false
	await espera(1.0)
	await fala("", "Tem alguma coisa no fundo do tanque. Uma fita. Igual à outra.")
	casa.fita2.visible = false
	jog.controle = true
	await esperar_usar("cortina", "Volte e jogue a água na cortina", "JOGAR ÁGUA")
	jog.controle = false
	som("apagar", 0)
	jog.tremer(0.2)
	await espera(0.4)
	_fogo(false)
	volume(tensao, -60.0, 3.0)
	await espera(1.5)
	await fala("", "Apagou. A cortina virou um pano preto e molhado.")

	# 7. os riscos no braco do Rafa
	rafa.position = Vector3(2.6, 0, 3.0)
	npc_virar_para(rafa, jog.position, 0.2)
	await jog.virar_para(rafa.position + Vector3(0, 1.3, 0), 0.6)
	await fala("RAFA", "Mano... olha meu braço.")
	await fala("", "Três riscos finos no braço dele. Paralelos. Como de unha.")
	await fala("RAFA", "Eu não senti nada. Eu juro que não senti nada.")
	# (3): repete, palavra por palavra, como se fosse a primeira vez
	await espera(1.8)
	await fala("RAFA", "...Esquece. Bora num truco. Quem perder lava a louça.")
	await espera(1.2)
	await fala("VOCÊ", "Rafa. Teu braço tá sangrando.")
	await espera(0.8)
	await fala("RAFA", "...Hã? Eu falei alguma coisa?")

	# 8. a TV liga sozinha: fita 3
	casa.tv_ligada = true
	som3d("estatica", Vector3(4.4, 0.9, 2.2), 2)
	tv_som.play()
	await espera(1.0)
	await jog.virar_para(Vector3(4.4, 0.9, 2.2), 0.5)
	await fala("RAFA", "Eu tirei essa TV da tomada quando a luz caiu...")
	jog.controle = true
	casa.interagiveis["tv"].set_meta("auto_pos", Vector3(3.5, 0, 2.2))
	await esperar_usar("tv", "Olhe a TV", "OLHAR")
	jog.controle = false
	casa.tv_ligada = false
	tv_som.stop()
	som("clique", -4)
	await fala("", "A tampa de trás está solta. Tem uma fita presa lá dentro.")
	await hud.cartao("FITAS 2 E 3", "01/05/1973  —  03/05/1973", 2.5)
	casa.fita3.visible = false
	await fala("RAFA", "O gravador tá no meu quarto.")
	rafa.position = Vector3(1.0, 0, -1.0)
	jog.controle = true
	await esperar_usar("gravador", "Ouça as fitas no gravador do quarto", "OUVIR")
	jog.controle = false
	diretor_ativo = false
	await jog.virar_para(Vector3(2.17, 0.8, -0.3), 0.6)
	som("clique", -2)
	volume(musica, -60.0, 1.0)
	var chiado := _player("fita", "Sfx", -14)
	await espera(1.2)
	await fala("PESQUISADOR (fita)", "Gravação dois. Primeiro de maio. As pedras continuam. Hoje a cortina da sala pegou fogo com todo mundo olhando.")
	await fala("PESQUISADOR (fita)", "Gravação três. Três de maio. Agora eu tenho certeza: não é a casa.")
	await fala("PESQUISADOR (fita)", "Ele escolhe uma pessoa. Gruda nela. E vai atrás dela onde ela for.")
	await fala("PESQUISADOR (fita)", "Quando ele termina de escolher, a pessoa começa a falar com a voz dele.")
	chiado.stop()
	chiado.queue_free()
	await espera(1.0)
	await fala("VOCÊ", "Rafa, você ouviu isso?")
	await espera(1.0)
	rafa.visible = false
	await jog.virar_para(Vector3(1.0, 1.4, -1.0), 0.8)
	await fala("VOCÊ", "...Rafa?")

	# 9. o Rafa em transe no fim do corredor, e a Coisa no teto
	som("queda_luz", 0)
	luz_geral(false)
	await espera(1.2)
	rafa.visible = true
	rafa.position = Vector3(4.25, 0, -5.2)
	rafa.rotation_degrees = Vector3(0, 180, 0)     # de costas para o jogador
	anim(rafa, "idle")
	var coisa_teto: Node3D = casa.modelo("coisa_teto", casa.COISA, 1.9, Vector3(4.25, casa.H, -5.75), 0)
	coisa_teto.rotation_degrees = Vector3(180, 0, 0)
	PS1.tingir(coisa_teto, Color(0.55, 0.53, 0.52))
	coisa_teto.visible = false
	volume(tensao, -24.0, 3.0)
	jog.controle = true
	await esperar_chegar(Vector3(4.25, 0, -2.6), 0.9, "Ache o Rafa")
	jog.controle = false
	await jog.virar_para(rafa.position + Vector3(0, 1.4, 0), 0.6)
	await fala("", "Ele está parado no fim do corredor. De costas. Olhando pra porta.")
	await fala("VOCÊ", "Rafa...?")
	volume(tensao, -60.0, 0.5)
	await espera(1.2)
	som("voz_outra", -2)
	await fala("RAFA (outra voz)", "Você também vai ficar.")
	await espera(0.5)
	var tw2 := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw2.tween_property(rafa, "rotation_degrees:x", -88.0, 0.55)
	tw2.tween_property(rafa, "position:y", 0.12, 0.55)
	await tw2.finished
	som3d("batida_parede", rafa.position + Vector3(0, 0.3, 0), 2)
	jog.tremer(0.3)
	await espera(1.5)
	await fala("VOCÊ", "RAFA!")
	coisa_teto.visible = true
	print("COISA NO TETO")
	jog.controle = true
	hud.objetivo("")
	var t := 0.0
	var ponto: Vector3 = coisa_teto.global_position + Vector3(0, -1.2, 0)
	while t < 12.0:
		t += get_process_delta_time()
		if jog.vendo(ponto, 18.0, false) or (_teste.ends_with("auto") and t > 2.0):
			break
		await get_tree().process_frame
	jog.controle = false
	await jog.virar_para(ponto, 0.25)
	som("stinger", -4)
	await espera(0.9)
	som("lanterna_morre", -2)
	for i in 6:
		jog.lanterna.visible = not jog.lanterna.visible
		await espera(randf_range(0.06, 0.2))
	jog.lanterna.visible = false
	await espera(1.4)
	await impacto_coisa()
	coisa_teto.queue_free()
	await espera(2.5)


## A mao comprida sai da fresta do muro e agarra o pulso.
func _mao_no_muro() -> void:
	print("SUSTO")
	casa.mao.visible = true
	casa.mao.scale = Vector3(0.05, 1, 1)
	som("mao_agarra", 4.0, "Susto")
	som("susto_forte", -6.0, "Susto")
	hud.flash_vermelho()
	jog.tremer(1.2)
	Input.vibrate_handheld(500)
	var tw := create_tween()
	tw.tween_property(casa.mao, "scale:x", 1.0, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await tw.finished
	var cam: Camera3D = jog.camera
	var tw2 := create_tween()
	tw2.tween_property(cam, "rotation_degrees:x", cam.rotation_degrees.x - 18.0, 0.15)
	await espera(1.6)
	var tw3 := create_tween()
	tw3.tween_property(casa.mao, "scale:x", 0.02, 1.8).set_trans(Tween.TRANS_SINE)
	tw3.tween_property(cam, "rotation_degrees:x", 0.0, 0.6)
	await tw3.finished
	casa.mao.visible = false


## Os pratos do escorredor saem voando da cozinha e se espatifam na sala.
func _pratos_voam() -> void:
	var destinos := [Vector3(1.2, 1.4, 4.3), Vector3(0.2, 1.1, 1.0), Vector3(2.0, 0.2, 0.2)]
	for i in 3:
		var pr: Node3D = casa.pratos[i]
		var tw := create_tween()
		tw.tween_property(pr, "position", Vector3(5.2, 1.5, 3.7), 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_property(pr, "position", destinos[i], 0.3)
		tw.parallel().tween_property(pr, "rotation_degrees", Vector3(randf_range(200, 700), randf_range(200, 700), 0), 0.65)
		if i == 0:
			await jog.virar_para(Vector3(4.6, 1.4, 3.7), 0.3)
		await tw.finished
		pr.visible = false
		som3d("prato_quebra", destinos[i], 4)
		jog.tremer(0.25)
		await espera(randf_range(0.3, 0.7))


func _fogo(aceso: bool) -> void:
	casa.fogo.visible = aceso
	if aceso:
		print("FOGO")
		# ninguem fica parado dentro do fogo
		if rafa.visible and Vector2(rafa.position.x - 3.7, rafa.position.z - 4.3).length() < 1.6:
			rafa.position = Vector3(2.4, 0, 2.9)
			npc_virar_para(rafa, casa.fogo.global_position, 0.1)
		var f := _player3d("fogo", casa.fogo.global_position, 0, 7)
		f.name = "som_fogo"
		f.play()
		som("susto_forte", -16)
	else:
		var f := get_node_or_null("som_fogo")
		if f != null:
			f.queue_free()
		casa.luz_fogo.light_energy = 0.0
		for c in casa.cortina_sala.get_children():
			(c as MeshInstance3D).material_override = PS1.mat("cortina", 0.8, Color(0.12, 0.1, 0.09))


func _teste_ato2_tour() -> void:
	hud.preto(0.0)
	_estado_pos_ato1()
	jog.controle = false
	jog.lanterna.visible = true
	var vistas := [
		[Vector3(7.0, 0, -3.6), Vector3(8.98, 1.35, -2.1)],
		[Vector3(3.2, 0, 2.6), Vector3(3.7, 1.3, 4.4)],
		[Vector3(6.6, 0, -2.4), Vector3(8.5, 0.6, -0.6)],
		[Vector3(4.25, 0, -2.6), Vector3(4.25, 1.4, -5.6)],
	]
	casa.mao.visible = true
	_fogo(true)
	rafa.visible = true
	rafa.position = Vector3(4.25, 0, -5.2)
	rafa.rotation_degrees = Vector3(0, 180, 0)
	var coisa_teto: Node3D = casa.modelo("coisa_teto", casa.COISA, 1.9, Vector3(4.25, casa.H, -5.75), 0)
	coisa_teto.rotation_degrees = Vector3(180, 0, 0)
	PS1.tingir(coisa_teto, Color(0.55, 0.53, 0.52))
	for i in vistas.size():
		jog.position = vistas[i][0]
		await get_tree().physics_frame
		await jog.virar_para(vistas[i][1], 0.05)
		await espera(1.5)
		print("TOUR ", i)
		await espera(2.0)


# ---------------------------------------------------------------- ato 3

## A casa como fica no fim do Ato 2 (para comecar o Ato 3 direto).
func _estado_pos_ato2() -> void:
	_estado_pos_ato1()
	_fogo(false)
	for pr in casa.pratos:
		pr.visible = false
	casa.balde.visible = false
	casa.fita2.visible = false
	casa.fita3.visible = false
	casa.lanterna_obj.visible = false
	casa.mao.visible = false
	casa.tampa_quadro.rotation_degrees.y = -110.0
	casa.porta_pais.rotation_degrees.y = casa.porta_pais.get_meta("base", 0.0) - 95.0
	casa.porta_quarto.rotation_degrees.y = 245.0
	casa.porta_guarda.rotation_degrees.y = casa.porta_guarda.get_meta("base", 0.0)
	casa.interagiveis["guarda_roupa"].set_meta("rotulo", "ABRIR")
	jog.lanterna.visible = true
	# a casa conhecida mudou um pouco (o jogador repara, ou nao): sem texto, sem som
	casa.abajur_luz.light_energy = 0.35                     # o abajur da sala aceso sozinho
	casa.porta_banheiro2.rotation_degrees.y = 0.0           # a porta do banheiro de cima, que ficava aberta, fechada
	casa.porta_quarto_pais2.rotation_degrees.y = -105.0     # e a do quarto dos pais escancarada


func _luz_comodo(c: String) -> OmniLight3D:
	match c:
		"sala": return casa.luz_sala
		"cozinha": return casa.luz_cozinha
		"corredor": return casa.luz_corredor
		"quarto": return casa.luz_quarto
		"cima": return casa.luz_corredor2
		"salao": return casa.luz_salao
	return casa.luz_banheiro


func _aceso(zona: String) -> bool:
	return luz_acesa.get(zona, false)


func acender(c: String, remoto := false) -> void:
	if not remoto:
		dupla.avisar_luz(c, true)
		memoria.acendeu(c)
	luz_acesa[c] = true
	_versao_luzes += 1
	casa.interruptores[c].rotation_degrees.x = 20
	som("interruptor", -4)
	var l := _luz_comodo(c)
	som3d("lampada", l.global_position, -8)
	l.light_energy = _ENERGIA_COMODO[c]
	print("LUZ ", c, " ", _acesas(), "/", COMODOS.size())
	if c == "cima" and absf(casa.porta_trancado.rotation_degrees.y) < 5.0:
		_trancado_abre()
	if caca_ativa and coisa_caca.visible and _zona(coisa_caca.global_position) == c:
		_coisa_foge()


func apagar(c: String, remoto := false) -> void:
	if not remoto:
		dupla.avisar_luz(c, false)
	luz_acesa[c] = false
	_versao_luzes += 1
	casa.interruptores[c].rotation_degrees.x = -20
	var l := _luz_comodo(c)
	som3d("lampada", l.global_position, -2)
	print("APAGOU ", c)
	await _piscar(l, 0.7)
	if not _aceso(c):
		l.light_energy = 0.0


func _acesas() -> int:
	var n := 0
	for c in COMODOS:
		if _aceso(c):
			n += 1
	return n


# ---------------------------------------------------------------- A VIZINHA

var _veio_da_vizinha := false


## Entre o Ato 2 e o Ato 3: o Rafa some, a voz dele chama da rua, e a casa da
## Dona Zuleica, que morava ali em 1973. Ela entrega as fitas 4 e 5.
func vizinha() -> void:
	jog.controle = false
	diretor_ativo = false
	hud.objetivo("")
	hud.preto(1.0)
	_estado_pos_ato2()
	luz_geral(false)
	jog.lanterna.visible = false
	volume(musica, -60.0, 0.5)
	volume(tensao, -60.0, 0.5)
	await hud.cartao("A VIZINHA", "MADRUGADA  —  00:52", 2.0)
	celular.hora = "00:52"
	celular.msg("Mãe", "Acordei com um aperto no peito. Me responde quando ver.")
	print("VIZINHA")
	rafa.visible = false
	jog.position = Vector3(4.25, 0, -3.0)
	jog.cabeca.position.y = 0.35
	jog.definir_direcao(0, 60)
	await espera(0.5)
	var resp := _player("respiracao", "Sfx", -10)
	await hud.fade(0.0, 2.5)
	await fala("VOCÊ", "...Rafa?")
	await jog.virar_para(Vector3(4.25, 0.3, -5.2), 1.2)
	var tw := create_tween()
	tw.tween_property(jog.cabeca, "position:y", Jogador.ALTURA_OLHO, 1.2).set_trans(Tween.TRANS_SINE)
	await tw.finished
	som("lanterna_click", -4)
	jog.lanterna.visible = true
	await espera(0.3)
	jog.lanterna.visible = false
	await espera(0.2)
	som("lanterna_click", -4)
	jog.lanterna.visible = true
	resp.stop()
	resp.queue_free()
	await fala("", "A lanterna voltou. Fraca. O Rafa não está mais ali.")
	_rafa_mensagens(1)
	# a porta da frente bate e a voz dele chama la de fora
	som3d("batida_porta", Vector3(1.45, 1.0, 4.5), 4)
	jog.tremer(0.2)
	_abrir_porta(true)
	await espera(1.2)
	await fala("RAFA (lá fora)", "Mano... vem cá fora. Rápido.")
	hud.controles_visiveis = true
	jog.controle = true
	await esperar_chegar(Vector3(1.6, 0, 8.8), 0.9, "Siga a voz do Rafa até o portão")
	som3d("portao", Vector3(1.7, 1.0, 10.1), 0)
	await _abrir_portao(true)
	_amb_dentro(false)

	# 1. a rua: o Rafa parado no meio dela, de costas, olhando a casa da vizinha
	jog.controle = false
	casa.moto.visible = true
	rafa.visible = true
	rafa.rotation_degrees = Vector3.ZERO
	rafa.position = casa.rafa_rua.position
	npc_virar_para(rafa, Vector3(13.6, 0, 9.0), 0.05)
	anim(rafa, "idle")
	jog.controle = true
	pistas.janela_cima()
	await esperar_chegar(Vector3(1.7, 0, 11.0), 0.8, "Saia para a rua")
	jog.controle = false
	await jog.virar_para(rafa.position + Vector3(0, 1.5, 0), 0.8)
	await fala("", "Ele está no meio da rua. Parado. De costas, olhando pra casa da vizinha.")
	await fala("", "A moto do entregador está caída no asfalto. O farol ainda aceso.")
	som3d("uivo", Vector3(-6.0, 1.0, 20.0), -6)
	jog.controle = true
	hud.objetivo("Vá até o Rafa", rafa.position + Vector3(0, 1.0, 0))
	print("OBJETIVO Vá até o Rafa")
	_vulto_na_janela()      # nao espera: so quem olhar pra tras ve
	if _teste.ends_with("auto"):
		await _auto_ir(rafa.position, 3.6)
	while jog.global_position.distance_to(rafa.position) > 4.0:
		await get_tree().process_frame
	jog.controle = false
	hud.objetivo("")
	# os cachorros calam de uma vez e os postes apagam
	await jog.virar_para(rafa.position + Vector3(0, 1.5, 0), 0.4)
	await fala("VOCÊ", "Rafa. Rafa, olha pra mim.")
	_silencio(true)
	await espera(1.2)
	som("pisca", -2, "Susto")
	var e1: float = casa.luz_poste.light_energy
	var e2: float = casa.luz_poste2.light_energy
	casa.luz_poste.light_energy = 0.0
	casa.luz_poste2.light_energy = 0.0
	jog.lanterna.visible = false
	await espera(1.3)
	rafa.visible = false
	casa.luz_poste.light_energy = e1
	casa.luz_poste2.light_energy = e2
	jog.lanterna.visible = true
	_silencio(false)
	som3d("portao", Vector3(13.65, 1.0, 10.1), 2)
	var twp := create_tween().set_trans(Tween.TRANS_SINE)
	twp.tween_property(casa.portao_viz, "rotation_degrees:y", -95.0, 1.45)
	await fala("VOCÊ", "...Rafa?!")
	await jog.virar_para(Vector3(13.65, 1.0, 10.1), 0.6)
	await fala("", "O portão da vizinha abriu sozinho. Tem luz de vela lá dentro.")
	casa.porta_viz.rotation_degrees.y = 180.0 - 35.0
	jog.controle = true
	_piscar(casa.luz_poste2, 2.5)
	await esperar_usar("porta_viz", "Entre na casa da Dona Zuleica", "ENTRAR")
	jog.controle = false
	som3d("porta_abre", Vector3(11.45, 1.0, 4.4), -2)
	var twd := create_tween().set_trans(Tween.TRANS_SINE)
	twd.tween_property(casa.porta_viz, "rotation_degrees:y", 180.0 - 100.0, 1.0)
	await twd.finished
	_amb_dentro(true)

	# 2. a sala da vizinha: velas, fotos de 1973, jornais
	await fala("VOCÊ", "Dona Zuleica? A porta tava aberta...")
	await espera(0.8)
	await fala("", "Ninguém responde. Só o relógio parado e as velas.")
	volume(tensao, -28.0, 4.0)
	jog.controle = true
	await esperar_usar("fotos_viz", "Olhe as fotos na parede", "OLHAR")
	jog.controle = false
	await hud.mostrar_imagem(load("res://texturas/foto1973.png"), "1973. A casa do Rafa, do outro lado do muro. Na janela, aquela figura de novo.")
	await fala("VOCÊ", "Ela guardou tudo. Ela tava aqui.")
	jog.controle = true
	await esperar_usar("jornais_viz", "Leia os jornais na mesinha", "LER")
	jog.controle = false
	som("clique", -8)
	await fala("JORNAL (1973)", "PEDRAS CAEM DO NADA SOBRE CASA EM GUARULHOS")
	await fala("JORNAL (1973)", "FOGO SEM EXPLICAÇÃO. MÓVEIS AMANHECEM CORTADOS. FAMÍLIA NÃO DORME HÁ SEMANAS.")
	await fala("", "Embaixo, escrito à caneta: \"ele voltou em 84\".")
	# 3. barulho na cozinha (falso susto) e ela na janela
	som3d("prato_quebra", Vector3(15.5, 1.0, 2.0), 2)
	jog.tremer(0.15)
	await espera(0.6)
	jog.controle = true
	await esperar_chegar(Vector3(14.5, 0, 2.0), 0.9, "Veja o que caiu na cozinha")
	jog.controle = false
	await fala("", "Uma caneca no chão. Mais nada.")
	await espera(0.8)
	jog.controle = true
	await _relance_janela_viz()
	await espera(1.5)
	som3d("sussurro", Vector3(10.2, 1.4, -5.0), 0)
	await fala("", "Um sussurro. Vem do quarto.")
	casa.porta_quarto_viz.rotation_degrees.y = 180.0 - 100.0
	await esperar_chegar(Vector3(12.6, 0, -1.2), 0.8, "Siga o sussurro até o quarto")

	# 4. ela, de pe, virada para o canto
	jog.controle = false
	await jog.virar_para(casa.zuleica.global_position + Vector3(0, 1.3, 0), 0.8)
	await fala("", "Ela está de pé no canto do quarto. De costas. Rezando baixinho.")
	jog.controle = true
	await esperar_usar("zuleica", "Chame a Dona Zuleica", "CHAMAR")
	jog.controle = false
	await jog.virar_para(casa.zuleica.global_position + Vector3(0, 1.3, 0), 0.5)
	await fala("VOCÊ", "Dona Zuleica...?")
	await fala("ZULEICA (de costas)", "Não acende a luz. Ele tá olhando pela janela.")
	await fala("VOCÊ", "O Rafa sumiu. Eu vi ele na rua e ele... sumiu.")
	await fala("ZULEICA (de costas)", "Sumiu igual a menina sumia. Em setenta e três.")
	await fala("ZULEICA (de costas)", "Eu era moça. Morava aqui mesmo, nessa casa. Vi tudo pelo muro.")
	await fala("ZULEICA (de costas)", "Primeiro foram as pedras no telhado. Depois o dinheiro sumindo da mesa.")
	await fala("ZULEICA (de costas)", "Depois o fogo. Os móveis amanheciam cortados, e ninguém tinha encostado neles.")
	await fala("ZULEICA (de costas)", "Veio um moço com um gravador. Gravou tudo. Ninguém acreditou nele.")
	som3d("rangido", casa.zuleica.global_position, -2)
	var twz := create_tween().set_trans(Tween.TRANS_SINE)
	twz.tween_property(casa.zuleica, "rotation_degrees:y", casa.zuleica.rotation_degrees.y - 170.0, 2.2)
	await twz.finished
	await fala("ZULEICA", "Em oitenta e quatro ele voltou. O moço deixou duas fitas comigo.")
	await fala("ZULEICA", "Disse que um dia alguém daquela casa ia precisar.")
	som("clique", -6)
	await hud.cartao("FITAS 4 E 5", "12/05/1973  —  1984", 1.5)
	await fala("ZULEICA", "Ouve no gravador. E não deixa nenhuma luz apagada naquela casa até o sol nascer.")
	await fala("ZULEICA", "Agora vai. Ele não gosta que eu fale dele.")
	jog.controle = true
	hud.objetivo("Volte para a casa do Rafa", Vector3(1.7, 1.0, 10.6))

	# 5. as velas apagam no caminho: o susto forte da vizinha
	if _teste.ends_with("auto"):
		await _auto_ir(Vector3(12.3, 0, 1.4), 0.0)
	while _zona(jog.global_position) == "quarto_viz":
		await get_tree().process_frame
	jog.controle = false
	casa.velas.clear()
	var tv := create_tween().set_parallel(true)
	for v in casa.velas_todas():
		tv.tween_property(v, "light_energy", 0.0, 0.25)
	som("apagar", -6)
	await espera(1.6)
	await impacto_coisa()
	casa.zuleica.visible = false
	casa.interagiveis["zuleica"].set_meta("ativo", false)
	await espera(1.5)
	await fala("", "As velas apagaram. Do quarto, nenhum som. Nem reza, nem respiração.")
	jog.controle = true
	hud.controles_visiveis = true

	# 6. de volta: o entregador de novo no portao, de costas
	entregador.visible = true
	entregador.rotation_degrees.y = 0
	entregador.position = Vector3(1.7, 0, 11.6)
	await esperar_chegar(Vector3(8.0, 0, 13.0), 2.0, "Volte para a casa do Rafa")
	if _teste.ends_with("auto"):
		await _auto_ir(entregador.position, 4.5)
	while jog.global_position.distance_to(entregador.position) > 5.0:
		await get_tree().process_frame
	som("pisca", -4)
	_piscar(casa.luz_poste, 0.8)
	await espera(0.35)
	entregador.visible = false
	casa.moto.visible = false
	await esperar_chegar(Vector3(1.45, 0, 3.4), 0.9, "Entre em casa")
	jog.controle = false
	som3d("porta_fecha", Vector3(1.45, 1.0, 4.5), -2)
	await _abrir_porta(false)
	som3d("portao_fecha", Vector3(1.7, 1.0, 10.1), -4)
	await _abrir_portao(false)
	_amb_dentro(true)
	_veio_da_vizinha = true
	print("FIM VIZINHA")


## A Coisa olhando pela janela da cozinha da vizinha; some quando e vista.
func _relance_janela_viz() -> void:
	casa.vulto_viz.visible = true
	var alvo: Vector3 = casa.vulto_viz.global_position + Vector3(0, 1.7, 0)
	var t := 0.0
	var visto := 0.0
	while t < 10.0 and visto < 0.5:
		t += get_process_delta_time()
		if jog.vendo(alvo, 20.0, false):
			visto += get_process_delta_time()
		await get_tree().process_frame
	som3d("recuo", alvo, 0)
	var tw := create_tween()
	tw.tween_property(casa.vulto_viz, "position:z", casa.vulto_viz.position.z + 1.5, 0.12).set_trans(Tween.TRANS_EXPO)
	await tw.finished
	casa.vulto_viz.visible = false
	print("RELANCE VIZINHA")


## Ato 3 — "O forro" (parte 1): o Rafa sumiu, fitas 4 e 5, acender a casa inteira
## enquanto a Coisa caca, o Rafa no guarda-roupa, e o alcapao que abre.
func ato3() -> void:
	salvar_ato(3)
	ato_atual = 3
	jog.controle = false
	diretor_ativo = false
	hud.objetivo("")
	hud.preto(1.0)
	_estado_pos_ato2()
	jog.lanterna.visible = false
	for c in COMODOS:
		luz_acesa[c] = false
		casa.interruptores[c].rotation_degrees.x = -20
		_luz_comodo(c).light_energy = 0.0
	volume(musica, -60.0, 0.5)
	volume(tensao, -60.0, 0.5)
	await hud.cartao("01:37", "", 2.0)
	celular.hora = "01:37"
	rafa.visible = false
	if _veio_da_vizinha:
		jog.position = Vector3(1.6, 0, 3.0)
		jog.definir_direcao(-30, -5)
		jog.lanterna.visible = true
		await hud.fade(0.0, 2.0)
		await fala("VOCÊ", "O gravador. Tá no quarto do Rafa.")
		hud.controles_visiveis = true
		jog.controle = true
	else:
		await _ato3_acordar()
	if not _veio_da_vizinha:
		await esperar_usar("fitas45", "Pegue as fitas no chão", "PEGAR")
		casa.fitas45.visible = false
		som("clique", -6)
		await hud.cartao("FITAS 4 E 5", "12/05/1973  —  1984", 1.5)
	await _ato3_fitas()


## Ato 3 sem passar pela vizinha (testes antigos): acorda no corredor, fitas no chao.
func _ato3_acordar() -> void:
	ato_atual = 3
	jog.position = Vector3(4.25, 0, -3.0)
	jog.cabeca.position.y = 0.35
	jog.definir_direcao(0, 60)
	await espera(0.5)
	var resp := _player("respiracao", "Sfx", -10)
	await hud.fade(0.0, 2.5)
	await fala("VOCÊ", "...Rafa?")
	await jog.virar_para(Vector3(4.25, 0.3, -5.2), 1.2)
	var tw := create_tween()
	tw.tween_property(jog.cabeca, "position:y", Jogador.ALTURA_OLHO, 1.2).set_trans(Tween.TRANS_SINE)
	await tw.finished
	som("lanterna_click", -4)
	jog.lanterna.visible = true
	await espera(0.3)
	jog.lanterna.visible = false
	await espera(0.2)
	som("lanterna_click", -4)
	jog.lanterna.visible = true
	resp.stop()
	resp.queue_free()
	await fala("", "A lanterna voltou. Fraca.")
	casa.fitas45.visible = true
	await fala("", "O Rafa não está mais ali. No lugar onde ele caiu, tem duas fitas.")
	_rafa_mensagens(2)
	hud.controles_visiveis = true
	jog.controle = true


## Ato 3, depois das fitas na mao: ouvir, acender a casa, o alcapao.
func _ato3_fitas() -> void:
	await esperar_usar("gravador", "Ouça as fitas no gravador do quarto", "OUVIR")
	jog.controle = false
	await jog.virar_para(Vector3(2.17, 0.8, -0.3), 0.6)
	som("clique", -2)
	var chiado := _player("fita", "Sfx", -14)
	await espera(1.0)
	await fala("PESQUISADOR (fita)", "Gravação quatro. Doze de maio. Descobrimos o que funciona.")
	await fala("PESQUISADOR (fita)", "Ele não entra onde tem luz. Acendemos todas as lâmpadas da casa e chamamos a menina pelo nome até o sol nascer.")
	await fala("PESQUISADOR (fita)", "Gravação cinco. Mil novecentos e oitenta e quatro. Ele voltou. Ele sempre volta pra essa casa.")
	await fala("PESQUISADOR (fita)", "E ele apaga as luzes. Se uma lâmpada ficar apagada quando o dia nascer... ele fica com a pessoa.")
	await fala("PESQUISADOR (fita)", "Quando ele vinha, a menina se escondia debaixo da cama ou atrás da cortina do banheiro. Ele passava direto.")
	await fala("PESQUISADOR (fita)", "A última gravação eu não deixo junto com estas. Escondi atrás do que ninguém dessa casa limpa.")
	chiado.stop()
	chiado.queue_free()
	som3d("pancadas", Vector3(7.0, 1.5, -4.0), 4)
	jog.tremer(0.3)
	await espera(1.5)
	await fala("VOCÊ", "Todas as luzes. Eu tenho que acender a casa inteira.")
	await _noite_escura()

	# 2. acender a casa enquanto a Coisa caca
	_soltar_coisa(Vector3(7.2, 0, -4.2))
	volume(tensao, -26.0, 4.0)
	jog.controle = true
	await _acender_casa()
	caca_ativa = false
	_amb_coisa(0.0)
	if coisa_caca.visible:
		som3d("grito_coisa", coisa_caca.global_position, 2)
	coisa_caca.visible = false
	hud.objetivo("")
	volume(tensao, -60.0, 3.0)
	await espera(1.0)
	await fala("", "A casa inteira acesa. Pela primeira vez na noite, silêncio.")

	# 3. o alcapao abre
	jog.controle = false
	som3d("rangido", Vector3(4.25, 2.6, -4.0), 2)
	casa.buraco_forro.visible = true
	var tw2 := create_tween()
	tw2.tween_property(casa.alcapao, "rotation_degrees:z", -100.0, 1.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await espera(0.6)
	casa.escada.visible = true
	som3d("batida_parede", Vector3(4.25, 1.0, -3.7), 0)
	await espera(1.2)
	await fala("RAFA (do forro)", "Mano...? Tô aqui em cima...")
	await fala("RAFA (do forro)", "Tá muito escuro aqui. Vem me buscar.")
	jog.controle = true
	# ela continua solta: quem subir com alguma luz apagada cai no final "Fica"
	_soltar_coisa(Vector3(7.2, 0, -4.2))
	_caca_volta = 0.0
	await esperar_usar("alcapao", "Suba no forro pelo alçapão do corredor", "SUBIR")
	jog.controle = false
	caca_ativa = false
	_amb_coisa(0.0)
	coisa_caca.visible = false
	casa.interagiveis["fita_extra"].set_meta("ativo", false)
	_recortes_ativos(false)


## NOITE EM DUPLA: sala por codigo, os dois na casa escura com a mesma Coisa (dupla.gd).
func noite_dupla() -> void:
	hud.preto(1.0)
	jog.controle = false
	hud.controles_visiveis = false
	var ok: bool = await dupla.lobby()
	if not ok:
		get_tree().reload_current_scene()
		return
	_estado_pos_ato2()
	ato_atual = 2
	for c in COMODOS:
		luz_acesa[c] = false
	luz_geral(false)
	_amb_dentro(true)
	seed(dupla.semente)       # os dois sorteiam a mesma noite (itens, codigo)
	noite.preparar()
	randomize()
	var ql: StaticBody3D = casa.interagiveis["quadro_luz"]
	ql.set_meta("rotulo", "COLOCAR FUSÍVEL")
	ql.set_meta("ativo", true)
	casa.interagiveis["esconder_beliche"].set_meta("ativo", true)
	casa.interagiveis["esconder_box"].set_meta("ativo", true)
	_recortes_ativos(true)
	jog.position = Vector3(2.4, 0, 2.6) if not dupla.convidado else Vector3(3.3, 0, 2.6)
	jog.definir_direcao(0)
	_soltar_coisa(Vector3(-11.0, 0, 2.5))
	if dupla.convidado:
		coisa_caca.visible = false
	dupla.comecar()
	volume(tensao, -26.0, 4.0)
	hud.preto(0.0)
	hud.controles_visiveis = true
	hud.cartao("NOITE EM DUPLA", "Achem os 3 fusíveis e levem ao quadro de luz. Ela ouve quem corre.", 5.0)
	jog.controle = true
	noite._atualizar_objetivo()
	if _teste == "teste-dupla":
		await _teste_dupla_corpo()
		return
	while noite.fusiveis_postos < 3:
		await get_tree().process_frame
	jog.controle = false
	caca_ativa = false
	coisa_caca.visible = false
	noite.terminar()
	som3d("interruptor", casa.quadro_luz.global_position, 0)
	await espera(1.0)
	await hud.cartao("A LUZ VOLTOU", "Vocês sobreviveram à noite.", 5.0)
	dupla.rede.desconectar()
	dupla.ativa = false
	get_tree().reload_current_scene()


func _teste_dupla_corpo() -> void:
	var papel := "GUEST" if dupla.convidado else "HOST"
	await espera(3.0)
	print(papel, " VEJO_PARCEIRO ", dupla.remoto_ok(), " semente=", dupla.semente, " itens=", noite.itens.size(), " codigo=", noite.codigo)
	if not dupla.convidado:
		jog.position = Vector3(5.0, 0, 2.0)
		var id: String = noite.itens.keys()[0]
		print("HOST PEGA ", id)
		noite._pegar_item(id)
		noite.fusiveis_postos = 0
		acender("sala")
		casa.porta_quarto.rotation_degrees.y += 50.0
		escondido = true
		noite.fusiveis_comigo = 1
		var itens_antes: int = noite.itens.size()
		noite.punir()
		print("HOST PUNIU itens ", itens_antes, "->", noite.itens.size())
		noite.boneca.global_position = Vector3(1.0, 0.0, 1.0)
		for pid in noite.itens:
			if str(noite.itens[pid]["tipo"]).begins_with("pagina"):
				dupla.avisar_pegou(pid)
				break
		await terror_executar("copo_cai")
		await espera(3.0)
		escondido = false
		await espera(1.0)
		print("HOST COISA ", coisa_caca.position.snapped(Vector3(0.1, 0.1, 0.1)), " vis=", coisa_caca.visible, " estado=", noite.estado)
	else:
		await espera(3.0)
		var p: Vector3 = dupla.remoto_pos
		print("GUEST PARCEIRO_EM ", p.snapped(Vector3(0.1, 0.1, 0.1)), " itens=", noite.itens.size())
		print("GUEST SINCRONIA luz_sala=", luz_acesa["sala"], " porta_quarto_delta=", snappedf(casa.porta_quarto.rotation_degrees.y - casa.porta_quarto.get_meta("base", 0.0), 1.0), " remoto_esc_visto=", dupla.remoto_esc)
		print("GUEST BONECA ", noite.boneca.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " copo_caiu=", perturb.copo_caiu if "copo_caiu" in perturb else "?")
		print("GUEST COISA ", coisa_caca.position.snapped(Vector3(0.1, 0.1, 0.1)), " vis=", coisa_caca.visible, " estado=", noite.estado)
		var dsm := OS.get_environment("CASO73_SHOT")
		if dsm != "":
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png(dsm + "/dupla_guest.png")
	await espera(1.0)
	get_tree().quit()


## [NOITE] A energia cai: ela arrancou os 3 fusiveis e espalhou pela casa (noite.gd).
## Sem luz nenhuma, ela patrulha, ouve passo correndo e caca quem ela ve.
func _noite_escura() -> void:
	jog.controle = false
	som("queda_luz", -2)
	jog.tremer(0.3)
	await espera(1.2)
	await fala("", "Um estalo no quintal. A geladeira para de zumbir. A luz da rua, pela janela, some.")
	await fala("VOCÊ", "O quadro de luz.")
	jog.controle = true
	casa.interagiveis["quadro_luz"].set_meta("auto_pos", Vector3(8.25, 0, -2.3))
	await esperar_usar("quadro_luz", "Vá até o quadro de luz no quintal", "ABRIR")
	jog.controle = false
	await jog.virar_para(casa.quadro_luz.global_position, 0.5)
	await fala("", "A tampa está arrancada. Os três fusíveis sumiram. No lugar, marcas de dedo. Dedos compridos demais.")
	await fala("VOCÊ", "Ela espalhou pela casa. Eu tenho que achar.")
	noite.preparar()
	var ql: StaticBody3D = casa.interagiveis["quadro_luz"]
	ql.set_meta("rotulo", "COLOCAR FUSÍVEL")
	ql.set_meta("ativo", true)
	casa.interagiveis["esconder_beliche"].set_meta("ativo", true)
	casa.interagiveis["esconder_box"].set_meta("ativo", true)
	_recortes_ativos(true)
	_soltar_coisa(Vector3(-11.0, 0, 2.5))
	volume(tensao, -26.0, 4.0)
	hud.cartao("", "Correndo, ela escuta. Com a lanterna acesa, ela te vê de longe.", 4.5)
	jog.controle = true
	noite._atualizar_objetivo()
	if _teste.ends_with("auto"):
		await noite.auto_resolver()
	while noite.fusiveis_postos < 3:
		await get_tree().process_frame
	jog.controle = false
	caca_ativa = false
	_amb_coisa(0.0)
	coisa_caca.visible = false
	noite.terminar()
	ql.set_meta("ativo", false)
	ql.set_meta("rotulo", "LIGAR")
	casa.interagiveis["esconder_beliche"].set_meta("ativo", false)
	casa.interagiveis["esconder_box"].set_meta("ativo", false)
	som3d("interruptor", casa.quadro_luz.global_position, 0)
	await espera(0.8)
	await fala("", "O quadro estala. A geladeira volta a zumbir.")
	print("NOITE FIM pegos=", noite.agressao)
	jog.controle = true


## A cacada: acender as 5 luzes. A Coisa apaga as que ela alcanca.
func _acender_casa() -> void:
	var guarda_feito := false
	if not fita_extra_achada:
		casa.interagiveis["fita_extra"].set_meta("ativo", true)
	_recortes_ativos(true)
	casa.interagiveis["esconder_beliche"].set_meta("ativo", true)
	casa.interagiveis["esconder_box"].set_meta("ativo", true)
	while _acesas() < COMODOS.size():
		var versao := _versao_luzes
		var mais_perto := ""
		var dmin := 1e9
		for c in COMODOS:
			var sb: StaticBody3D = casa.interagiveis["luz_" + c]
			sb.set_meta("ativo", not _aceso(c))
			if not _aceso(c):
				var d := sb.global_position.distance_to(jog.global_position)
				if d < dmin:
					dmin = d
					mais_perto = c
		var alvo_sb: StaticBody3D = casa.interagiveis["luz_" + mais_perto]
		hud.objetivo("Acenda todas as luzes da casa (%d/%d)" % [_acesas(), COMODOS.size()], alvo_sb.global_position)
		print("OBJETIVO luzes ", _acesas(), "/", COMODOS.size())
		_ultima_acao = ""
		if _teste.ends_with("auto"):
			await _auto_ir(alvo_sb.get_meta("auto_pos"), 0.0)
			await jog.virar_para(alvo_sb.global_position, 0.3)
			await espera(0.3)
			print("FOCO ", jog.foco != null)
			if not _aceso(mais_perto):
				_ultima_acao = "luz_" + mais_perto
		while not _ultima_acao.begins_with("luz_") and versao == _versao_luzes:
			await get_tree().process_frame
		if _ultima_acao.begins_with("luz_"):
			var c := _ultima_acao.trim_prefix("luz_")
			_ultima_acao = ""
			if not _aceso(c):
				acender(c)
		if _acesas() >= 3 and not guarda_feito:
			guarda_feito = true
			await _susto_guarda_roupa()
	for c in COMODOS:
		casa.interagiveis["luz_" + c].set_meta("ativo", false)
	casa.interagiveis["esconder_beliche"].set_meta("ativo", false)
	casa.interagiveis["esconder_box"].set_meta("ativo", false)


func _soltar_coisa(pos: Vector3) -> void:
	if coisa_caca == null:
		coisa_caca = casa.modelo("coisa_caca", casa.COISA, 2.15, pos, 0)
		PS1.tingir(coisa_caca, Color(0.38, 0.36, 0.35))
		var r := _player3d("rosnado_coisa", Vector3.ZERO, 2, 9)
		r.reparent(coisa_caca, false)
		r.position = Vector3(0, 1.7, 0)
		r.play()
	coisa_caca.position = pos
	coisa_caca.visible = true
	_caca_rota.clear()
	_caca_recalc = 0.0
	_caca_espera = 0.0
	_pego = false
	caca_ativa = true
	print("CACA")


## A luz acendeu em cima dela: guincho, some, e volta pelo quintal depois.
func _coisa_foge() -> void:
	print("COISA FOGE")
	som3d("grito_coisa", coisa_caca.global_position + Vector3(0, 1.5, 0), 4)
	coisa_caca.visible = false
	_caca_volta = 7.0


func _amb_coisa(perto: float) -> void:
	# quando ela esta perto, o ambiente some e a musica de perseguicao sobe
	var p := clampf(perto, 0.0, 1.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Amb"), lerpf(0.0, -30.0, p))
	var cacando := caca_ativa or _forro_caca
	if cacando and not perseguicao.playing:
		perseguicao.play()
		volume(tensao, -60.0, 1.0)
	var alvo := lerpf(-22.0, -4.0, p) if cacando else -60.0
	perseguicao.volume_db = move_toward(perseguicao.volume_db, alvo, 40.0 * get_process_delta_time()) if cacando else alvo
	if not cacando:
		perseguicao.stop()


func _cacar(dt: float) -> void:
	if dupla.ativa and dupla.convidado:
		return      # convidado: a Coisa vem do dono da sala (dupla.gd)
	if lendo or (porta_seg != null and porta_seg.ocupado):
		return
	if not coisa_caca.visible:
		_amb_coisa(0.0)
		_caca_volta -= dt
		if _caca_volta <= 0.0 and not _pego:
			coisa_caca.position = Vector3(7.2, 0, -4.2)
			coisa_caca.visible = true
			_caca_rota.clear()
		return
	var zc := _zona(coisa_caca.global_position)
	var zj := _zona(jog.global_position)
	var alvo_p: Vector3 = alvo_info(coisa_caca.global_position)["pos"]
	var dist := Vector2(coisa_caca.global_position.x - alvo_p.x, coisa_caca.global_position.z - alvo_p.z).length()
	_amb_coisa(1.0 - (Vector2(coisa_caca.global_position.x - jog.global_position.x, coisa_caca.global_position.z - jog.global_position.z).length() - 1.5) / 5.0)
	coisa_caca.position.y = 0.03 * sin(Time.get_ticks_msec() * 0.006)
	if _aceso(zc):
		_coisa_foge()
		return
	# escondido: ela vem ate perto, fareja uns segundos e vai embora pelo quintal
	var destino := Vector3(alvo_p.x, 0, alvo_p.z)
	if noite.ativa:
		# casa sem luz: ela patrulha, ouve e so caca quem ela ve (noite.gd)
		destino = noite.destino(coisa_caca, dist, dt)
	if escondido and dist < 1.3:
		_caca_perdeu += dt
	if _caca_perdeu > 0.0 and escondido and _caca_perdeu < 3.5 and dist < 1.3:
		return
	if _caca_perdeu >= 3.5 or (_caca_perdeu > 0.0 and escondido):
		destino = Vector3(7.2, 0, -4.2)
	if not escondido and _caca_perdeu > 0.0 and _zona(coisa_caca.global_position) == "quintal":
		_caca_perdeu = 0.0
	_caca_recalc -= dt
	if _caca_recalc <= 0.0 or _caca_rota.is_empty():
		_caca_recalc = 0.8
		_caca_rota = _rota_portas(zc, _zona(destino))
		_caca_rota.append(destino)
		# nao volta para um ponto de porta que ja ficou para tras
		while _caca_rota.size() > 1:
			var p0: Vector3 = _caca_rota[0]
			var p1: Vector3 = _caca_rota[1]
			if Vector2(coisa_caca.position.x - p1.x, coisa_caca.position.z - p1.z).length() < Vector2(p0.x - p1.x, p0.z - p1.z).length():
				_caca_rota.pop_front()
			else:
				break
	var alvo: Vector3 = _caca_rota[0]
	var za := _zona(alvo)
	if za != zc and _aceso(za):
		# para na porta do comodo aceso e, depois de um tempo, apaga a luz dele
		_caca_espera += dt
		if _caca_espera > 8.0:
			_caca_espera = 0.0
			apagar(za)
		return
	var d := alvo - coisa_caca.position
	d.y = 0
	if d.length() < 0.15:
		_caca_rota.pop_front()
		return
	coisa_caca.position += d.normalized() * min(VEL_COISA * (noite.vel_mult() if noite.ativa else 1.0) * dt, d.length())
	coisa_caca.rotation.y = lerp_angle(coisa_caca.rotation.y, atan2(d.x, d.z), 0.15)
	if dist < 0.95 and alvo_info(coisa_caca.global_position)["remoto"]:
		return      # alcancou o parceiro: dupla.gd avisa o convidado ("pego")
	if dist < 0.95 and not _aceso(zj) and not _pego and jog.controle:
		if _teste.ends_with("auto"):
			print("PEGO (ignorado no teste)")
			_coisa_foge()
		else:
			_pegar()


## Alguem (voce ou o parceiro) esta olhando para esse ponto? (casa muda so mexe no que ninguem ve)
func vendo_alguem(p: Vector3, fov: float) -> bool:
	if jog.vendo(p, fov, false):
		return true
	return dupla != null and dupla.ativa and dupla.remoto_ve(p, fov)


## Quem a Coisa persegue: o jogador mais perto dela (em dupla, o parceiro tambem conta).
func alvo_info(desde: Vector3) -> Dictionary:
	var d := {"pos": jog.global_position, "lant": noite.lanterna_on, "corre": jog.correndo, "remoto": false, "esc": escondido}
	if dupla != null and dupla.ativa and not dupla.convidado and dupla.remoto_ok():
		var rp: Vector3 = dupla.remoto_pos
		if desde.distance_to(rp) < desde.distance_to(jog.global_position):
			d = {"pos": rp, "lant": dupla.remoto_lant, "corre": dupla.remoto_corre, "remoto": true, "esc": dupla.remoto_esc}
	return d


## Botao "olhar para tras": vira 180 graus rapido. Com a presenca seguindo, pode haver algo.
func _virar_tras() -> void:
	if not jog.controle or escondido or _virando:
		return
	_virando = true
	memoria.olhou_atras()
	var yaw := deg_to_rad(jog.yaw_graus())
	var f := Vector3(-sin(yaw), 0.0, -cos(yaw))      # para onde ele olha
	var alvo: Vector3 = jog.camera.global_position - f * 5.0
	alvo.y = jog.camera.global_position.y
	await jog.virar_para(alvo, 0.22)
	_virando = false
	presenca.olhou_atras()


var _virando := false


func _pegar() -> void:
	if _pego:
		return
	analise.marcar("pego")
	_pego = true
	caca_ativa = false
	_amb_coisa(0.0)
	coisa_caca.visible = false
	await impacto_coisa()
	await espera(2.5)
	jog.position = Vector3(2.6, 0, 2.0) if _aceso("sala") else Vector3(4.25, 0, -2.0)
	await hud.fade(0.0, 1.5)
	if noite.ativa:
		await fala("", noite.punir())
	else:
		# ser pego custa caro: ela apaga duas das luzes que voce ja tinha acendido
		var acesas: Array = COMODOS.filter(func(c: String) -> bool: return _aceso(c))
		acesas.shuffle()
		for c in acesas.slice(0, 2):
			apagar(c)
		await fala("", "Ela me pegou. Mas me soltou. E apagou luz que eu tinha acendido." if not acesas.is_empty() else "Ela me pegou. Mas me soltou. Ainda não acabou.")
	jog.controle = true
	_caca_volta = 6.0
	_pego = false
	caca_ativa = true


## [SUSTO] Esconder no guarda-roupa... e o Rafa ja esta la dentro, de olhos brancos.
func _susto_guarda_roupa() -> void:
	caca_ativa = false
	_amb_coisa(0.0)
	coisa_caca.visible = false
	som3d("pancadas", Vector3(4.25, 1.4, -5.5), 6)
	jog.tremer(0.4)
	await fala("", "Ela está vindo. Rápido!")
	casa.interagiveis["guarda_roupa"].set_meta("auto_pos", Vector3(1.8, 0, -1.9))
	await esperar_usar("guarda_roupa", "Esconda-se no guarda-roupa do quarto", "ESCONDER")
	jog.controle = false
	# silencio antes do susto
	volume(tensao, -60.0, 0.3)
	await jog.virar_para(Vector3(1.78, 1.5, -3.0), 0.3)
	await espera(1.2)
	rafa.visible = true
	rafa.position = Vector3(1.78, 0, -2.78)
	rafa.rotation_degrees = Vector3(0, 0, 0)
	anim(rafa, "idle")
	PS1.tingir(rafa, Color(0.55, 0.56, 0.64))
	var olhos := Node3D.new()
	rafa.add_child(olhos)
	for x in [-0.042, 0.042]:
		casa.caixa(Vector3(x - 0.022, 1.478, 0.1), Vector3(x + 0.022, 1.505, 0.16), PS1.liso(Color(1, 1, 1), 3.0), false, olhos)
	print("SUSTO")
	await abrir(casa.porta_guarda, -105.0, 0.18)
	som("susto_forte", 4.0, "Susto")
	som("voz_outra", -2)
	hud.flash_vermelho()
	jog.tremer(1.3)
	Input.vibrate_handheld(600)
	await jog.virar_para(Vector3(1.78, 1.55, -3.1), 0.15)
	await fala("RAFA (outra voz)", "Achou.")
	casa.luz_quarto.light_energy = 0.0
	await espera(0.25)
	rafa.visible = false
	olhos.queue_free()
	PS1.tingir(rafa, Color.WHITE)
	casa.luz_quarto.light_energy = _ENERGIA_COMODO["quarto"] if _aceso("quarto") else 0.0
	await espera(1.0)
	await abrir(casa.porta_guarda, 0.0, 0.6)
	await fala("VOCÊ", "Aquilo não era o Rafa. Não era.")
	casa.interagiveis["guarda_roupa"].set_meta("ativo", false)
	volume(tensao, -26.0, 3.0)
	jog.controle = true
	_soltar_coisa(Vector3(7.2, 0, -4.2))


func _teste_ato3_tour() -> void:
	hud.preto(0.0)
	_estado_pos_ato2()
	jog.controle = false
	for c in COMODOS:
		luz_acesa[c] = false
	luz_geral(false)
	casa.luz_corredor.light_energy = 0.6
	casa.buraco_forro.visible = true
	casa.alcapao.rotation_degrees.z = -100
	casa.escada.visible = true
	casa.fitas45.visible = true
	_soltar_coisa(Vector3(4.25, 0, -1.3))
	caca_ativa = false
	rafa.visible = true
	rafa.position = Vector3(1.78, 0, -2.78)
	rafa.rotation_degrees = Vector3.ZERO
	PS1.tingir(rafa, Color(0.55, 0.56, 0.64))
	casa.porta_guarda.rotation_degrees.y = casa.porta_guarda.get_meta("base", 0.0) - 105.0
	var olhos := Node3D.new()
	rafa.add_child(olhos)
	for x in [-0.042, 0.042]:
		casa.caixa(Vector3(x - 0.022, 1.478, 0.1), Vector3(x + 0.022, 1.505, 0.16), PS1.liso(Color(1, 1, 1), 3.0), false, olhos)
	var vistas := [
		[Vector3(4.25, 0, 1.2), Vector3(4.25, 1.4, -1.3)],
		[Vector3(2.0, 0, -1.6), Vector3(1.78, 1.55, -3.1)],
		[Vector3(4.25, 0, -2.4), Vector3(4.25, 2.2, -3.9)],
		[Vector3(3.0, 0, 0.6), Vector3(3.25, 1.3, 0.0)],
	]
	for i in vistas.size():
		jog.position = vistas[i][0]
		await get_tree().physics_frame
		await jog.virar_para(vistas[i][1], 0.05)
		await espera(1.5)
		print("TOUR ", i, " ", jog.global_position, " coisa ", coisa_caca.global_position, coisa_caca.visible)
		await espera(2.0)


# ---------------------------------------------------------------- o forro e os finais

func _f(v: Vector3) -> Vector3:
	return casa.FORRO + v


## Ato 3, parte 2: o forro. A Coisa aparece inteira, a perseguicao pelas vigas,
## e chamar o Rafa pelo nome ate o dia nascer. O final depende das luzes.
func forro() -> void:
	ato_atual = 4
	var todas := _acesas() == COMODOS.size()
	print("FORRO todas_acesas=", todas, " fita_extra=", fita_extra_achada)
	jog.controle = false
	hud.objetivo("")
	await hud.fade(1.0, 1.0)
	som("rangido", -6)
	casa.frestas_casa(todas)
	casa.amanhecer(0.0)
	jog.position = _f(Vector3(0.9, 0, 0))
	jog.definir_direcao(-90, -5)
	rafa.visible = true
	rafa.position = _f(Vector3(casa.FORRO_L - 1.2, -0.5, 0))
	# uma vela acesa perto do Rafa: o unico ponto de luz, no fim do tunel escuro
	if _vela_forro == null:
		_vela_forro = OmniLight3D.new()
		_vela_forro.light_color = Color(1.0, 0.62, 0.3)
		_vela_forro.light_energy = 0.9
		_vela_forro.omni_range = 7.5
		casa.add_child(_vela_forro)
		_vela_forro.global_position = _f(Vector3(casa.FORRO_L - 0.4, 0.5, 0.35))   # atras dele: so a silhueta
		var tw_v := create_tween().set_loops()
		tw_v.tween_property(_vela_forro, "light_energy", 0.65, 0.4)
		tw_v.tween_property(_vela_forro, "light_energy", 0.95, 0.5)
	rafa.rotation_degrees = Vector3(0, 90, 0)   # de costas para quem chega
	anim(rafa, "idle")
	PS1.tingir(rafa, Color(0.8, 0.8, 0.85))
	if coisa_forro == null:
		# a mesma criatura do susto (a de terno, alta demais): continuidade, e ela nao some no escuro
		coisa_forro = casa.modelo("coisa_forro", "res://modelos/criatura_boca.glb", 2.2, _f(Vector3(6.9, 0, 0)), -90)
		PS1.tingir(coisa_forro, Color(0.75, 0.73, 0.7))
		var r := _player3d("rosnado_coisa", Vector3.ZERO, 4, 10)
		r.reparent(coisa_forro, false)
		r.position = Vector3(0, 1.7, 0)
	coisa_forro.visible = false
	volume(tensao, -60.0, 0.5)
	await espera(0.8)
	await hud.fade(0.0, 1.5)
	await fala("", "O forro. Quente, apertado, cheiro de poeira e de papel velho.")
	if not todas:
		await fala("", "Pelas frestas do assoalho, uma parte da casa lá embaixo está escura.")
	await fala("", "Lá no fundo, ajoelhado de costas, o Rafa.")
	jog.controle = true

	# 1. [SUSTO] o Rafa de costas. Silencio. Ele avisa. VOCE vira... e ela esta na sua cara.
	#    (estudo: a espera assusta mais; o "olhe para tras" do P.T.; o jogador vira sozinho)
	volume(amb_dentro, -60.0, 3.0)
	volume(tensao, -60.0, 2.0)
	var resp := som("respiracao", -10.0)
	await esperar_usar("rafa_forro", "Vá até o Rafa", "TOCAR NO OMBRO")
	jog.controle = false
	await espera(1.4)       # nada. so a respiracao.
	if is_instance_valid(resp):
		resp.stop()
	await espera(1.2)       # silencio total
	som("sussurro", -2.0)
	await fala("RAFA", "(sem virar)  ...tá atrás de você.")
	await espera(0.6)
	jog.controle = true
	hud.objetivo("")
	var yaw0: float = jog.yaw_graus()
	var t0 := 0.0
	var virou := false
	while t0 < 6.0:
		t0 += get_process_delta_time()
		if absf(angle_difference(deg_to_rad(jog.yaw_graus()), deg_to_rad(yaw0))) > deg_to_rad(110):
			virou = true
			break
		if _teste.ends_with("auto") and not _teste.begins_with("video") and t0 > 1.0:
			break
		await get_tree().process_frame
	jog.controle = false
	if not virou:
		# demorou: o bafo no pescoco, e a cabeca vira sozinha
		var atras: Vector3 = jog.camera.global_position + jog.camera.global_transform.basis.z * 1.2
		som3d("rosnado_coisa", atras, 6)
		await espera(0.9)
		await jog.virar_para(Vector3(atras.x, jog.camera.global_position.y, atras.z), 0.14)
	print("SUSTO FORRO virou=", virou)
	_rosto_forcado = 1          # o alto de boca esticada
	await impacto_coisa(3, "rugido")
	_rosto_forcado = -1
	jog.lanterna.visible = false
	await espera(1.2)
	hud.preto(0.0)
	jog.lanterna.visible = true
	som("lanterna_click", -4)
	await fala("", "Sumiu. Mas o rosnado continua. Lá no fundo do forro.")
	# ela fica no escuro, no comeco do forro, e vem chegando a cada vez que voce chama
	# depois do susto, nada: ela so volta a ser vista quando voce chama o Rafa
	coisa_forro.position = _f(Vector3(casa.FORRO_L - 9.6, 0, 0))
	coisa_forro.visible = false
	coisa_forro.look_at(Vector3(jog.global_position.x, coisa_forro.global_position.y, jog.global_position.z), Vector3.UP)
	coisa_forro.rotate_y(PI)
	coisa_forro.get_child(coisa_forro.get_child_count() - 1).play()
	volume(tensao, -22.0, 2.0)
	jog.controle = true

	# 3. chamar o Rafa pelo nome ate o sol nascer
	var gritos := ["Rafa.", "Rafa! Acorda!", "RAFAEL! Olha pra mim!", "RAFA! Volta, mano!"]
	for i in gritos.size():
		await esperar_usar("rafa_forro", "Chame o Rafa pelo nome (%d/4)" % (i + 1), "CHAMAR")
		jog.controle = false
		await fala("VOCÊ", gritos[i])
		coisa_forro.position.x += 1.5
		coisa_forro.visible = i >= 1
		som3d("rangido", coisa_forro.global_position, -8)
		casa.amanhecer((i + 1) / 5.0)
		jog.tremer(0.15)
		jog.controle = true
	jog.controle = false
	_ultima_acao = ""
	await jog.virar_para(coisa_forro.global_position + Vector3(0, 1.95, 0), 0.5)   # o rosto dela, la em cima
	await fala("", "Ela está a um braço de distância. E entre as telhas... o céu está clareando.")
	var t := 0.0
	while t < 2.5:
		t += get_process_delta_time()
		casa.amanhecer(0.8 + 0.2 * t / 2.5)
		await get_tree().process_frame
	if fita_extra_achada and todas:
		await final_amanhecer(true)
	elif todas:
		await final_amanhecer(false)
	else:
		await final_fica()


## Perseguicao: a Coisa vem em linha reta atras do jogador.
func _caca_forro(dt: float) -> void:
	var alvo := jog.global_position
	var d := alvo - coisa_forro.global_position
	d.y = 0
	var dist := d.length()
	_amb_coisa(1.0 - (dist - 1.5) / 5.0)
	if dist > 0.05:
		coisa_forro.global_position += d.normalized() * 1.45 * dt
		coisa_forro.rotation.y = lerp_angle(coisa_forro.rotation.y, atan2(d.x, d.z), 0.2)
	if dist < 0.95 and jog.controle and not _pego:
		if _teste.ends_with("auto"):
			print("PEGO (ignorado no teste)")
			coisa_forro.global_position = _f(Vector3(0.3, 0, 0))
		else:
			_pegar_forro()


func _pegar_forro() -> void:
	_pego = true
	_forro_caca = false
	coisa_forro.visible = false
	await impacto_coisa()
	await espera(2.0)
	jog.position = _f(Vector3(4.0, 0, 0.9))
	jog.definir_direcao(-90)
	coisa_forro.position = _f(Vector3(0.3, 0, 0))
	await hud.fade(0.0, 1.2)
	coisa_forro.visible = true
	jog.controle = true
	_pego = false
	_forro_caca = true


## Anda pelos pontos (so no teste automatico).
func esperar_chegar_rota(pontos: Array) -> void:
	for p in pontos:
		await jog.andar_ate(p, 2.2)


func final_amanhecer(arquivo: bool) -> void:
	print("FINAL AMANHECER" if not arquivo else "FINAL ARQUIVO")
	_amb_coisa(0.0)
	som3d("grito_coisa", coisa_forro.global_position + Vector3(0, 1.5, 0), 4)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(coisa_forro, "scale", Vector3(1.4, 0.01, 1.4), 1.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await tw.finished
	coisa_forro.visible = false
	coisa_forro.scale = Vector3.ONE
	coisa_forro.get_child(coisa_forro.get_child_count() - 1).stop()
	volume(tensao, -60.0, 2.0)
	await espera(1.2)
	PS1.tingir(rafa, Color.WHITE)
	var tw2 := create_tween()
	tw2.tween_property(rafa, "rotation_degrees:y", -90.0, 1.2)
	await jog.virar_para(rafa.global_position + Vector3(0, 0.9, 0), 0.8)
	await fala("RAFA", "...mano?")
	await fala("RAFA", "Que lugar é esse? Por que tá tudo... eu tava no corredor...")
	await fala("", "Ele começa a chorar. É a voz dele. É o Rafa.")
	await fala("VOCÊ", "Acabou. Já é de dia. Acabou.")
	await hud.fade(1.0, 2.5)
	await hud.cartao("05:47", "DOMINGO", 2.0)
	celular.hora = "05:47"
	await _virada_celular()
	if arquivo:
		await _final_arquivo()
		return
	som("portao", -10)
	await fala("DONA ZULEICA", "Vocês passaram a noite inteira acordados, né? Eu ouvi.")
	await fala("DONA ZULEICA", "Guardei isso por cinquenta anos. Era da família que morava aí.")
	await hud.mostrar_imagem(load("res://texturas/foto1973.png"), "Abril de 1973. A família na frente da casa. E na janela da sala...")
	await fala("DONA ZULEICA", "Ele sempre volta. Mas hoje vocês ganharam.")
	celular.msg("Rafa", "amanhã meus pais viajam de novo. vem?", [], [], true)
	await espera(3.0)
	await _epilogo("amanhecer")
	await _creditos("FINAL: AMANHECER", "Você trouxe o Rafa de volta.")


func final_fica() -> void:
	print("FINAL FICA")
	_amb_coisa(0.0)
	# a Coisa nao some: ela entra no Rafa
	var tw := create_tween()
	tw.tween_property(coisa_forro, "global_position", rafa.global_position + Vector3(0, 0.5, 0), 1.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	som("susto_forte", -4.0, "Susto")
	await tw.finished
	coisa_forro.visible = false
	coisa_forro.get_child(coisa_forro.get_child_count() - 1).stop()
	jog.tremer(0.8)
	await espera(1.5)
	var tw2 := create_tween()
	tw2.tween_property(rafa, "rotation_degrees:y", -90.0, 2.0)
	await jog.virar_para(rafa.global_position + Vector3(0, 0.9, 0), 0.8)
	await fala("RAFA", "...")
	som("voz_outra", -2)
	await fala("RAFA (outra voz)", "Valeu por ficar, mano.")
	await hud.fade(1.0, 0.3)
	volume(tensao, -60.0, 0.5)
	await espera(2.0)
	await hud.cartao("TRÊS SEMANAS DEPOIS", "", 2.5)
	som("notificacao", -4)
	await espera(0.8)
	await fala("RAFA (áudio)", "Mano, meus pais viajaram de novo. Vem dormir aqui hoje? A gente pede pizza.")
	await _epilogo("fica")
	await _creditos("FINAL: FICA", "Uma lâmpada ficou apagada.")


func _final_arquivo() -> void:
	som("clique", -2)
	var chiado := _player("fita", "Sfx", -14)
	await espera(1.0)
	await fala("PESQUISADOR (fita sem data)", "Última gravação. Isso eu não contei pra família.")
	await fala("PESQUISADOR (fita sem data)", "Os fenômenos só aconteciam quando um deles estava em casa. Sempre o mesmo.")
	await fala("PESQUISADOR (fita sem data)", "Talvez não exista coisa nenhuma. Talvez seja alguém vivo. Aqui dentro.")
	chiado.stop()
	chiado.queue_free()
	# voce dorme no sofa; no escuro do corredor, o Rafa olha
	casa.amanhecer(0.0)
	luz_geral(false)
	casa.tv_ligada = true
	jog.position = Vector3(1.35, 0, 2.2)
	jog.cabeca.position = Vector3(-0.55, 0.75, 0)
	jog.definir_direcao(-25, 8)
	rafa.visible = true
	rafa.scale = Vector3.ONE
	rafa.position = Vector3(4.1, 0, 0.25)
	rafa.rotation_degrees = Vector3(0, 0, 0)
	npc_virar_para(rafa, jog.position, 0.05)
	var olhos := Node3D.new()
	rafa.add_child(olhos)
	for x in [-0.042, 0.042]:
		casa.caixa(Vector3(x - 0.02, 1.478, 0.1), Vector3(x + 0.02, 1.505, 0.16), PS1.liso(Color(1, 1, 1), 2.0), false, olhos)
	await hud.fade(0.0, 3.0)
	await espera(3.5)
	await fala("", "...")
	await espera(2.0)
	await hud.fade(1.0, 0.1)
	olhos.queue_free()
	await _epilogo("arquivo")
	await _creditos("FINAL SECRETO: ARQUIVO", "Nada foi explicado.")


## Epilogo em texto: o que aconteceu depois, com cada pessoa (estilo "Garagem de Mistvale").
func _epilogo(tipo: String) -> void:
	hud.objetivo("")
	jog.controle = false
	await hud.fade(1.0, 1.2)
	var linhas: Array = []
	match tipo:
		"amanhecer":
			linhas.append("O Rafa não lembra de nada depois do corredor. Até hoje ele acha que eu inventei metade.")
		"fica":
			linhas.append("O Rafa voltou pra escola na segunda. Rindo das mesmas piadas. Ninguém notou nada. Eu notei: ele nunca mais apagou a luz do quarto.")
		_:
			linhas.append("Eu nunca contei pra ninguém o que ouvi naquela última fita. Nem pro Rafa.")
	linhas.append("O Edson, o entregador, voltou a trabalhar três semanas depois. Nunca mais aceitou pedido na Rua Itapetininga.")
	linhas.append("A Dona Zuleica morreu em 2019. Na gaveta da cozinha dela, a família achou centenas de bilhetes iguais: \"NÃO DEIXEM A CASA NO ESCURO\". Ela passou cinquenta anos avisando quem morava ali.")
	linhas.append("Os pais do Rafa venderam a casa no ano seguinte. Pelo mesmo preço baixo.")
	linhas.append("Quando eu cheguei em casa, meu pai estava sentado na cozinha com a minha mãe. Ele não voltou a morar com a gente. Mas naquela manhã ele ficou.")
	linhas.append("Às vezes, quando o celular vibra de madrugada, eu ainda olho quem mandou antes de abrir.")
	print("EPILOGO ", tipo)
	var c1 := Color(0.85, 0.82, 0.75)
	await hud.tela_texto(linhas.slice(0, 3), [14, 14, 14], [c1, c1, c1])
	await hud.tela_texto(linhas.slice(3), [14, 14, 16], [c1, c1, Color(0.95, 0.75, 0.55)])


func _creditos(titulo: String, sub: String) -> void:
	hud.objetivo("")
	jog.controle = false
	_amb_coisa(0.0)
	await hud.fade(1.0, 1.5)
	volume(musica, -16.0, 2.0)
	await hud.cartao(titulo, sub, 3.5)
	await hud.tela_texto(["CASO 73",
		"Inspirado no caso de Guarulhos (1973). Nomes, personagens e acontecimentos foram alterados.",
		"Existem três finais. Você viu um.",
		"Recortes de jornal encontrados: %d de 5   ·   Descobertas na casa: %d de %d" % [maxi(recortes_achados().size(), recortes_lidos.size()), maxi(descobertas.achadas_sempre(), descobertas.total()), descobertas.LISTA.size()],
		"Música: Cleyton Kauffman, yd  ·  Rosnados: silent beast growls (OpenGameArt, CC0)"],
		[30, 13, 13, 12, 10], [Color(0.85, 0.2, 0.15), Color(0.8, 0.8, 0.75), Color(0.55, 0.55, 0.55), Color(0.6, 0.55, 0.42), Color(0.45, 0.45, 0.45)], "TOQUE PARA VOLTAR AO MENU")
	print("RELATORIO\n", analise.relatorio())
	print("CREDITOS")
	get_tree().reload_current_scene()


## Confere cada lugar sorteavel da noite: livre de colisao e visivel (foto em CASO73_SHOT).
func _teste_pontos() -> void:
	hud.preto(0.0)
	_estado_pos_ato2()
	luz_geral(true)
	jog.controle = false
	var pasta := OS.get_environment("CASO73_SHOT")
	var marca := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.12)
	marca.mesh = bm
	marca.material_override = PS1.liso(Color(1, 0.1, 0.1), 2.0)
	add_child(marca)
	await get_tree().physics_frame
	for nome in noite.PONTOS:
		var p: Vector3 = noite.PONTOS[nome]
		marca.global_position = p + Vector3(0, 0.06, 0)
		var base := Vector3(p.x, p.y if p.y > 1.0 else 0.0, p.z)
		var achou := false
		for k in 8:
			var a := k * PI / 4.0
			var c := base + Vector3(cos(a), 0, sin(a)) * 1.3
			if noite.ponto_livre(c) and _zona(c) == _zona(base):
				jog.position = c
				achou = true
				break
		await get_tree().physics_frame
		await jog.virar_para(p, 0.05)
		await espera(0.4)
		print("PONTO ", nome, " livre=", noite.ponto_livre(p), " jogador=", achou, " zona=", _zona(p))
		if pasta != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/p_%s.png" % [pasta, nome])
	get_tree().quit()


func _teste_forro_tour() -> void:
	hud.preto(0.0)
	jog.controle = false
	jog.lanterna.visible = true
	casa.frestas_casa(true)
	rafa.visible = true
	rafa.position = _f(Vector3(casa.FORRO_L - 1.2, -0.5, 0))
	# uma vela acesa perto do Rafa: o unico ponto de luz, no fim do tunel escuro
	if _vela_forro == null:
		_vela_forro = OmniLight3D.new()
		_vela_forro.light_color = Color(1.0, 0.62, 0.3)
		_vela_forro.light_energy = 0.9
		_vela_forro.omni_range = 7.5
		casa.add_child(_vela_forro)
		_vela_forro.global_position = _f(Vector3(casa.FORRO_L - 0.4, 0.5, 0.35))   # atras dele: so a silhueta
		var tw_v := create_tween().set_loops()
		tw_v.tween_property(_vela_forro, "light_energy", 0.65, 0.4)
		tw_v.tween_property(_vela_forro, "light_energy", 0.95, 0.5)
	rafa.rotation_degrees = Vector3(0, 90, 0)
	coisa_forro = casa.modelo("coisa_forro", casa.COISA, 2.1, _f(Vector3(6.9, 0, 0)), -90)
	PS1.tingir(coisa_forro, Color(0.42, 0.4, 0.39))
	var vistas := [
		[_f(Vector3(0.9, 0, 0)), _f(Vector3(6.9, 1.5, 0)), 0.0],
		[_f(Vector3(casa.FORRO_L - 2.9, 0, 0.3)), _f(Vector3(casa.FORRO_L - 1.2, 0.6, 0)), 0.0],
		[_f(Vector3(casa.FORRO_L - 2.9, 0, 0.3)), _f(Vector3(casa.FORRO_L - 1.2, 1.2, 0)), 1.0],
	]
	for i in vistas.size():
		casa.amanhecer(vistas[i][2])
		coisa_forro.visible = i == 0
		jog.position = vistas[i][0]
		await get_tree().physics_frame
		await jog.virar_para(vistas[i][1], 0.05)
		await espera(1.5)
		print("TOUR ", i)
		if OS.get_environment("CASO73_SHOT") != "":
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/forro%d.png" % [OS.get_environment("CASO73_SHOT"), i])
		await espera(2.0)
	await hud.mostrar_imagem(load("res://texturas/foto1973.png"), "Abril de 1973. A família na frente da casa. E na janela da sala...")


## Os 5 recortes: olha cada um no chao, le, e confere a contagem.
func _teste_recortes() -> void:
	hud.preto(0.0)
	_estado_pos_ato2()
	for c in COMODOS:
		luz_acesa[c] = false
		acender(c)
	_recortes_ativos(true)
	for i in casa.recortes.size():
		var p: Vector3 = casa.POS_RECORTES[i]
		jog.position = p + Vector3(0, 0, 1.1)
		await get_tree().physics_frame
		await jog.virar_para(p, 0.05)
		jog.controle = true
		await espera(1.2)
		print("TOUR ", i * 2, " foco=", str(jog.foco.get_meta("acao")) if jog.foco != null else "nada")
		await espera(3.0)
		_on_interagiu("recorte_%d" % i)
		await espera(3.5)
		print("TOUR ", i * 2 + 1)
		await espera(1.5)
		hud.toque_tela.emit()
		await espera(2.5)
	print("FIM RECORTES lidos=", recortes_lidos.size(), " controle=", jog.controle)


## Fotos da pia nova de todos os angulos, fechada e aberta.
func _teste_pia_tour() -> void:
	hud.preto(0.0)
	jog.controle = false
	casa.luz_cozinha.light_energy = 1.4
	var alvo := Vector3(7.0, 0.75, 0.4)
	var vistas := [
		[Vector3(7.0, 0, 1.9), alvo, false],
		[Vector3(5.7, 0, 1.5), alvo, false],
		[Vector3(8.1, 0, 1.4), alvo, false],
		[Vector3(7.0, 0, 1.15), Vector3(7.0, 0.8, 0.35), false],
		[Vector3(7.0, 0, 1.15), Vector3(7.0, 0.8, 0.35), true],
		[Vector3(6.55, 0, 0.95), Vector3(7.0, 0.95, 0.35), true],
	]
	pia_livre = true
	for i in vistas.size():
		jog.position = vistas[i][0]
		await get_tree().physics_frame
		await jog.virar_para(vistas[i][1], 0.05)
		torneira(vistas[i][2])
		await espera(2.5 if vistas[i][2] else 1.2)
		print("TOUR ", i, " torneira=", casa.torneira_aberta)
		await espera(2.0)
	torneira(false)
	await espera(1.0)
	print("FIM PIA TOUR")


## Retrato da Coisa de perto (frente, lado, longe), para conferir o visual.
func _teste_coisa_tour() -> void:
	hud.preto(0.0)
	jog.controle = false
	jog.lanterna.visible = true
	casa.frestas_casa(true)
	coisa_forro = casa.modelo("coisa_forro", casa.COISA, 2.1, _f(Vector3(6.9, 0, 0)), -90)
	PS1.tingir(coisa_forro, Color(0.42, 0.4, 0.39))
	var vistas := [
		_f(Vector3(5.2, 0, 0)), _f(Vector3(5.9, 0, 0.2)), _f(Vector3(6.9, 0, 1.6)), _f(Vector3(2.5, 0, 0)),
	]
	for i in vistas.size():
		jog.position = vistas[i]
		await get_tree().physics_frame
		await jog.virar_para(_f(Vector3(6.9, 1.6, 0)), 0.05)
		await espera(1.5)
		print("TOUR ", i)
		await espera(2.0)
	print("FIM COISA TOUR")


## Senta (ou levanta) no sofa, de frente para a TV.
func sentar(sentado: bool) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	if sentado:
		jog.position = Vector3(1.35, 0, 2.2)
		tw.tween_property(jog.cabeca, "position", Vector3(-0.55, 1.08, 0), 0.9)
		jog.virar_para(Vector3(4.5, 0.85, 2.2), 0.9)
	else:
		tw.tween_property(jog.cabeca, "position", Vector3(0, Jogador.ALTURA_OLHO, 0), 0.9)
	await tw.finished


## Truco com o Rafa na mesa da cozinha: duas maos, depois o Rafa da carta para
## tres e a carta do lugar vazio vira sozinha (o zap). As cartas ficam na mesa.
func _truco() -> void:
	jog.controle = false
	hud.controles_visiveis = false
	await hud.fade(1.0, 0.5)
	rafa.position = Vector3(7.0, 0, 1.45)
	npc_virar_para(rafa, Vector3(7.0, 0, 3.5), 0.05)
	jog.position = Vector3(7.0, 0, 3.55)
	jog.definir_direcao(0, -30)
	var t: Control = preload("res://scripts/truco.gd").new()
	t.hud = hud
	t.auto = _teste.ends_with("auto")
	hud.add_child(t)
	hud.move_child(t, hud._fade.get_index())
	t.susto.connect(func() -> void: som("stinger", -10))
	await hud.fade(0.0, 0.5)
	var p: Array = await t.jogar()
	print("TRUCO %d x %d" % p)
	await t.terceira_mao()
	await hud.fade(1.0, 0.6)
	t.queue_free()
	casa.cartas_mesa.visible = true
	await hud.fade(0.0, 0.8)
	await jog.virar_para(Vector3(6.45, 0.97, 2.5), 1.2)
	await espera(1.0)
	await fala("", "Três montes na mesa. E ninguém sentado na terceira cadeira.")
	await jog.virar_para(rafa.global_position + Vector3(0, 1.4, 0), 0.8)
	if p[0] > p[1]:
		await fala("RAFA", "Ganhou. Mas a louça fica pra amanhã. Não quero chegar perto daquela pia hoje.")
	else:
		await fala("RAFA", "Perdeu, a louça é tua. ...Amanhã. Amanhã cedo.")
	hud.controles_visiveis = true
	jog.controle = true


## Tira uma "foto" da sala vista da TV, com a Coisa em pe atras do sofa.
## E a imagem que aparece por um instante no videogame.
func capturar_tv() -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null      # sem placa de video nos testes automaticos
	var sv := SubViewport.new()
	sv.size = Vector2i(240, 150)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var cam := Camera3D.new()
	cam.fov = 78
	sv.add_child(cam)
	cam.global_position = Vector3(4.0, 1.15, 2.2)
	cam.look_at(Vector3(0.4, 1.0, 2.25))
	cam.current = true
	var rafa_vis := rafa.visible
	rafa.visible = false
	coisa_tv.visible = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	coisa_tv.visible = false
	rafa.visible = rafa_vis
	sv.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func _on_glitch_tv() -> void:
	som("estatica", -6)
	som("stinger", -8)
	jog.tremer(0.3)


## Gira uma porta (dobradica) para "graus" a partir da posicao fechada.
func abrir(dobradica: Node3D, graus: float, tempo: float = 1.0) -> void:
	var base: float = dobradica.get_meta("base", 0.0)
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(dobradica, "rotation_degrees:y", base + graus, tempo)
	await tw.finished


# ---------------------------------------------------------------- terror psicologico
## O diretor de tensao (terror/diretor_terror.gd) so age com o jogador livre nos atos 1-3:
## atras de um objetivo, na noite ou na cacada das luzes. Nunca no prologo nem no forro.
func modo_livre() -> bool:
	if ato_atual < 1 or ato_atual > 3 or _forro_caca:
		return false
	return diretor_ativo or _esperando_obj or noite.ativa or caca_ativa


## Condicoes de cena que so o main conhece.
func terror_pode(id: String) -> bool:
	if perturb.trata(id):
		if dupla.ativa and dupla.convidado:
			return false      # objetos fisicos: so o dono da sala sorteia (e avisa o convidado)
		return perturb.pode(id)
	if presenca.trata(id):
		return presenca.pode(id)
	if memoria.trata(id):
		return memoria.pode(id)
	if cadeias.trata(id):
		return cadeias.pode(id)
	var p := jog.global_position
	match id:
		"geladeira_para":
			return audio_terror.pode_geladeira()
		"vulto_salao":
			return p.x <= 3.5
		"quadro_torto":
			return not perturb.quadro_caiu
		"torneira":
			return pia_livre and not casa.torneira_aberta
		"tv_chiado":
			return p.distance_to(Vector3(4.4, 0.9, 2.2)) < 9.0
		"passos_cima", "trancado_bate":
			return true
	# eventos visuais: so com a Coisa fora de cena (ela nao pode estar em dois lugares)
	if id in _VISUAIS:
		return not caca_ativa and (coisa_caca == null or not coisa_caca.visible)
	return true


func terror_executar(id: String) -> void:
	analise.marcar("evento", id)
	if perturb.trata(id):
		dupla.avisar_evento(id)       # em dupla, o objeto mexe nos dois celulares
		await perturb.executar(id)
	elif presenca.trata(id):
		await presenca.executar(id)
	elif memoria.trata(id):
		await memoria.executar(id)
	elif cadeias.trata(id):
		await cadeias.executar(id)
	elif id == "geladeira_para":
		audio_terror.geladeira_para()
	elif id == "trovao":
		chuva.trovao()
	else:
		await _evento(id)


# ---------------------------------------------------------------- diretor de sustos
## Sustos menores sorteados enquanto o jogador anda livre: lugar e hora mudam
## a cada partida, nunca repetem, e so acontecem quando ele esta no controle.

## (Substituido por scripts/terror/diretor_terror.gd; nao e mais chamado. Os eventos
## de _evento continuam sendo usados pelo diretor novo.)
func diretor() -> void:
	var t_calmo := 0.0
	while true:
		await espera(5.0)
		if not diretor_ativo or not jog.controle or not is_inside_tree() or hud.falando():
			t_calmo = 0.0 if not diretor_ativo else t_calmo
			continue
		# nada logo depois de um susto forte
		if Time.get_ticks_msec() - _ultimo_susto_ms < 45000:
			continue
		t_calmo += 5.0
		# quanto mais tempo sem nada, maior a chance (sempre algo antes de ~70 s)
		if randf() > clampf((t_calmo - 20.0) / 50.0, 0.0, 1.0):
			continue
		t_calmo = 0.0
		var ev := _sortear_evento()
		if ev == "":
			continue
		_eventos_usados.append(ev)
		print("DIRETOR ", ev)
		await _evento(ev)
		if ev == "falso" and diretor_ativo:
			# o alivio baixa a guarda: o de verdade vem logo depois (estudo dos sustos)
			await espera(randf_range(8.0, 12.0))
			if jog.controle and not hud.falando():
				var z := _zona(jog.global_position)
				var seg := "relance_escada" if z == "sala" else ("relance_corredor" if z == "corredor" else "respiracao_nuca")
				print("DIRETOR depois do falso: ", seg)
				await _evento(seg)


const _EVENTOS := ["batida_parede", "passos_forro", "pisca", "rangido", "tv_chiado", "telefone",
	"sussurro_lado", "porta_bate", "prato_cai", "passos_atras", "relance_corredor", "cadeira",
	"uivo", "respiracao_nuca", "falso", "quadro_torto", "torneira", "chuveiro_liga", "pedra",
	"espia", "relance_escada", "passos_cima", "trancado_bate", "vulto_salao"]


func _sortear_evento() -> String:
	var op: Array = _EVENTOS.filter(func(e: String) -> bool: return not e in _eventos_usados)
	if op.is_empty():
		# acabou a lista: libera os de som de novo (os visuais nao repetem)
		_eventos_usados = _eventos_usados.filter(func(e: String) -> bool: return e in ["relance_corredor", "quadro_torto", "falso"])
		op = _EVENTOS.filter(func(e: String) -> bool: return not e in _eventos_usados)
	# o relance so faz sentido perto do corredor
	var z := _zona(jog.global_position)
	if z != "sala" and z != "corredor":
		op.erase("relance_corredor")
	if z != "corredor":
		op.erase("quadro_torto")
	# o andar de cima: embaixo voce ouve e ve de relance; em cima, o quarto trancado responde
	if z != "sala":
		op.erase("relance_escada")
	# o vulto do salao so aparece para quem esta na sala, perto da passagem
	if z != "sala" or jog.global_position.x > 3.5:
		op.erase("vulto_salao")
	if z == "cima":
		op.erase("passos_cima")
	else:
		op.erase("trancado_bate")
	return "" if op.is_empty() else op.pick_random()


# Estudo do Jazzghost: o susto bom vem depois do SILENCIO. O som ambiente some por uns
# segundos (so um grave baixo fica) e o susto cai no vazio.
const _VISUAIS := ["relance_corredor", "relance_escada", "espia", "vulto_salao"]
var _vacuo_ativo := false


func _vacuo(dur: float) -> void:
	if _vacuo_ativo:
		return
	_vacuo_ativo = true
	var idx: Array = []
	for n in ["Amb", "Musica", "Sfx"]:
		idx.append(AudioServer.get_bus_index(n))
	var antes: Array = idx.map(func(i: int) -> float: return AudioServer.get_bus_volume_db(i))
	var t := create_tween().set_parallel(true)
	for k in idx.size():
		t.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(idx[k], v), antes[k], -38.0, 0.8)
	await espera(dur)
	_vacuo_ativo = false
	# volta rapido depois do susto (o proprio susto toca no bus Susto/Sfx)
	var t2 := create_tween().set_parallel(true)
	for k in idx.size():
		t2.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(idx[k], v), -38.0, antes[k], 1.5)


func _evento(ev: String) -> void:
	if ev in _VISUAIS and jog.controle:
		_vacuo(2.6)
		await espera(2.2)
	var atras: Vector3 = jog.global_position + jog.cabeca.global_transform.basis.z * 1.5 + Vector3(0, 1.3, 0)
	var lado: Vector3 = jog.cabeca.global_transform.basis.x * (0.5 if randf() < 0.5 else -0.5)
	match ev:
		"batida_parede":
			som3d("batida_parede", atras, 4)
		"passos_forro":
			som3d("passos_forro", jog.global_position + Vector3(0, 2.9, 0), 2)
		"pisca":
			som("pisca", -8)
			for l in [casa.luz_sala, casa.luz_corredor, casa.luz_quarto, casa.luz_cozinha, casa.luz_banheiro]:
				if l.global_position.distance_to(jog.global_position) < 4.0:
					_piscar(l, 0.9)
		"rangido":
			som3d("rangido", atras, -2)
		"tv_chiado":
			som3d("estatica", Vector3(4.4, 0.9, 2.2), 0)
		"telefone":
			# toca duas vezes e para
			var f := _player3d("toque_telefone", Vector3(0.4, 0.8, 3.95), 0, 12)
			f.play()
			await espera(4.5)
			f.stop()
			f.queue_free()
		"sussurro_lado":
			som3d("sussurro", jog.global_position + Vector3(0, 1.55, 0) + lado, -2)
		"porta_bate":
			som3d("porta_fecha", Vector3(4.25, 1.2, -2.0), 4)
			jog.tremer(0.15)
		"prato_cai":
			som3d("prato_quebra", Vector3(7.6, 1.0, 0.5), 2)
		"passos_atras":
			som3d("passos_atras", atras + Vector3(0, -1.2, 0), 0)
		"relance_corredor":
			await _relance_corredor()
		"espia":
			await _espiar()
		"relance_escada":
			await _relance_escada()
		"vulto_salao":
			await _vulto_salao()
		"passos_cima":
			# alguem anda no andar de cima, de um lado ao outro... e uma porta la fecha devagar
			var p0 := Vector3(clampf(jog.global_position.x, 1.0, 8.0), casa.Y2 + 0.1, 1.0)
			som3d("passos_forro", p0, 4)
			await espera(2.6)
			som3d("porta_fecha", Vector3(6.6, casa.Y2 + 1.0, 2.0), -2)
		"trancado_bate":
			# tres batidas de dentro do quarto trancado. Depois, nada.
			for i in 3:
				som3d("batida_porta", Vector3(6.6, casa.Y2 + 1.0, 2.1), 2 - i * 3)
				await espera(0.75 + i * 0.35)
		"cadeira":
			som3d("cadeira", Vector3(7.0, 0.4, 2.5), 2)
		"uivo":
			som3d("uivo", Vector3(4.0, 3.0, 16.0), 6)
		"respiracao_nuca":
			var r := _player3d("rosnado_coisa", atras + Vector3(0, 0.3, 0), -8, 4)
			r.play()
			await espera(2.5)
			r.queue_free()
		"falso":
			# susto falso: tudo some, o coracao bate... e nada acontece
			_amb_coisa(1.0)
			var c := _player("coracao", "Sfx", -12)
			await espera(4.0)
			c.queue_free()
			_amb_coisa(0.0)
		"quadro_torto":
			som3d("rangido", casa.quadro_corredor.global_position, -10)
			var tw := create_tween()
			tw.tween_property(casa.quadro_corredor, "rotation_degrees:x", casa.quadro_corredor.rotation_degrees.x - 14.0, 0.3)
		"torneira":
			# a torneira abre sozinha e fica aberta ate alguem fechar
			torneira(true)
		"chuveiro_liga":
			var ch := _player3d("chuveiro", Vector3(0.7, 1.6, -5.6), -2, 8)
			ch.play()
			await espera(3.0)
			ch.queue_free()
		"pedra":
			som3d("pedra", jog.global_position + Vector3(randf_range(-2, 2), 3.0, randf_range(-2, 2)), 2)


## Relance: a silhueta aparece no fim do corredor por um instante; some quando voce olha.
## A Coisa espiando pelo batente de uma porta, com so um pedaco do corpo a mostra.
## Fica parada te olhando; quando voce repara nela, ela se esconde num zas.
## Se voce nunca olhar, ela vai embora sozinha (e voce nem fica sabendo).
## Cada ponto: [posicao do corpo (atras da parede), giro y, ponto da cabeca no vao]
const _ESPIAS := [
	[Vector3(5.32, 0, 3.0), -90.0, Vector3(5.2, 1.85, 3.22)],       # porta da cozinha, vista da sala
	# TODO: mais pontos quando a casa crescer (as portas do corredor ficam fechadas)
]
var _espia: Node3D
var _espia_teste := false   # so no teste: ela nao se esconde (para a captura)


func _espiar(ponto: int = -1) -> void:
	if _espia == null:
		_espia = casa.modelo("coisa_espia", casa.COISA, 2.15, Vector3.ZERO, 0)
		PS1.tingir(_espia, Color(0.6, 0.6, 0.58), 0.02)
		PS1.parametro(_espia, "escuro", 0.4)
		PS1.parametro(_espia, "borda_cor", Vector3(0.3, 0.34, 0.33))
	var op: Array = []
	for i in _ESPIAS.size():
		var cab: Vector3 = _ESPIAS[i][2]
		var d := jog.global_position.distance_to(Vector3(cab.x, 0, cab.z))
		# longe o bastante para nao esbarrar, perto o bastante para ver; e fora da vista agora
		if (ponto < 0 and d > 2.0 and d < 9.0 and not jog.vendo(cab, 40.0)) or i == ponto:
			op.append(i)
	if op.is_empty():
		return
	var e: Array = _ESPIAS[op[randi() % op.size()]]
	_espia.position = e[0]
	_espia.rotation_degrees = Vector3(0, e[1], 6.0)   # cabeca levemente inclinada
	_espia.visible = true
	print("ESPIA ", e[0])
	var visto := 0.0
	var t := 0.0
	while t < 9.0:
		var dt := get_process_delta_time()
		t += dt
		if jog.vendo(e[2], 16.0):
			visto += dt
			if visto > 0.45 and not _espia_teste:
				break
		await get_tree().process_frame
	if visto > 0.45 and not _espia_teste:
		# ela se esconde num zas
		som3d("recuo", e[2], 2.0)
		jog.tremer(0.25)
		var fora: Vector3 = e[0] - Basis(Vector3.UP, deg_to_rad(e[1])) * Vector3(0, 0, 0.6)
		var tw := create_tween()
		tw.tween_property(_espia, "position", fora, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		await tw.finished
		print("ESPIA VISTA")
	_espia.visible = false


func _relance_corredor() -> void:
	var v: Node3D = casa.vulto_corredor
	if v.visible:
		return
	var pos_antes := v.position
	v.position = Vector3(4.25, 0, -5.6)
	v.rotation_degrees.y = 0
	v.visible = true
	var t := 0.0
	while t < 3.0:
		t += get_process_delta_time()
		if jog.vendo(v.global_position + Vector3(0, 1.6, 0), 14.0) and t > 0.2:
			await espera(0.12)
			break
		await get_tree().process_frame
	v.visible = false
	v.position = pos_antes


## Acendeu a luz de cima: a porta que vivia trancada abre uma fresta sozinha, devagar.
func _trancado_abre() -> void:
	await espera(2.5)
	som3d("rangido", casa.porta_trancado.global_position + Vector3(0.4, 1.0, 0), 2)
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(casa.porta_trancado, "rotation_degrees:y", -34.0, 3.5)
	casa.interagiveis["porta_trancado"].set_meta("ativo", false)


## Na rua, de costas para a casa: na janela de cima tem alguem olhando. Um rangido chama.
## Some se voce olhar direto (ou quando o Rafa some).
func _vulto_na_janela() -> void:
	var v: Node3D = casa.vulto_janela
	v.visible = true
	await espera(3.0)
	som3d("rangido", v.global_position + Vector3(0, 1.4, 0), 0)
	var t := 0.0
	while t < 25.0 and rafa.visible:
		t += get_process_delta_time()
		if jog.vendo(v.global_position + Vector3(0, 1.2, 0), 12.0, false):
			print("JANELA visto")
			await espera(0.45)
			break
		await get_tree().process_frame
	v.visible = false


## Do pe da escada: no alto, no escuro do corredor de cima, alguem espia. Some quando voce olha.
func _relance_escada() -> void:
	var v: Node3D = casa.vulto_corredor2
	if v.visible:
		return
	var pos_antes := v.position
	var rot_antes := v.rotation_degrees
	v.position = Vector3(0.35, casa.Y2, 1.25)     # no patamar, no alto da escada
	v.rotation_degrees.y = 90.0                    # olhando para baixo da escada
	v.visible = true
	var t := 0.0
	var visto := false
	while t < 6.0:
		t += get_process_delta_time()
		if jog.vendo(v.global_position + Vector3(0, 1.4, 0), 20.0, false) and t > 0.2:
			visto = true
			await espera(0.35)
			break
		await get_tree().process_frame
	v.visible = false
	v.position = pos_antes
	v.rotation_degrees = rot_antes
	if visto:
		som3d("passos_forro", Vector3(1.5, casa.Y2 + 0.1, 1.5), 0)


## Um vulto parado no fundo do salao, visto pela passagem ao lado da escada.
## Some assim que voce olha direto (ou depois de alguns segundos). So a sala escura.
func _vulto_salao() -> void:
	var v: Node3D = casa.vulto_salao
	if v.visible:
		return
	v.visible = true
	var t := 0.0
	var visto := false
	while t < 7.0:
		t += get_process_delta_time()
		if t > 0.3 and jog.vendo(v.global_position + Vector3(0, 1.5, 0), 16.0, true):
			visto = true
			await espera(0.5)
			break
		await get_tree().process_frame
	v.visible = false
	if visto:
		som3d("passos_atras", Vector3(-4.0, 0.2, 0.6), -2)


# ---------------------------------------------------------------- portas

func _abrir_porta(abrir: bool) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(casa.porta_frente, "rotation_degrees:y", -95.0 if abrir else 0.0, 1.0)
	await tw.finished


func _abrir_portao(abrir: bool) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	# o tempo bate com o som: o ferro bate no batente em ~1,4 s ao abrir e ~0,95 s ao fechar
	tw.tween_property(casa.portao, "rotation_degrees:y", -100.0 if abrir else 0.0, 1.45 if abrir else 1.0)
	await tw.finished


# ---------------------------------------------------------------- testes

func _auto_toque() -> void:
	while true:
		await get_tree().create_timer(1.5).timeout
		hud.toque_tela.emit()


## Anda ate perto de um ponto passando pelas portas (so para o teste automatico).
## A casa e dividida em zonas ligadas por portas; o caminho e achado por busca em largura.
const _PORTAS := {
	"rua|frente": [Vector3(1.7, 0, 10.8), Vector3(1.7, 0, 9.4)],
	"frente|sala": [Vector3(1.45, 0, 5.2), Vector3(1.45, 0, 3.8)],
	"sala|cozinha": [Vector3(3.6, 0, 3.0), Vector3(4.4, 0, 3.7), Vector3(5.6, 0, 3.7)],
	"sala|corredor": [Vector3(4.1, 0, 0.9), Vector3(4.25, 0, -0.8)],
	"corredor|quarto": [Vector3(4.2, 0, -1.8), Vector3(3.0, 0, -1.8)],
	"corredor|banheiro": [Vector3(4.2, 0, -4.6), Vector3(3.0, 0, -4.6)],
	"corredor|fundos": [Vector3(4.25, 0, -5.4), Vector3(4.25, 0, -6.5)],
	"sala|cima": [Vector3(4.1, 0, 0.5), Vector3(3.6, 0, 0.5), Vector3(0.45, 0, 0.5)],
	"sala|salao": [Vector3(3.3, 0, 1.7), Vector3(1.4, 0, 1.6), Vector3(1.4, 0, 0.95), Vector3(0.6, 0, 0.6), Vector3(-0.1, 0, 0.6), Vector3(-1.2, 0, 0.6)],
	"salao|biblioteca": [Vector3(-7.2, 0, 2.25), Vector3(-8.0, 0, 2.25), Vector3(-8.8, 0, 2.25)],
	"salao|hospedes": [Vector3(-4.2, 0, 0.8), Vector3(-4.2, 0, 0.0), Vector3(-4.2, 0, -0.8)],
	"fundos|quintal": [Vector3(5.6, 0, -6.5), Vector3(6.2, 0, -5.3)],
	"rua|frente_viz": [Vector3(13.65, 0, 11.0), Vector3(13.65, 0, 9.3)],
	"frente_viz|sala_viz": [Vector3(11.45, 0, 5.3), Vector3(11.45, 0, 3.6)],
	"sala_viz|cozinha_viz": [Vector3(12.9, 0, 1.5), Vector3(13.9, 0, 1.5)],
	"sala_viz|quarto_viz": [Vector3(12.6, 0, 0.8), Vector3(12.6, 0, -0.9)],
	"cozinha_viz|costura_viz": [Vector3(14.2, 0, 0.8), Vector3(14.2, 0, -0.9)],
}


func _zona(p: Vector3) -> String:
	if p.y > casa.H * 0.5:
		return "cima"
	if p.z > 10.1:
		return "rua"
	if p.x > 9.3:   # terreno da Dona Zuleica
		if p.z > 4.4:
			return "frente_viz"
		if p.z >= 0.0:
			return "sala_viz" if p.x < 13.4 else "cozinha_viz"
		return "quarto_viz" if p.x < 13.4 else "costura_viz"
	if p.z > 4.5:
		return "frente"
	if p.x < -0.1 and p.z >= -6.0:       # a ala oeste: salao, biblioteca e hospedes
		if p.z >= 0.0:
			return "salao" if p.x > -8.0 else "biblioteca"
		return "hospedes" if p.x > -8.0 else "fundos"
	if p.z >= 0.0:
		return "cozinha" if p.x > 5.0 else "sala"
	if p.z < -6.0:
		return "fundos"
	if p.x > 5.0:
		return "quintal"
	if p.x > 3.5:
		return "corredor"
	return "quarto" if p.z > -3.4 else "banheiro"


## Pontos de porta para ir de uma zona a outra (busca em largura no grafo de portas).
func _rota_portas(de: String, para: String) -> Array[Vector3]:
	var rota: Array[Vector3] = []
	if de == para:
		return rota
	var antes := {de: ""}
	var fila := [de]
	while not fila.is_empty():
		var z: String = fila.pop_front()
		for k in _PORTAS:
			var ab: PackedStringArray = k.split("|")
			for idx in 2:
				if ab[idx] == z and not antes.has(ab[1 - idx]):
					antes[ab[1 - idx]] = z
					fila.append(ab[1 - idx])
	var cam: Array[String] = [para]
	while cam[0] != de and antes.has(cam[0]) and antes[cam[0]] != "":
		cam.push_front(antes[cam[0]])
	for n in range(cam.size() - 1):
		var a := cam[n]
		var b := cam[n + 1]
		if _PORTAS.has(a + "|" + b):
			rota.append_array(_PORTAS[a + "|" + b])
		else:
			var pts: Array = _PORTAS[b + "|" + a].duplicate()
			pts.reverse()
			rota.append_array(pts)
	return rota


func _auto_ir(alvo: Vector3, folga: float = 0.9) -> void:
	var de := _zona(jog.global_position)
	# o ponto do interagivel pode estar dentro da parede: usa o lado de quem chega
	var para := _zona(alvo + (jog.global_position - alvo).normalized() * 0.3 * Vector3(1, 0, 1)) if folga > 0 else _zona(alvo)
	var rota := _rota_portas(de, para)
	var fim := Vector3(alvo.x, 0, alvo.z)
	if folga > 0.0:
		var ultimo: Vector3 = rota[-1] if rota.size() > 0 else jog.global_position
		var d := ultimo - fim
		d.y = 0
		fim = fim + d.normalized() * min(folga, d.length())
	rota.append(fim)
	for r in rota:
		await jog.andar_ate(r, 2.2)


func _teste_modelos() -> void:
	hud.preto(0.0)
	jog.controle = false
	jog.set_physics_process(false)
	var nomes := ["coisa2"]
	if OS.get_environment("CASO73_MODELOS") != "":
		nomes.assign(OS.get_environment("CASO73_MODELOS").split(","))
	var centro := Vector3(0, 0, 30)
	var ms: Array[Node3D] = []
	for i in nomes.size():
		var m := PS1.modelo("res://modelos/%s.glb" % nomes[i], 1.0)
		m.position = centro
		add_child(m)
		ms.append(m)
	var l := OmniLight3D.new()
	l.position = centro + Vector3(0, 3, 0)
	l.omni_range = 30
	l.omni_attenuation = 0.3
	l.light_energy = 2.5
	add_child(l)
	# camera vinda de +z, +x, -z, -x
	var lados := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]
	var n_lados := int(OS.get_environment("CASO73_LADOS")) if OS.get_environment("CASO73_LADOS") != "" else 4
	for k in nomes.size():
		for j in ms.size():
			ms[j].visible = j == k
		for i in n_lados:
			var d: Vector3 = lados[i]
			var dist := float(OS.get_environment("CASO73_DIST")) if OS.get_environment("CASO73_DIST") != "" else 1.6
			jog.position = centro + d * dist + Vector3(0, -0.15 if dist < 1.0 else -1.05, 0)
			jog.cabeca.rotation = Vector3(-0.05, atan2(d.x, d.z), 0)
			print("TOUR ", k * 4 + i)
			await espera(1.2)
			if OS.get_environment("CASO73_SHOT") != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [OS.get_environment("CASO73_SHOT"), nomes[k], i])
			await espera(0.3)
	get_tree().quit()


## Passeio de camera para conferir o visual (usado nos testes automaticos).
func _teste_tour() -> void:
	hud.preto(0.0)
	jog.controle = false
	_amb_dentro(true)
	entregador.visible = true
	casa.dinheiro.visible = true
	var vistas := [
		[Vector3(1.7, 0, 13.5), 0.0, -3.0],     # rua, olhando o portao
		[Vector3(1.7, 0, 9.0), 0.0, 0.0],       # quintal da frente, olhando a casa
		[Vector3(3.8, 0, 3.8), 120.0, -8.0],    # sala: sofa e telefone
		[Vector3(2.6, 0, 2.2), -90.0, -14.0],   # sala: TV de perto
		[Vector3(5.6, 0, 3.6), -60.0, -10.0],   # cozinha
		[Vector3(7.0, 0, 1.0), 0.0, -2.0],      # janela da cozinha (vulto)
		[Vector3(3.7, 0, 3.7), 180.0, 0.0],     # janela da sala (entregador)
		[Vector3(2.5, 0, 6.5), 180.0, 0.0],     # entregador de perto
	]
	for i in vistas.size():
		var v: Array = vistas[i]
		jog.position = v[0]
		jog.definir_direcao(v[1], v[2])
		casa.vulto_quintal.visible = i == 5
		print("TOUR ", i)
		await espera(2.0)
	await _grito()


## Passeio pelas partes novas (Ato 1) para conferir o visual.
func _teste_tour2() -> void:
	hud.preto(0.0)
	jog.controle = false
	_amb_dentro(true)
	casa.porta_corredor.rotation_degrees.y = 92
	casa.porta_banheiro.rotation_degrees.y = 160
	casa.porta_quarto.rotation_degrees.y = 160
	var vistas := [
		[Vector3(7.0, 0, 1.25), 0.0, -48.0],      # pia da cozinha
		[Vector3(7.0, 0, 1.0), 0.0, -2.0],       # janela da cozinha (Coisa nova)
		[Vector3(4.2, 0, 1.2), 0.0, -4.0],       # corredor
		[Vector3(3.1, 0, -1.0), 120.0, -10.0],   # quarto do Rafa
		[Vector3(2.4, 0, -4.4), 80.0, -4.0],     # banheiro (espelho)
		[Vector3(4.2, 0, -1.5), 0.0, 0.0],       # fresta da porta dos pais
	]
	for i in vistas.size():
		var v: Array = vistas[i]
		jog.position = v[0]
		jog.definir_direcao(v[1], v[2])
		casa.vulto_quintal.visible = i == 1
		casa.vulto_corredor.visible = i == 5
		if i == 5:
			casa.porta_pais.rotation_degrees.y = -50
			casa.luz_fresta.light_energy = 1.4
		if i == 2:
			hud.fala("RAFA", "Pedra caindo do nada no telhado. Coisa pegando fogo sozinha. Gente vendo um bicho no quintal.")
		print("TOUR ", i)
		await espera(2.0)
	jog.position = Vector3(1.35, 0, 2.2)
	await sentar(true)
	var foto := await capturar_tv()
	hud.penaltis(foto, 5)
	await espera(0.5)
	hud.mostrar_glitch(3.0)
	print("TOUR 6")
	await espera(3.2)
	print("TOUR 7")
	await espera(1.5)
	await impacto_coisa()


func _teste_susto() -> void:
	hud.preto(0.0)
	jog.position = Vector3(3.7, 0, 3.7)
	jog.definir_direcao(180)
	entregador.visible = true
	entregador.rotation_degrees.y = 0
	entregador.position = Vector3(1.7, 0, 10.6)
	_amb_dentro(true)
	await espera(1.0)
	await susto_entregador()


## Simula ~15 min de jogo livre (andando pela casa atras de um objetivo) e mede o diretor:
## fases, eventos, repeticao, descanso entre fortes e o custo por quadro.
## Auditoria visual: uma foto de cada comodo (luz acesa), a noite com lanterna,
## e cada personagem de perto. Fotos em CASO73_SHOT.
func _teste_visual() -> void:
	var pasta := OS.get_environment("CASO73_SHOT")
	var Y: float = casa.Y2
	var F: Vector3 = casa.FORRO
	hud.preto(0.0)
	_estado_pos_ato1()
	ato_atual = 2
	jog.controle = false
	hud.controles_visiveis = false
	rafa.visible = false
	entregador.visible = false
	luz_geral(true)
	for c in COMODOS:
		luz_acesa[c] = true
		_luz_comodo(c).light_energy = _ENERGIA_COMODO[c]
	var vistas := [
		["01_rua_portao", Vector3(1.7, 0, 13.5), Vector3(1.7, 1.5, 8.0)],
		["02_rua_fachada", Vector3(4.0, 0, 17.0), Vector3(4.0, 3.0, 4.5)],
		["03_rua_fusca", Vector3(1.7, 0, 14.5), Vector3(-6.0, 1.0, 17.0)],
		["04_frente", Vector3(1.7, 0, 8.5), Vector3(1.45, 1.3, 4.5)],
		["05_sala_a", Vector3(3.8, 0, 3.8), Vector3(0.5, 1.0, 2.0)],
		["06_sala_b", Vector3(0.8, 0, 1.0), Vector3(4.4, 1.0, 3.5)],
		["07_tv", Vector3(2.4, 0, 2.2), Vector3(4.4, 0.9, 2.2)],
		["08_cozinha_a", Vector3(5.6, 0, 3.8), Vector3(8.5, 1.0, 0.8)],
		["09_cozinha_b", Vector3(8.4, 0, 3.8), Vector3(5.5, 1.0, 0.5)],
		["10_pia", Vector3(7.0, 0, 1.5), Vector3(7.0, 0.9, 0.3)],
		["11_corredor", Vector3(4.25, 0, 0.5), Vector3(4.25, 1.4, -6.0)],
		["12_corredor_volta", Vector3(4.25, 0, -5.5), Vector3(4.25, 1.4, 0.5)],
		["13_quarto", Vector3(3.0, 0, -0.6), Vector3(0.8, 1.0, -2.5)],
		["14_banheiro", Vector3(2.8, 0, -4.0), Vector3(0.3, 1.2, -5.0)],
		["15_quintal", Vector3(5.6, 0, -0.8), Vector3(8.5, 1.0, -4.5)],
		["16_fundos", Vector3(1.0, 0, -6.5), Vector3(8.0, 1.0, -6.5)],
		["17_escada", Vector3(4.2, 0, 0.5), Vector3(1.0, 2.5, 0.5)],
		["18_cima_corredor", Vector3(0.6, Y, 1.0), Vector3(8.5, Y + 1.2, 1.0)],
		["19_cima_pais", Vector3(1.6, Y, 1.6), Vector3(1.75, Y + 0.6, 3.6)],
		["20_cima_trancado", Vector3(6.6, Y, 1.5), Vector3(7.6, Y + 0.8, 3.6)],
		["21_salao", Vector3(-0.6, 0, 2.5), Vector3(-6.5, 1.0, 2.0)],
		["22_biblioteca", Vector3(-8.2, 0, 2.5), Vector3(-11.0, 1.0, 2.5)],
		["23_hospedes", Vector3(-1.2, 0, -2.0), Vector3(-5.0, 1.0, -4.5)],
		["24_ala_cima", Vector3(-1.0, Y, 2.5), Vector3(-6.0, Y + 1.0, 3.0)],
		["25_forro", F + Vector3(1.5, 0, 0), F + Vector3(15.0, 1.0, 0)],
		["26_viz_frente", Vector3(13.65, 0, 11.0), Vector3(11.5, 1.5, 4.4)],
		["27_viz_sala", Vector3(10.5, 0, 3.5), Vector3(16.0, 1.0, 1.0)],
		["28_viz_quarto", Vector3(11.5, 0, -2.5), Vector3(9.8, 1.0, -5.5)],
		["29_viz_costura", Vector3(14.5, 0, -3.0), Vector3(16.1, 0.9, -5.4)],
	]
	if OS.get_environment("CASO73_SO_DETALHES") != "":
		vistas = []
	for v: Array in vistas:
		jog.position = v[1]
		await get_tree().physics_frame
		await jog.virar_para(v[2], 0.02)
		await espera(0.5)
		print("VISUAL ", v[0], " zona=", _zona(jog.global_position))
		await _foto(pasta, v[0])
	var detalhes := [
		["d_fogao", Vector3(7.4, 0, 2.6), Vector3(8.5, 0.7, 1.6)],
		["d_geladeira", Vector3(7.3, 0, 1.4), Vector3(8.5, 1.0, 0.55)],
		["d_vasos", Vector3(1.6, 0, 6.6), Vector3(0.3, 0.3, 6.5)],
		["d_quadro_luz", Vector3(7.2, 0, -2.3), Vector3(8.85, 1.3, -2.3)],
		["d_tanque", Vector3(6.6, 0, -1.4), Vector3(8.2, 0.7, -0.6)],
		["d_lustre_salao", Vector3(-2.0, 0, 2.3), Vector3(-4.0, 2.3, 2.25)],
		["d_oratorio", Vector3(-6.0, 0, 3.0), Vector3(-7.55, 1.0, 3.6)],
		["d_cama_cima", Vector3(1.75, Y, 1.4), Vector3(1.75, Y + 0.4, 3.4)],
	]
	for v: Array in detalhes:
		jog.position = v[1]
		await get_tree().physics_frame
		await jog.virar_para(v[2], 0.02)
		await espera(0.4)
		await _foto(pasta, v[0])
	# noite: tudo apagado, so a lanterna
	luz_geral(false)
	for c in COMODOS:
		luz_acesa[c] = false
	jog.lanterna.visible = true
	var noites: Array = [] if vistas.is_empty() else [vistas[4], vistas[7], vistas[10], vistas[12], vistas[14], vistas[15], vistas[17], vistas[18], vistas[19], vistas[21], vistas[22], vistas[24]]
	for v: Array in noites:
		jog.position = v[1]
		await get_tree().physics_frame
		await jog.virar_para(v[2], 0.02)
		await espera(0.5)
		await _foto(pasta, "noite_" + str(v[0]))
	# personagens de perto, na sala acesa
	luz_geral(true)
	jog.lanterna.visible = false
	var pal := Vector3(2.2, 0, 2.6)
	var pers: Array = [["p_rafa", rafa, 1.4], ["p_entregador", entregador, 1.5], ["p_zuleica", casa.zuleica, 1.3]]
	for p: Array in pers:
		var n: Node3D = p[1]
		var pos0 := n.position
		var rot0 := n.rotation_degrees
		var vis0 := n.visible
		n.visible = true
		n.position = pal
		jog.position = pal + Vector3(1.9, 0, 0.6)
		await get_tree().physics_frame
		npc_virar_para(n, jog.position, 0.02)
		await jog.virar_para(pal + Vector3(0, float(p[2]) * 0.75, 0), 0.02)
		await espera(0.6)
		await _foto(pasta, p[0])
		if n == entregador:
			jog.position = pal + Vector3(0.55, 0, 0.75)
			await get_tree().physics_frame
			await jog.virar_para(pal + Vector3(0, 1.56, 0), 0.02)
			await espera(0.3)
			await _foto(pasta, "p_entregador_rosto")
			var fr := Vector3(sin(entregador.rotation.y), 0, cos(entregador.rotation.y))
			jog.position = pal + fr * 0.75
			await get_tree().physics_frame
			await jog.virar_para(pal + Vector3(0, 1.56, 0), 0.02)
			await espera(0.3)
			await _foto(pasta, "p_entregador_frente")
		if n == rafa:
			npc_andar(rafa, [pal + Vector3(0, 0, -1.2)])
			await espera(0.45)
			await _foto(pasta, "p_rafa_andando")
			await espera(1.2)
		n.position = pos0
		n.rotation_degrees = rot0
		n.visible = vis0
	var coisa: Node3D = casa.modelo("coisa_visual", casa.COISA, 2.15, pal, 0)
	jog.position = pal + Vector3(2.4, 0, 0.6)
	await get_tree().physics_frame
	npc_virar_para(coisa, jog.position, 0.02)
	await jog.virar_para(pal + Vector3(0, 1.4, 0), 0.02)
	await espera(0.5)
	await _foto(pasta, "p_coisa")
	coisa.queue_free()
	print("VISUAL FIM")
	get_tree().quit()


## O modelo do entregador saiu com o rosto liso e cinza (parecia manequim). Poe por cima
## um rosto simples, no estilo das caixas da casa: pele, sobrancelha, olhos, nariz e bigode.
## A cara fica entre y 1.38 e 1.63, frente em z ~0.11 (medido com caixas de teste na tela).
func _rosto_entregador() -> void:
	var pele := PS1.liso(Color(0.6, 0.44, 0.33), 0.12)
	var sombra := PS1.liso(Color(0.42, 0.3, 0.22), 0.08)
	var escuro := PS1.liso(Color(0.06, 0.05, 0.04))
	var r := Node3D.new()
	r.name = "rosto"
	entregador.add_child(r)
	casa.caixa(Vector3(-0.075, 1.39, 0.108), Vector3(0.075, 1.6, 0.118), pele, false, r)
	casa.caixa(Vector3(-0.05, 1.38, 0.104), Vector3(0.05, 1.395, 0.114), sombra, false, r)   # queixo
	for lx in [-0.033, 0.033]:
		casa.caixa(Vector3(lx - 0.016, 1.515, 0.118), Vector3(lx + 0.016, 1.532, 0.122), escuro, false, r)
		casa.caixa(Vector3(lx - 0.022, 1.548, 0.118), Vector3(lx + 0.02, 1.558, 0.123), escuro, false, r)
	casa.caixa(Vector3(-0.011, 1.465, 0.118), Vector3(0.011, 1.51, 0.132), sombra, false, r)   # nariz
	casa.caixa(Vector3(-0.04, 1.44, 0.118), Vector3(0.04, 1.458, 0.124), escuro, false, r)     # bigode
	casa.caixa(Vector3(-0.024, 1.418, 0.118), Vector3(0.024, 1.426, 0.12), PS1.liso(Color(0.3, 0.14, 0.12)), false, r)


## Roda uma corrotina sem esperar; devolve {"fim": bool}.
func _paralelo(f: Callable) -> Dictionary:
	var st := {"fim": false}
	(func() -> void:
		await f.call()
		st["fim"] = true).call()
	return st


## A casa aprende + cadeias de eventos + espelho. Fotos em CASO73_SHOT.
func _teste_memoria() -> void:
	var pasta := OS.get_environment("CASO73_SHOT")
	hud.preto(0.0)
	_estado_pos_ato2()
	ato_atual = 2
	terror.forcar_ativo = true
	terror.segurar(9999.0)       # o diretor nao sorteia nada sozinho: o teste chama cada coisa
	celular.ativo = true
	for c in COMODOS:
		luz_acesa[c] = false
	luz_geral(false)
	jog.controle = true
	var ok := {}
	# 1. olhou para tras 3x -> ela vem pela frente
	jog.position = Vector3(4.25, 0, -4.5)
	await jog.virar_para(Vector3(4.25, 1.5, 3.0), 0.05)
	print("ANTES na_frente pode=", terror_pode("na_frente"))
	for i in 3:
		memoria.olhou_atras()
	ok["na_frente"] = terror_pode("na_frente")
	if ok["na_frente"]:
		await terror_executar("na_frente")
	# 2. luz de sempre
	acender("cozinha")
	acender("sala")
	acender("cozinha")
	jog.position = Vector3(2.0, 0, -2.4)
	await get_tree().physics_frame
	ok["apaga_luz"] = terror_pode("apaga_luz_habito")
	if ok["apaga_luz"]:
		await terror_executar("apaga_luz_habito")
	ok["luz_cozinha_apagou"] = not luz_acesa["cozinha"]
	# 3. esconderijo
	memoria.escondeu("beliche")
	ok["manjado_1x"] = memoria.manjado("beliche")
	memoria.escondeu("beliche")
	ok["manjado_2x"] = memoria.manjado("beliche")
	# 4. rota
	memoria.tempo_zona = {"corredor": 200.0, "sala": 60.0}
	ok["rota"] = memoria.zona_favorita()
	# 5. cadeia da TV: TV mostra a cozinha; ele vai ver; depois a cadeira esta igual
	luz_geral(true)
	for c in COMODOS:
		luz_acesa[c] = true
	jog.position = Vector3(7.0, 0, 3.0)
	await get_tree().physics_frame
	ok["cadeia_tv_pode"] = terror_pode("cadeia_tv")
	var tv := _paralelo(func() -> void: await terror_executar("cadeia_tv"))
	await espera(0.6)
	jog.position = Vector3(1.6, 0, 2.2)
	await jog.virar_para(casa.tela_tv.global_position, 0.05)
	await espera(1.2)
	await _foto(pasta, "m1_tv_mostra_cozinha")
	await espera(4.0)
	jog.position = Vector3(6.0, 0, 3.6)
	await jog.virar_para(perturb.cadeira.global_position + Vector3(0, 0.4, 0), 0.05)
	await espera(1.5)
	_auto_toque()
	await _foto(pasta, "m2_cadeira_como_na_tv")
	while not tv["fim"]:
		await get_tree().process_frame
	ok["cadeira_puxada"] = perturb._cadeira_longe
	# 6. cadeia da cozinha (devolve a cadeira antes)
	perturb.cadeira.position = perturb.CADEIRA_POS
	perturb.cadeira.rotation_degrees.y = 90.0
	perturb._cadeira_longe = false
	jog.position = Vector3(2.6, 0, 2.0)
	await get_tree().physics_frame
	ok["cadeia_cozinha_pode"] = terror_pode("cadeia_cozinha")
	var cz := _paralelo(func() -> void: await terror_executar("cadeia_cozinha"))
	await espera(8.0)
	jog.position = Vector3(6.6, 0, 3.4)
	await jog.virar_para(perturb.cadeira.global_position + Vector3(0, 0.5, 0), 0.05)
	await espera(4.0)
	jog.position = Vector3(2.6, 0, 2.0)
	while not cz["fim"]:
		await get_tree().process_frame
	# 7. fotos -> o celular tira uma sozinho
	memoria.fotografou()
	memoria.fotografou()
	jog.position = Vector3(2.6, 0, 2.0)
	await jog.virar_para(Vector3(7.0, 1.4, 3.0), 0.05)
	ok["foto_sozinha_pode"] = terror_pode("foto_sozinha")
	var fs := _paralelo(func() -> void: await terror_executar("foto_sozinha"))
	await espera(3.0)
	await _foto(pasta, "m3_foto_sozinha")
	while not fs["fim"]:
		await get_tree().process_frame
	# 8. espelho
	jog.position = Vector3(1.2, 0, -4.6)
	await jog.virar_para(Vector3(0.15, 1.55, -4.6), 0.05)
	luz_acesa["banheiro"] = true
	casa.luz_banheiro.light_energy = 1.0
	var rf := _paralelo(func() -> void: await memoria.reflexo())
	await espera(1.0)
	await _foto(pasta, "m4_espelho")
	while not rf["fim"]:
		await get_tree().process_frame
	print("ESTADO tensao=", terror.tensao_100(), " ", terror.estado_nome())
	print("MEMORIA ", memoria.resumo())
	print("TESTE MEMORIA ", ok)
	get_tree().quit()


func _teste_terror() -> void:
	Engine.time_scale = 4.0
	hud.preto(0.0)
	_estado_pos_ato2()
	ato_atual = 2
	pia_livre = true
	for c in COMODOS:
		luz_acesa[c] = false
	luz_geral(false)
	acender("sala")
	jog.position = Vector3(2.6, 0, 2.0)
	jog.controle = true
	_esperando_obj = true
	var alvos := [Vector3(2.6, 0, 2.0), Vector3(7.0, 0, 3.6), Vector3(4.25, 0, -1.0), Vector3(2.0, 0, -2.4),
		Vector3(4.25, 0, -4.0), Vector3(1.2, 0, -5.0), Vector3(-3.0, 0, 2.5), Vector3(6.2, 0, 1.0)]
	var t0 := Time.get_ticks_msec()
	var proc := 0.0
	var amostras := 0
	var fim_jogo := 900.0
	var t_jogo := 0.0
	while t_jogo < fim_jogo:
		var alvo: Vector3 = alvos.pick_random()
		var ini := Time.get_ticks_msec()
		await _auto_ir(alvo)
		# para um pouco (a presenca reage a voce parar) e olha em volta
		await espera(randf_range(2.0, 6.0))
		jog.definir_direcao(randf() * 360.0)
		t_jogo += (Time.get_ticks_msec() - ini) / 1000.0 * Engine.time_scale
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		amostras += 1
	var h: Array[String] = terror.ev.historico
	var por_int := {1: 0, 2: 0, 3: 0}
	var seguidos := 0
	for i in h.size():
		por_int[terror.ev.intensidade(h[i])] += 1
		if i > 0 and h[i] == h[i - 1]:
			seguidos += 1
	print("TERROR RESUMO eventos=", h.size(), " por_intensidade=", por_int, " repetidos_seguidos=", seguidos)
	print("TERROR HISTORICO ", h)
	print("TERROR tempo_jogo=", int(t_jogo), " s  real=", (Time.get_ticks_msec() - t0) / 1000, " s  process_medio_ms=", snappedf(proc / maxf(amostras, 1) * 1000.0, 0.01))
	print("RELATORIO\n", analise.relatorio())
	print("FIM TERROR")
	get_tree().quit()


## Fotos de cada objeto que mexe (antes / durante / depois), em CASO73_SHOT.
## Portao de ferro abrindo/fechando + ~60 s de chuva em ciclos acelerados (ciclo_escala 0.3),
## com uma entrada em casa (abafamento) e um trovao. CASO73_SOLO=1 muta os efeitos (mede so a chuva).
func _teste_chuva() -> void:
	hud.preto(0.0)
	hud.controles_visiveis = false
	_estado_pos_ato2()
	jog.position = Vector3(1.7, 0, 7.4)
	jog.controle = false
	await jog.virar_para(Vector3(1.7, 1.0, 10.1), 0.05)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Musica"), true)
	if OS.get_environment("CASO73_SOLO") == "1":
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Sfx"), true)
	chuva.ciclo_escala = 0.3
	volume(amb_fora, -8.0, 0.5)
	volume(amb_dentro, -30.0, 0.5)
	var t0 := Time.get_ticks_msec()
	var marca := func(texto: String) -> void:
		print("CHUVA t=%d %s int=%.2f raj=%.2f" % [(Time.get_ticks_msec() - t0) / 1000, texto, chuva.intensidade, chuva.rajada_v])
	var tick := func() -> void:
		while true:
			await espera(2.0)
			marca.call("")
	tick.call()
	await espera(2.0)
	som3d("portao", Vector3(1.7, 1.0, 10.1), 0)
	await _abrir_portao(true)
	await espera(2.0)
	som3d("portao_fecha", Vector3(1.7, 1.0, 10.1), -4)
	await _abrir_portao(false)
	await espera(24.0)
	jog.position = Vector3(1.45, 0, 3.0)   # entra em casa: a chuva de fora abafa
	_amb_dentro(true)
	await espera(14.0)
	chuva.trovao()
	await espera(8.0)
	jog.position = Vector3(1.7, 0, 7.4)
	_amb_dentro(false)
	await espera(8.0)
	print("CHUVA OK")
	get_tree().quit()


func _teste_perturbacao() -> void:
	hud.preto(0.0)
	hud.controles_visiveis = false
	_estado_pos_ato2()
	for c in COMODOS:
		luz_acesa[c] = false
	luz_geral(true)
	var D := OS.get_environment("CASO73_SHOT")
	var foto := func(nome: String) -> void:
		if D != "":
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [D, nome])
		print("FOTO ", nome)
	# cozinha: cadeira e copo
	jog.position = Vector3(5.7, 0, 3.9)
	jog.controle = true
	await espera(0.3)
	await jog.virar_para(Vector3(7.2, 0.7, 2.9), 0.05)
	await espera(0.5)
	await foto.call("p1_cozinha_antes")
	perturb.executar("cadeira_arrasta")
	await espera(0.45)
	await foto.call("p2_cadeira_meio")
	await espera(1.0)
	await foto.call("p3_cadeira_depois")
	perturb.executar("copo_cai")
	await espera(1.75)
	await foto.call("p4_copo_escorrega")
	await espera(0.55)
	await foto.call("p5_copo_caindo")
	await espera(1.0)
	await foto.call("p6_copo_cacos")
	# corredor: lampada e quadro
	jog.position = Vector3(4.25, 0, 0.3)
	await espera(0.3)
	await jog.virar_para(Vector3(4.6, 1.7, -2.4), 0.05)
	await espera(0.5)
	await foto.call("p7_corredor_antes")
	perturb.executar("lampada_balanca")
	await espera(0.4)
	await foto.call("p8_lampada_1")
	await espera(0.4)
	await foto.call("p9_lampada_2")
	await espera(2.0)
	perturb.executar("quadro_cai")
	await espera(2.2)
	await foto.call("p10_quadro_caindo")
	await espera(1.5)
	await foto.call("p11_quadro_chao")
	# porta: do corredor, olhando as portas
	jog.position = Vector3(4.25, 0, -1.2)
	casa.porta_banheiro.rotation_degrees.y = casa.porta_banheiro.get_meta("base", 0.0)
	await espera(0.3)
	var pt: Node3D = perturb._porta_perto()
	print("PORTA ", pt.name if pt != null else "nenhuma")
	if pt != null:
		await jog.virar_para(pt.global_position + Vector3(0, 1.2, 0), 0.05)
		await espera(0.4)
		await foto.call("p12_porta_antes")
		perturb.executar("porta_abre")
		await espera(4.8)
		await foto.call("p13_porta_aberta")
	print("FIM PERTURBACAO")
	get_tree().quit()


## Cada descoberta nos atos 1, 2 e 3 (texto muda?) e foto de cada objeto em CASO73_SHOT.
func _teste_descobertas() -> void:
	hud.preto(0.0)
	_estado_pos_ato2()
	luz_geral(true)
	_auto_toque()
	var D := OS.get_environment("CASO73_SHOT")
	# de onde olhar cada uma (posicao do jogador)
	var de := {"foto_familia": Vector3(2.35, 0, 1.4), "marcas": Vector3(4.25, 0, -1.0), "gaveta": Vector3(2.57, 0, -1.35),
		"calendario": Vector3(7.6, 0, 3.0), "radio": Vector3(7.6, 0, 1.2), "espelho": Vector3(0.9, 0, -4.7)}
	for ato in [1, 2, 3]:
		ato_atual = ato
		await espera(2.2)
		for id: String in descobertas.LISTA:
			jog.position = de[id]
			jog.controle = true
			await espera(0.2)
			await jog.virar_para(descobertas.POS[id], 0.05)
			await espera(0.4)
			var foco_ok: bool = jog.foco != null and str(jog.foco.get_meta("acao")) == "desc_" + id
			print("FOCO ", id, " ", foco_ok, " ", jog.foco.get_meta("acao") if jog.foco != null else "-")
			if D != "" and ato != 2:
				await RenderingServer.frame_post_draw
				get_tree().root.get_texture().get_image().save_png("%s/d%d_%s.png" % [D, ato, id])
			_on_interagiu("desc_" + id)
			await espera(0.3)
			while descobertas._ocupado:
				await get_tree().process_frame
	print("DESCOBERTAS total=", descobertas.total(), " atencao=", terror.atencao)
	print("RELATORIO\n", analise.relatorio())
	print("FIM DESCOBERTAS")
	get_tree().quit()

