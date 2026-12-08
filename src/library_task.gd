extends RefCounted

var _lock := Mutex.new()
var _state := {"cancel": false, "done": 0, "total": 0, "message": ""}


func progress(done: int, total: int, message: String) -> void:
	_lock.lock()
	_state.done = done
	_state.total = total
	_state.message = message
	_lock.unlock()


func read() -> Dictionary:
	_lock.lock()
	var result := _state.duplicate()
	_lock.unlock()
	return result


func cancel() -> void:
	_lock.lock()
	_state.cancel = true
	_lock.unlock()


func cancelled() -> bool:
	_lock.lock()
	var stopped: bool = _state.cancel
	_lock.unlock()
	return stopped
