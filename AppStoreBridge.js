.pragma library

// Shared singleton bridge between Service.qml, Expanded.qml, and BarWidget.qml
// so every trigger (App Launcher .desktop, IPC, panel summon, or bar click)
// opens the exact same macOS Tahoe 26 App Store window without duplicating it.
var _service = null

function registerService(svc) {
  _service = svc
}

function unregisterService(svc) {
  if (_service === svc) _service = null
}

function hasService() {
  return _service !== null
}

function show() {
  if (_service && typeof _service.show === "function") {
    _service.show()
    return true
  }
  return false
}

function hide() {
  if (_service && typeof _service.hide === "function") {
    _service.hide()
    return true
  }
  return false
}

function toggle() {
  if (_service && typeof _service.toggle === "function") {
    _service.toggle()
    return true
  }
  return false
}

function openTab(tab) {
  if (_service && typeof _service.openTab === "function") {
    _service.openTab(tab)
    return true
  }
  return false
}

function isOpened() {
  return _service ? _service.opened === true : false
}

function updateCount() {
  return _service ? Number(_service.totalUpdateCount || 0) : 0
}
