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

## Vazio = SEM SERVIDOR: mesmo Wi-Fi (ou roteador do celular). O celular que cria a sala vira o
## servidor e o codigo de 4 letras guarda o final do IP dele (o outro completa com o proprio IP).
## Com um endereco wss:// (servidor/relay.js hospedado), funciona pela internet.
const URL_PADRAO := ""
const PORTA_LAN := 8787
const LETRAS_LAN := "ABCDEFGHJKMNPRST"     # 16 letras = 1 digito hexadecimal cada

var lan := ""              # "" | "host" | "guest"
var _srv: TCPServer
var _tem_par := false
var _t_conectando := 0.0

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


## Meu IPv4 da rede local (Wi-Fi / roteador do celular).
static func ip_local() -> String:
	if OS.get_environment("CASO73_IP_LOCAL") != "":
		return OS.get_environment("CASO73_IP_LOCAL")      # testes
	var melhor := ""
	for a in IP.get_local_addresses():
		var s: String = a
		if s.count(".") != 3:
			continue
		if s.begins_with("192.168."):
			return s
		if s.begins_with("10.") or (s.begins_with("172.") and int(s.split(".")[1]) >= 16 and int(s.split(".")[1]) <= 31):
			melhor = s
	return melhor


## Sem servidor: este celular abre a sala. Devolve o codigo ("" se nao tem rede local).
func criar_lan() -> String:
	desconectar()
	var ip := ip_local()
	if ip == "":
		erro.emit("sem Wi-Fi. Conecte no Wi-Fi ou ligue o roteador do celular")
		return ""
	_srv = TCPServer.new()
	if _srv.listen(PORTA_LAN) != OK:
		erro.emit("não consegui abrir a sala neste celular")
		return ""
	lan = "host"
	_tem_par = false
	ws = WebSocketPeer.new()
	_aberto_antes = false
	var o := ip.split(".")
	var c := ""
	for n in [int(o[2]), int(o[3])]:
		c += LETRAS_LAN[n >> 4] + LETRAS_LAN[n & 15]
	set_process(true)
	sala_criada.emit(c)
	return c


## Sem servidor: entra na sala do amigo pelo codigo.
func entrar_lan(codigo: String) -> void:
	desconectar()
	var c := codigo.to_upper().strip_edges()
	var ip := ip_local()
	if ip == "":
		erro.emit("sem Wi-Fi. Os dois precisam estar no mesmo Wi-Fi")
		return
	var v: Array[int] = []
	for ch in c:
		var k := LETRAS_LAN.find(ch)
		if k < 0:
			erro.emit("código inválido")
			return
		v.append(k)
	if v.size() != 4:
		erro.emit("código inválido")
		return
	var o := ip.split(".")
	var alvo := "%s.%s.%d.%d" % [o[0], o[1], v[0] * 16 + v[1], v[2] * 16 + v[3]]
	lan = "guest"
	url_lan = "ws://%s:%d" % [alvo, PORTA_LAN]
	ws = WebSocketPeer.new()
	_aberto_antes = false
	_fila.clear()
	_t_conectando = 0.0
	if ws.connect_to_url(url_lan) != OK:
		erro.emit("código inválido")
		return
	set_process(true)


var url_lan := ""


func conectar() -> void:
	lan = ""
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
	if _srv != null:
		_srv.stop()
		_srv = null
	set_process(false)
	conectado = false
	_tem_par = false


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


func _process(dt: float) -> void:
	if lan == "host" and not _tem_par:
		# sala aberta: espera o amigo conectar
		if _srv != null and _srv.is_connection_available():
			ws = WebSocketPeer.new()
			ws.accept_stream(_srv.take_connection())
			_tem_par = true
		return
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_CONNECTING and lan == "guest":
		_t_conectando += dt
		if _t_conectando > 8.0:
			ws.close()
			set_process(false)
			erro.emit("não achei a sala. Confira o código e se vocês estão no MESMO Wi-Fi")
			return
	if st == WebSocketPeer.STATE_OPEN:
		if not _aberto_antes:
			_aberto_antes = true
			conectado = true
			if lan == "host":
				parceiro_entrou.emit()
			elif lan == "guest":
				entrou_na_sala.emit()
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
		elif lan == "guest":
			erro.emit("não achei a sala. Confira o código e se vocês estão no MESMO Wi-Fi")
		elif lan == "":
			erro.emit("não consegui conectar ao servidor")
		else:
			# host: o amigo tentou e caiu antes de abrir; volta a esperar
			_tem_par = false
			set_process(true)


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
