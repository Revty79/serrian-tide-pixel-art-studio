extends RefCounted

var _lock := Mutex.new()
var _stopped := false
var _message := ""


func cancel() -> void:
	_lock.lock()
	_stopped = true
	_message = "Stopping the local conversion…"
	_lock.unlock()


func update(message := "") -> bool:
	_lock.lock()
	if not message.is_empty() and not _stopped:
		_message = message
	var stopped := _stopped
	_lock.unlock()
	return not stopped


func status() -> String:
	_lock.lock()
	var value := _message
	_lock.unlock()
	return value
