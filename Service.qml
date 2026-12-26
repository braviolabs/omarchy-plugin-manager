import QtQuick
import Quickshell
import Quickshell.Io
import "AppStoreBridge.js" as AppStoreBridge

// Always-on service half of the macOS Tahoe 26 App Store (Omarchy Plugin &
// Package Store). Owns the floating AppStoreWindow, registers the `app-store`
// IPC target, and installs ~/.local/share/applications/app-store.desktop with
// the Mac App Store icon so it appears in Launchpad & the Omarchy launcher.
Scope {
  id: root

  property string omarchyPath: ""
  property var shell: null
  property var manifest: null

  readonly property string pluginId: manifest && manifest.id
    ? String(manifest.id) : "io.github.juancasanueva.plugin-manager"
  readonly property bool opened: windowLoader.item ? windowLoader.item.shown : false
  readonly property int totalUpdateCount: windowLoader.item ? windowLoader.item.totalUpdateCount : 0

  property string pendingTab: ""
  property string pendingPreviewMode: ""
  property string pendingSearch: ""

  function show() {
    windowLoader.active = true
    if (windowLoader.item) windowLoader.item.show()
  }

  function hide() {
    if (windowLoader.item) windowLoader.item.hide()
  }

  function open() { show() }
  function close() { hide() }

  function toggle() {
    if (opened) hide()
    else show()
  }

  function openTab(tab) {
    pendingTab = String(tab || "discover")
    show()
    applyPending()
  }

  function setPreviewMode(mode) {
    pendingPreviewMode = String(mode || "")
    if (windowLoader.item) {
      windowLoader.item.setPreviewMode(pendingPreviewMode)
      pendingPreviewMode = ""
    }
  }

  function setSearch(query) {
    pendingSearch = String(query || "")
    if (windowLoader.item) {
      windowLoader.item.setSearch(pendingSearch)
      pendingSearch = ""
    }
  }

  function applyPending() {
    if (!windowLoader.item) return
    if (pendingPreviewMode !== "") {
      windowLoader.item.setPreviewMode(pendingPreviewMode)
      pendingPreviewMode = ""
    }
    if (pendingTab !== "") {
      windowLoader.item.openTab(pendingTab)
      pendingTab = ""
    }
    if (pendingSearch !== "") {
      windowLoader.item.setSearch(pendingSearch)
      pendingSearch = ""
    }
  }

  Component.onCompleted: {
    AppStoreBridge.registerService(root)
    installDesktopEntry()
  }
  Component.onDestruction: {
    AppStoreBridge.unregisterService(root)
    removeDesktopEntry()
  }

  IpcHandler {
    target: "app-store"
    function show(): void { root.show() }
    function hide(): void { root.hide() }
    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.toggle() }
    function openTab(tab: string): void { root.openTab(tab) }
    function setPreviewMode(mode: string): void { root.setPreviewMode(mode) }
    function setSearch(query: string): void { root.setSearch(query) }
    function openPlugin(pluginId: string): void {
      root.show()
      if (windowLoader.item) windowLoader.item.openPluginById(pluginId)
    }
    function openPackage(pkgName: string): void {
      root.show()
      if (windowLoader.item) windowLoader.item.openPackageByName(pkgName)
    }
    function status(): string {
      var w = windowLoader.item
      return JSON.stringify({
        opened: root.opened,
        activeNav: w ? w.activeNav : "",
        subView: w && w.subView ? w.subView.kind : "",
        catalogCount: w ? w.catalogCount : 0,
        installedPlugins: w ? w.installedPluginCount : 0,
        installedPackages: w ? w.installedPackageCount : 0,
        totalUpdateCount: root.totalUpdateCount
      })
    }
  }

  Loader {
    id: windowLoader
    active: false
    asynchronous: true
    source: Qt.resolvedUrl("tahoe/AppStoreWindow.qml")
    onLoaded: {
      if (item) {
        item.shell = Qt.binding(function() { return root.shell })
        item.pluginId = Qt.binding(function() { return root.pluginId })
        item.show()
        root.applyPending()
      }
    }
  }

  // ---- Desktop launcher + App Store icon installation ----
  readonly property string sourceDir: {
    var url = String(Qt.resolvedUrl("."))
    if (url.indexOf("file://") !== 0) return ""
    try { url = decodeURIComponent(url.substring(7)) } catch (e) { return "" }
    return url.replace(/\/$/, "")
  }

  readonly property string destDesktop: Quickshell.env("HOME") + "/.local/share/applications/app-store.desktop"
  readonly property string destIcon: Quickshell.env("HOME") + "/.local/share/icons/hicolor/512x512/apps/app-store.png"
  readonly property string marker: "^X-OmarchyAppStore-Managed=true$"

  readonly property string installScript:
      '[ -f "$1" ] || exit 0\n'
    + '[ -L "$2" ] && exit 0\n'
    + 'if [ -e "$2" ] && ! grep -q "$3" "$2"; then exit 0; fi\n'
    + 'mkdir -p "${2%/*}" "${5%/*}" || exit 0\n'
    + 'if [ -f "$4" ]; then cp -f "$4" "$5" 2>/dev/null || true; fi\n'
    + 'tmp=$(mktemp "$2.as.XXXXXX") || exit 0\n'
    + 'sed "s|@ICON@|$5|" "$1" >"$tmp" || { rm -f "$tmp"; exit 0; }\n'
    + 'chmod 644 "$tmp"\n'
    + 'if cmp -s "$tmp" "$2"; then rm -f "$tmp"; else mv -f "$tmp" "$2"; fi\n'

  readonly property string removeScript:
      '[ -L "$1" ] && exit 0\n'
    + 'grep -q "$2" "$1" 2>/dev/null && rm -f "$1"\n'

  property bool desktopInstalled: false

  function installDesktopEntry() {
    if (desktopInstalled || sourceDir === "") return
    desktopInstalled = true
    Quickshell.execDetached([
      "sh", "-c", installScript, "sh",
      sourceDir + "/app-store.desktop",
      destDesktop,
      marker,
      sourceDir + "/assets/app-store-dark.png",
      destIcon
    ])
  }

  function removeDesktopEntry() {
    if (!desktopInstalled) return
    Quickshell.execDetached(["sh", "-c", removeScript, "sh", destDesktop, marker])
  }
}
