extends Node
## Cliente do relay de salas (servidor/relay.js). WebSocket, texto JSON.
## Uso: conectar() -> criar_sala() ou entrar_sala("ABCD") -> enviar({...}).
## Sinais: sala_criada(codigo), parceiro_entrou, entrou_na_sala, erro(texto), recebido(dict), parceiro_saiu, caiu.

signal sala_criada(codigo: String)
signal parceiro_entrou
signal entrou_na_sala
signal erro(texto: String)
signal recebido(d: Dictionary)
signal parceiro_saiu
signal caiu

## Endereco do relay publicado. Troque quando hospedar (ver servidor/LEIAME.md).
## Tambem pode ser trocado sem recompilar: user://rede.cfg  [rede] url="wss://..."
const URL_PADRAO := "ws://127.0.0.1:8787"

var ws := WebSocketPeer.new()
var url := URL_PADRAO
var conectado := false
var _aberto_antes := false
var _fila: Array = []


func _ready() -> void:
	set_process(false)
	var c := ConfigFile.new()
	if c.load("user://rede.cfg") == OK:
		url = str(c.get_value("rede", "url", URL_PADRAO))
	var env := OS.get_environment("CASO73_RELAY")
	if env != "":
		url = env


func conectar() -> void:
	ws = WebSocketPeer.new()
	conectado = false
	_aberto_antes = false
	_fila.clear()
	if ws.connect_to_url(url) != OK:
		erro.emit("endereço do servidor inválido")
		return
	set_process(true)


func desconectar() -> void:
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.close()
	set_process(false)
	conectado = false


func criar_sala() -> void:
	_enviar_cru({"t": "criar"})


func entrar_sala(codigo: String) -> void:
	_enviar_cru({"t": "entrar", "c": codigo.to_upper().strip_edges()})


## Mensagem do jogo para o outro jogador.
func enviar(d: Dictionary) -> void:
	_enviar_cru({"t": "msg", "d": d})


func _enviar_cru(o: Dictionary) -> void:
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(o))
	elif ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		_fila.append(o)      # ainda conectando


func _process(_dt: float) -> void:
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _aberto_antes:
			_aberto_antes = true
			conectado = true
			for o in _fila:
				ws.send_text(JSON.stringify(o))
			_fila.clear()
		while ws.get_available_packet_count() > 0:
			_tratar(ws.get_packet().get_string_from_utf8())
	elif st == WebSocketPeer.STATE_CLOSED:
		set_process(false)
		conectado = false
		if _aberto_antes:
			caiu.emit()
		else:
			erro.emit("não consegui conectar ao servidor")


func _tratar(txt: String) -> void:
	var v: Variant = JSON.parse_string(txt)
	if typeof(v) != TYPE_DICTIONARY:
		return
	var m: Dictionary = v
	match str(m.get("t", "")):
		"sala":
			sala_criada.emit(str(m.get("c", "")))
		"entrou":
			parceiro_entrou.emit()
		"ok":
			entrou_na_sala.emit()
		"erro":
			erro.emit(str(m.get("m", "erro")))
		"saiu":
			parceiro_saiu.emit()
		"msg":
			if typeof(m.get("d")) == TYPE_DICTIONARY:
				recebido.emit(m["d"])
