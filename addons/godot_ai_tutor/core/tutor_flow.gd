class_name TutorFlow
extends RefCounted
## Decide se e quando un'intenzione della persona arriva al motore.
##
## Ogni chiamata che può raggiungere Claude passa da qui: senza API key si
## apre Impostazioni, senza consenso si apre la finestra del consenso, e
## l'intenzione resta in attesa finché la persona non risponde. Rifiutare non
## invia nulla e lascia il tutorial com'è. *Riprova* ripete l'ultima
## intenzione accettata dal motore (o chiede il dettaglio del passo corrente).

## Sta per partire un nuovo tutorial (il plugin toglie le evidenziazioni).
signal starting()

const MSG_NO_KEY := "Inserisci la tua API key in Impostazioni: l'azione riparte appena la salvi."
const MSG_KEY_CANCELED := "Non è stato inviato nulla: senza API key il tutor non può chiamare Claude."
const MSG_NO_CONSENT := "Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare Claude."
const MSG_RESUME_WAITING := "Tutorial ripreso. Per preparare il passo serve Claude: premi Riprova."

var _engine
var _dock
var _read_settings: Callable
var _write_consent: Callable
var _open_consent: Callable
var _open_settings: Callable
var _load_saved: Callable
var _last_intent := Callable()
var _last_was_start := false
var _state_before_start = null
var _pending := Callable()
var _pending_is_start := false


## engine: TutorialEngine o simile (busy, state, start, resume, verify, tick).
## dock: oggetto con show_notice(text) e show_outline(state).
## read_settings() -> {"api_key", "consent"}; write_consent(bool);
## open_consent() e open_settings() aprono le finestre, che rispondono con
## consent_answered / settings_saved / settings_canceled;
## load_saved() -> TutorialState salvato o null (sola lettura).
func setup(engine, dock, read_settings: Callable, write_consent: Callable, open_consent: Callable,
		open_settings: Callable, load_saved: Callable) -> void:
	_engine = engine
	_dock = dock
	_read_settings = read_settings
	_write_consent = write_consent
	_open_consent = open_consent
	_open_settings = open_settings
	_load_saved = load_saved


func create(text: String) -> void:
	_gate(_engine.start.bind(text), true)


func request(intent: Callable) -> void:
	_gate(intent, false)


func retry() -> void:
	if _engine.busy:
		return
	var state = _engine.state
	var start_failed: bool = _last_was_start and state == _state_before_start
	if not start_failed and state != null and not state.is_finished() and not _has_detail(state.current_step()):
		_gate(_engine.verify, false)
	elif _last_intent.is_valid():
		_gate(_last_intent, _last_was_start)


## Senza Claude il passo da dettagliare non si può preparare: si mostra la
## scaletta salvata e si aspetta *Riprova*, senza aprire finestre all'avvio.
func resume() -> void:
	var saved = _load_saved.call()
	if saved == null or saved.is_finished() or _has_detail(saved.current_step()) or _missing() == "":
		_engine.resume()
		return
	_last_intent = _engine.resume
	_last_was_start = false
	_dock.show_outline(saved)
	_dock.show_notice(MSG_RESUME_WAITING)


## Ogni secondo: il controllo può chiudere il passo e chiedere il successivo.
func tick() -> void:
	if _missing() == "":
		_engine.tick()


func consent_answered(accepted: bool) -> void:
	var intent := _pending
	var is_start := _pending_is_start
	_pending = Callable()
	if not accepted:
		_dock.show_notice(MSG_NO_CONSENT)
		return
	_write_consent.call(true)
	if intent.is_valid():
		_gate(intent, is_start)


func settings_saved() -> void:
	var intent := _pending
	var is_start := _pending_is_start
	_pending = Callable()
	if intent.is_valid() and _missing() != "key":
		_gate(intent, is_start)


func settings_canceled() -> void:
	if _pending.is_valid():
		_pending = Callable()
		_dock.show_notice(MSG_KEY_CANCELED)


# --- Internals ---


func _gate(intent: Callable, is_start: bool) -> void:
	if _engine.busy:
		return
	match _missing():
		"key":
			_hold(intent, is_start)
			_dock.show_notice(MSG_NO_KEY)
			_open_settings.call()
		"consent":
			_hold(intent, is_start)
			_open_consent.call()
		_:
			_last_intent = intent
			_last_was_start = is_start
			if is_start:
				_state_before_start = _engine.state
				starting.emit()
			intent.call()


func _hold(intent: Callable, is_start: bool) -> void:
	_pending = intent
	_pending_is_start = is_start


## "key", "consent" o "" se si può chiamare Claude.
func _missing() -> String:
	var s: Dictionary = _read_settings.call()
	if str(s.get("api_key", "")).strip_edges() == "":
		return "key"
	if not bool(s.get("consent", false)):
		return "consent"
	return ""


static func _has_detail(step: Dictionary) -> bool:
	var detail: Variant = step.get("detail", {})
	return detail is Dictionary and not detail.is_empty()
