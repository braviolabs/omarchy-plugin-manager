import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons
import "../Model.js" as Model
import ".." as Root

// Authentic macOS Tahoe 26 App Store floating window for Omarchy.
// Combines the full Omarchy Plugin Manager backend (PluginStore + Model.js)
// with a dedicated Arch/Omarchy/AUR Packages backend (PackageStore) inside a
// Liquid Glass floating-sidebar Tahoe 26 UI.
Item {
  id: root

  property var shell: null
  property string pluginId: "io.github.juancasanueva.plugin-manager"

  readonly property bool shown: window.visible
  readonly property int totalUpdateCount: store.behindCount + pkgStore.updatesTotalCount
  readonly property int catalogCount: store.catalog ? store.catalog.length : 0
  readonly property int installedPluginCount: store.installedTotal
  readonly property int installedPackageCount: pkgStore.installedCount

  // ---- Active Navigation State ----
  // navId: "discover" | "packages" | "appearance" | "productivity" | "widgets"
  //      | "develop" | "categories" | "updates" | "account"
  property string activeNav: "discover"
  property var subView: null
  // subView shapes:
  //   null
  //   { kind: "pluginDetail", entry: <catalogEntry|null>, row: <installedRow|null> }
  //   { kind: "packageDetail", pkg: <pkgObj> }
  //   { kind: "collection", title: "...", categories: [...], sortMode: "...", verifiedOnly: bool }

  property string searchText: ""
  property string searchQuery: ""
  property var openedOn: null
  property var barSnapshot: null

  // User profile info (for bottom-left sidebar profile badge like tahoe-app-store.jpg)
  property string userDisplayName: Quickshell.env("USER") || "User"
  readonly property string userInitials: {
    var parts = String(userDisplayName || "U").trim().split(/\s+/)
    if (parts.length >= 2) return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase()
    return String(userDisplayName || "U").slice(0, 2).toUpperCase()
  }

  Process {
    id: userNameProc
    command: ["sh", "-c", "getent passwd \"$(id -un)\" | cut -d: -f5 | cut -d, -f1"]
    running: true
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var name = text.trim()
        if (name !== "") root.userDisplayName = name
      }
    }
  }

  // ---- Backends (Plugins + Packages) ----
  Root.PluginStore {
    id: store
    watchConfig: root.shown
    selfId: root.pluginId
    shell: root.shell
    onBrowseUrlRequested: function(url) { root.openExternalUrl(url) }
    onNoticePosted: function(text, isError) {
      if (root.shown) toast.show(text, isError)
    }
  }

  Root.PackageStore {
    id: pkgStore
    onNoticePosted: function(text, isError) {
      if (root.shown) toast.show(text, isError)
    }
  }

  Root.ReleaseNavigator { id: releaseNavigator }

  function openExternalUrl(url) {
    if (!url || String(url).trim() === "") return
    releaseNavigator.navigate(String(url))
  }

  function openGithubCandidates(candidates, fallbackUrl) {
    releaseNavigator.request(candidates, fallbackUrl)
  }

  function copyToClipboard(text, message) {
    if (!text) return
    Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | wl-copy', "sh", String(text)])
    toast.show(message || "Copied to clipboard", false)
  }

  // Keep detail view synced when catalog or installed rows refresh
  Connections {
    target: store
    function onRowsChanged() {
      if (root.subView && root.subView.kind === "pluginDetail") {
        var id = root.subView.row ? root.subView.row.id
          : (root.subView.entry ? root.subView.entry.id : "")
        if (id !== "") {
          root.subView = {
            kind: "pluginDetail",
            entry: Model.findRow(store.catalog || [], id) || root.subView.entry,
            row: Model.findRow(store.rows || [], id)
          }
        }
      }
    }
    function onCatalogChanged() {
      if (root.subView && root.subView.kind === "pluginDetail") {
        var id = root.subView.entry ? root.subView.entry.id
          : (root.subView.row ? root.subView.row.id : "")
        if (id !== "") {
          root.subView = {
            kind: "pluginDetail",
            entry: Model.findRow(store.catalog || [], id) || root.subView.entry,
            row: Model.findRow(store.rows || [], id)
          }
        }
      }
    }
  }

  function refreshBarLayout() {
    barSnapshot = Model.barLayoutSnapshot(
      root.shell && root.shell.barConfig ? root.shell.barConfig.layout : null)
    store.reconcileBarMove(false)
  }

  onShellChanged: refreshBarLayout()
  Connections {
    target: root.shell
    function onBarConfigChanged() { root.refreshBarLayout() }
  }

  // ---- Window Lifecycle ----
  function focusedScreen() {
    var monitor = Hyprland.focusedMonitor
    var name = monitor ? String(monitor.name || "") : ""
    if (name === "") return null
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++)
      if (String(screens[i].name) === name) return screens[i]
    return null
  }

  function show() {
    openedOn = focusedScreen()
    window.visible = true
    refreshBarLayout()
    store.loadOnOpen()
    pkgStore.loadFeatured(false)
    pkgStore.checkUpdates(false)
    Qt.callLater(function() { keyScope.forceActiveFocus() })
  }

  function hide() {
    window.visible = false
    store.cancelPending()
  }

  function toggle() {
    if (shown) hide()
    else show()
  }

  function openTab(tab) {
    var t = String(tab || "discover").toLowerCase()
    var valid = ["discover", "packages", "appearance", "productivity", "widgets", "develop", "categories", "updates", "account"]
    if (valid.indexOf(t) !== -1) {
      activeNav = t
      subView = null
      if (t === "packages") pkgStore.loadFeatured(false)
      if (t === "updates") {
        store.checkUpdates()
        pkgStore.checkUpdates(false)
      }
    }
    if (!shown) show()
  }

  function setPreviewMode(mode) {
    TahoePalette.modeOverride = String(mode || "")
  }

  function setSearch(query) {
    searchText = String(query || "")
    searchQuery = searchText.trim()
    searchInput.text = searchText
  }

  function minimizeWindow() {
    Quickshell.execDetached(["omarchy-hyprland-window-minimize"])
  }

  function toggleZoomWindow() {
    Hyprland.dispatch('hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })')
  }

  // ---- Navigation helpers ----
  function openPluginById(id) {
    var target = String(id || "").trim()
    if (target === "" && store.catalog && store.catalog.length > 0) {
      // Prefer a top verified plugin with a preview image when no explicit id is passed
      for (var i = 0; i < store.catalog.length; i++) {
        var c = store.catalog[i]
        if (c.verified && c.thumbnail && !c.installed) { target = c.id; break }
      }
      if (target === "") target = store.catalog[0].id
    }
    if (target === "") return
    var entry = Model.findRow(store.catalog || [], target)
    var row = Model.findRow(store.rows || [], target)
    if (entry || row) openPluginDetail(entry, row)
  }

  function openPackageByName(name) {
    var target = String(name || "").trim()
    if (target === "") return
    openPackageDetail({ name: target, source: "auto" })
  }

  function openPluginDetail(entry, row) {
    var id = (row && row.id) ? row.id : (entry && entry.id ? entry.id : "")
    var resolvedRow = row || (id !== "" ? Model.findRow(store.rows || [], id) : null)
    var resolvedEntry = entry || (id !== "" ? Model.findRow(store.catalog || [], id) : null)
    subView = {
      kind: "pluginDetail",
      entry: resolvedEntry,
      row: resolvedRow
    }
  }

  function openPackageDetail(pkg) {
    if (!pkg || !pkg.name) return
    subView = {
      kind: "packageDetail",
      pkg: pkg
    }
    pkgStore.loadPackageInfo(pkg.name, pkg.source || "auto")
  }

  function openCollection(title, categories, sortMode, verifiedOnly) {
    subView = {
      kind: "collection",
      title: String(title || "Plugins"),
      categories: categories || [],
      sortMode: sortMode || Model.CATALOG_SORT_HEARTS,
      verifiedOnly: verifiedOnly === true
    }
  }

  function goBack() {
    if (subView !== null) {
      subView = null
    } else if (searchQuery !== "") {
      setSearch("")
    }
  }

  onSearchTextChanged: {
    if (searchText.trim() === "") {
      searchDebounce.stop()
      searchQuery = ""
    } else {
      searchDebounce.restart()
    }
  }

  Timer {
    id: searchDebounce
    interval: 160
    onTriggered: root.searchQuery = root.searchText.trim()
  }

  // ---- 8 Authentic macOS Tahoe 26 Sidebar Navigation Items ----
  readonly property var navItems: [
    { id: "discover",     label: "Discover",     icon: "󰓒" },
    { id: "packages",     label: "Packages",     icon: "󰏗" },
    { id: "appearance",   label: "Appearance",   icon: "󰃣" },
    { id: "productivity", label: "Productivity", icon: "" },
    { id: "widgets",      label: "Widgets",      icon: "󱓟" },
    { id: "develop",      label: "Develop",      icon: "󰣪" },
    { id: "categories",   label: "Categories",   icon: "󱇙" },
    { id: "updates",      label: "Updates",      icon: "󰄠" }
  ]

  // Category mappings for the sidebar plugin sections
  function categoriesForNav(nav) {
    switch (nav) {
      case "appearance":   return ["Appearance", "Desktop"]
      case "productivity": return ["Productivity"]
      case "widgets":      return ["Widgets", "Bar widgets", "Panels", "Overlays", "Bars"]
      case "develop":      return ["Developer Tools", "System", "Hardware", "Services"]
      default:             return []
    }
  }

  function headingForNav(nav) {
    switch (nav) {
      case "appearance":   return "Appearance"
      case "productivity": return "Productivity"
      case "widgets":      return "Widgets"
      case "develop":      return "Develop"
      default:             return "Plugins"
    }
  }

  function subtitleForNav(nav) {
    switch (nav) {
      case "appearance":   return "Themes, docks, cursors, lock screens, and visual polish"
      case "productivity": return "Focus timers, launchers, notes, and daily workflow tools"
      case "widgets":      return "Bar indicators, overlays, panels, and live monitors"
      case "develop":      return "Developer tools, system controls, hardware, and services"
      default:             return ""
    }
  }

  readonly property bool showingPluginSearch: searchQuery !== ""
    && activeNav !== "packages" && activeNav !== "account" && subView === null

  // ---------------- Floating macOS Tahoe 26 App Store Window ----------------
  FloatingWindow {
    id: window
    visible: false
    screen: root.openedOn !== null ? root.openedOn : null
    title: "App Store"
    color: TahoePalette.windowBackground
    implicitWidth: 1060
    implicitHeight: 720
    minimumSize: Qt.size(980, 660)

    onClosed: root.hide()

    readonly property bool isWindowActive: {
      if (window.active) return true
      var tl = Hyprland.activeToplevel
      if (!tl) return true
      return String(tl.title || "") === "App Store"
    }

    FocusScope {
      id: keyScope
      anchors.fill: parent
      focus: true

      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
        var alt = (event.modifiers & Qt.AltModifier) !== 0

        if (store.confirming) {
          if (event.key === Qt.Key_Escape) { store.cancelPending(); event.accepted = true }
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { store.confirmPending(); event.accepted = true }
          return
        }
        if (store.placing) {
          if (event.key === Qt.Key_Escape) { store.cancelPending(); event.accepted = true }
          return
        }

        if ((ctrl && event.key === Qt.Key_F) || (!searchInput.activeFocus && event.text === "/")) {
          searchInput.forceActiveFocus()
          searchInput.selectAll()
          event.accepted = true
          return
        }
        if (ctrl && event.key === Qt.Key_W) {
          root.hide()
          event.accepted = true
          return
        }
        if ((ctrl && event.key === Qt.Key_BracketLeft) || (alt && event.key === Qt.Key_Left)) {
          root.goBack()
          event.accepted = true
          return
        }
        if (searchInput.activeFocus) {
          if (event.key === Qt.Key_Escape) {
            if (root.searchText !== "") root.setSearch("")
            else keyScope.forceActiveFocus()
            event.accepted = true
          }
          return
        }
        if (event.key === Qt.Key_Escape) {
          if (root.subView !== null) root.subView = null
          else if (root.searchText !== "") root.setSearch("")
          else root.hide()
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Backspace && root.subView !== null) {
          root.subView = null
          event.accepted = true
          return
        }
        // Quick number shortcuts 1..8 for sidebar tabs
        if (!ctrl && !alt && event.text >= "1" && event.text <= "8") {
          var idx = parseInt(event.text, 10) - 1
          if (idx >= 0 && idx < root.navItems.length) {
            root.openTab(root.navItems[idx].id)
            event.accepted = true
          }
        }
      }

      // ================== MAIN LAYOUT ==================
      Item {
        anchors.fill: parent

        // ---- FLOATING LIQUID GLASS SIDEBAR (exact tahoe-app-store.jpg inset card) ----
        Rectangle {
          id: sidebarCard
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          anchors.margins: 10
          width: 218
          radius: TahoePalette.sidebarRadius
          clip: true
          gradient: Gradient {
            GradientStop { position: 0.0; color: TahoePalette.sidebarTop }
            GradientStop { position: 1.0; color: TahoePalette.sidebarBottom }
          }
          border.width: 1
          border.color: TahoePalette.sidebarBorder

          // Subtle Liquid Glass inner top rim highlight
          Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: TahoePalette.sidebarRadius - 1
            color: "transparent"
            border.width: 1
            border.color: TahoePalette.sidebarInnerHighlight
          }

          ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // 1. Traffic Lights (Close / Minimize / Zoom) + Window Drag Bar
            Item {
              Layout.fillWidth: true
              Layout.preferredHeight: 40

              MouseArea {
                anchors.fill: parent
                onPressed: window.startSystemMove()
                onDoubleClicked: root.toggleZoomWindow()
              }

              Row {
                id: lightsRow
                x: 14
                y: 14
                spacing: 8

                HoverHandler { id: lightsHover }
                readonly property color inactiveDot: TahoePalette.light
                  ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.18)

                // Red — Close
                Rectangle {
                  width: 12; height: 12; radius: 6
                  color: lightsHover.hovered || window.isWindowActive ? "#ff5f57" : lightsRow.inactiveDot
                  border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.22)
                  Text {
                    anchors.centerIn: parent; anchors.verticalCenterOffset: -0.5
                    visible: lightsHover.hovered
                    textFormat: Text.PlainText; text: "×"
                    font.family: TahoePalette.fontFamily; font.pixelSize: 10; font.weight: Font.Bold
                    color: "#4d0000"
                  }
                  MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.hide()
                  }
                }

                // Yellow — Minimize
                Rectangle {
                  width: 12; height: 12; radius: 6
                  color: lightsHover.hovered || window.isWindowActive ? "#febc2e" : lightsRow.inactiveDot
                  border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.22)
                  Text {
                    anchors.centerIn: parent; anchors.verticalCenterOffset: -0.5
                    visible: lightsHover.hovered
                    textFormat: Text.PlainText; text: "−"
                    font.family: TahoePalette.fontFamily; font.pixelSize: 10; font.weight: Font.Bold
                    color: "#6b4200"
                  }
                  MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.minimizeWindow()
                  }
                }

                // Green — Zoom / Maximize
                Rectangle {
                  width: 12; height: 12; radius: 6
                  color: lightsHover.hovered || window.isWindowActive ? "#28c840" : lightsRow.inactiveDot
                  border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.22)
                  Text {
                    anchors.centerIn: parent; anchors.verticalCenterOffset: -0.5
                    visible: lightsHover.hovered
                    textFormat: Text.PlainText; text: "+"
                    font.family: TahoePalette.fontFamily; font.pixelSize: 10; font.weight: Font.Bold
                    color: "#004d10"
                  }
                  MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleZoomWindow()
                  }
                }
              }
            }

            // 2. Rounded macOS Tahoe Search Pill
            Item {
              Layout.fillWidth: true
              Layout.preferredHeight: 42

              Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                height: 30
                radius: 15
                color: searchInput.activeFocus ? TahoePalette.searchFocusFill : TahoePalette.searchFill
                border.width: 1
                border.color: searchInput.activeFocus
                  ? TahoePalette.tint(TahoePalette.macBlue, 0.55) : TahoePalette.searchBorder

                Text {
                  id: searchIcon
                  anchors.left: parent.left
                  anchors.leftMargin: 10
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: "󰍉"
                  color: TahoePalette.muted
                  font.family: TahoePalette.iconFontFamily
                  font.pixelSize: 13
                }

                TextInput {
                  id: searchInput
                  anchors.left: searchIcon.right
                  anchors.leftMargin: 6
                  anchors.right: clearBtn.visible ? clearBtn.left : parent.right
                  anchors.rightMargin: 8
                  anchors.verticalCenter: parent.verticalCenter
                  color: TahoePalette.foreground
                  selectionColor: TahoePalette.tint(TahoePalette.macBlue, 0.45)
                  selectedTextColor: "#ffffff"
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 13
                  clip: true
                  onTextChanged: root.searchText = text

                  Text {
                    visible: searchInput.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: root.activeNav === "packages" ? "Search Packages" : "Search"
                    color: TahoePalette.muted
                    font.family: TahoePalette.fontFamily
                    font.pixelSize: 13
                  }
                }

                Rectangle {
                  id: clearBtn
                  visible: searchInput.text !== ""
                  anchors.right: parent.right
                  anchors.rightMargin: 7
                  anchors.verticalCenter: parent.verticalCenter
                  width: 16; height: 16; radius: 8
                  color: TahoePalette.shade(0.20)
                  Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -0.5
                    textFormat: Text.PlainText
                    text: "×"
                    color: TahoePalette.foreground
                    font.pixelSize: 11
                    font.weight: Font.Bold
                  }
                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setSearch("")
                  }
                }
              }
            }

            // 3. Sidebar Navigation List (8 items matching tahoe-app-store.jpg)
            Column {
              Layout.fillWidth: true
              Layout.topMargin: 6
              Layout.leftMargin: 10
              Layout.rightMargin: 10
              spacing: 2

              Repeater {
                model: root.navItems

                Rectangle {
                  required property var modelData
                  readonly property bool active: root.activeNav === modelData.id && root.subView === null
                  readonly property bool isUpdates: modelData.id === "updates"

                  width: parent.width
                  height: 32
                  radius: 8
                  color: active ? TahoePalette.sidebarActivePill
                    : (navMouse.containsMouse ? TahoePalette.sidebarHoverPill : "transparent")
                  border.width: active ? 1 : 0
                  border.color: TahoePalette.sidebarActiveBorder
                  Behavior on color { ColorAnimation { duration: Style.duration(100) } }

                  Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.right: updBadge.visible ? updBadge.left : parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Text {
                      anchors.verticalCenter: parent.verticalCenter
                      width: 18
                      horizontalAlignment: Text.AlignHCenter
                      textFormat: Text.PlainText
                      text: modelData.icon
                      color: active ? TahoePalette.macBlue : TahoePalette.foreground
                      opacity: active ? 1.0 : 0.85
                      font.family: TahoePalette.iconFontFamily
                      font.pixelSize: 15
                      renderType: Text.NativeRendering
                    }

                    Text {
                      anchors.verticalCenter: parent.verticalCenter
                      textFormat: Text.PlainText
                      text: modelData.label
                      color: active ? TahoePalette.macBlue : TahoePalette.foreground
                      font.family: TahoePalette.fontFamily
                      font.pixelSize: 14
                      font.weight: active ? Font.DemiBold : Font.Medium
                      elide: Text.ElideRight
                      renderType: Text.NativeRendering
                    }
                  }

                  // Updates count badge (matches Reference Image 1's "5" badge!)
                  Rectangle {
                    id: updBadge
                    visible: isUpdates && root.totalUpdateCount > 0
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 18
                    width: Math.max(18, updBadgeTxt.implicitWidth + 10)
                    radius: 9
                    color: active ? TahoePalette.macBlue : TahoePalette.shade(0.18)

                    Text {
                      id: updBadgeTxt
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: String(root.totalUpdateCount)
                      color: active ? "#ffffff" : TahoePalette.foreground
                      font.family: TahoePalette.fontFamily
                      font.pixelSize: 11
                      font.weight: Font.Bold
                    }
                  }

                  MouseArea {
                    id: navMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.activeNav = modelData.id
                      root.subView = null
                      if (modelData.id === "packages") pkgStore.loadFeatured(false)
                      if (modelData.id === "updates") {
                        store.checkUpdates()
                        pkgStore.checkUpdates(false)
                      }
                    }
                  }
                }
              }
            }

            // Flexible spacer pushing user profile to bottom
            Item { Layout.fillHeight: true; Layout.fillWidth: true }

            // 4. Bottom User Profile Row (exact match to "LD Lewis Doyle" in tahoe-app-store.jpg)
            Item {
              Layout.fillWidth: true
              Layout.preferredHeight: 54

              Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                height: 40
                radius: 10
                readonly property bool active: root.activeNav === "account" && root.subView === null
                color: active ? TahoePalette.sidebarActivePill
                  : (profileMouse.containsMouse ? TahoePalette.sidebarHoverPill : "transparent")

                Row {
                  anchors.left: parent.left
                  anchors.leftMargin: 6
                  anchors.right: parent.right
                  anchors.rightMargin: 8
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: 10

                  Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30; height: 30; radius: 15
                    color: TahoePalette.light ? "#d2d4dc" : "#4a4d54"
                    border.width: 1
                    border.color: TahoePalette.shade(0.10)

                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: root.userInitials
                      color: TahoePalette.foreground
                      font.family: TahoePalette.fontFamily
                      font.pixelSize: 12
                      font.weight: Font.Bold
                    }
                  }

                  Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 42
                    spacing: 0

                    Text {
                      width: parent.width
                      textFormat: Text.PlainText
                      text: root.userDisplayName
                      color: root.activeNav === "account" && root.subView === null
                        ? TahoePalette.macBlue : TahoePalette.foreground
                      font.family: TahoePalette.fontFamily
                      font.pixelSize: 13
                      font.weight: Font.DemiBold
                      elide: Text.ElideRight
                      renderType: Text.NativeRendering
                    }

                    Text {
                      visible: store.installedTotal > 0
                      width: parent.width
                      textFormat: Text.PlainText
                      text: store.installedTotal + " Plugins"
                      color: TahoePalette.muted
                      font.family: TahoePalette.fontFamily
                      font.pixelSize: 10
                      elide: Text.ElideRight
                    }
                  }
                }

                MouseArea {
                  id: profileMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.activeNav = "account"
                    root.subView = null
                    root.refreshBarLayout()
                  }
                }
              }
            }
          }
        }

        // ================== RIGHT CONTENT STAGE ==================
        Item {
          id: contentStage
          anchors.left: sidebarCard.right
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.bottom: parent.bottom

          // Invisible top drag strip so dragging the top edge of the window works like macOS
          MouseArea {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 22
            z: 50
            onPressed: window.startSystemMove()
            onDoubleClicked: root.toggleZoomWindow()
          }

          // 1. Discover View
          DiscoverView {
            anchors.fill: parent
            visible: root.subView === null && !root.showingPluginSearch && root.activeNav === "discover"
            store: store
            catalog: store.catalog
            installedRows: store.rows
            previewsEnabled: store.previewsSupported
            catalogLoading: store.catalogLoading
            catalogError: store.catalogError
            onOpenPluginDetails: function(entry) { root.openPluginDetail(entry, null) }
            onInstallPlugin: function(entry) { store.askInstall(entry) }
            onOpenPackagesRequested: { root.activeNav = "packages"; pkgStore.loadFeatured(false) }
            onOpenCategoriesRequested: { root.activeNav = "categories" }
            onOpenSeeAll: function(title, sortMode, filterMode) {
              root.openCollection(title, [], sortMode, filterMode === "verified")
            }
            onPreviewUndecodable: store.previewsSupported = false
          }

          // 2. Packages View (Separate Arch/Omarchy/AUR Area!)
          PackagesView {
            anchors.fill: parent
            visible: root.subView === null && root.activeNav === "packages"
            pkgStore: pkgStore
            globalSearchQuery: root.searchQuery
            onOpenPackageDetails: function(pkg) { root.openPackageDetail(pkg) }
          }

          // 3. Plugin Category Feed (Appearance / Productivity / Widgets / Develop / Search / Collection)
          CategoryFeedView {
            anchors.fill: parent
            visible: root.showingPluginSearch
              || (root.subView !== null && root.subView.kind === "collection")
              || (root.subView === null && (root.activeNav === "appearance"
                  || root.activeNav === "productivity"
                  || root.activeNav === "widgets"
                  || root.activeNav === "develop"))
            store: store
            catalog: store.catalog
            installedRows: store.rows
            previewsEnabled: store.previewsSupported
            showBackButton: root.subView !== null && root.subView.kind === "collection"
            heading: {
              if (root.showingPluginSearch) return "Search “" + root.searchQuery + "”"
              if (root.subView && root.subView.kind === "collection") return root.subView.title
              return root.headingForNav(root.activeNav)
            }
            subtitle: {
              if (root.showingPluginSearch) return "Showing matching Omarchy plugins · Switch to Packages in the sidebar to search Arch & AUR"
              if (root.subView && root.subView.kind === "collection") return ""
              return root.subtitleForNav(root.activeNav)
            }
            categoryNames: {
              if (root.showingPluginSearch) return []
              if (root.subView && root.subView.kind === "collection") return root.subView.categories
              return root.categoriesForNav(root.activeNav)
            }
            searchQuery: root.showingPluginSearch ? root.searchQuery : ""
            onBackRequested: root.subView = null
            onOpenPluginDetails: function(entry) { root.openPluginDetail(entry, null) }
            onInstallPlugin: function(entry) { store.askInstall(entry) }
            onPreviewUndecodable: store.previewsSupported = false
          }

          // 4. Categories Index View
          CategoriesIndexView {
            anchors.fill: parent
            visible: root.subView === null && !root.showingPluginSearch && root.activeNav === "categories"
            catalog: store.catalog
            installedPluginCount: store.installedTotal
            installedPackageCount: pkgStore.installedCount
            onOpenCategory: function(title, cats) {
              root.openCollection(title, cats, Model.CATALOG_SORT_HEARTS, false)
            }
            onOpenAllPlugins: root.openCollection("All Plugins", [], Model.CATALOG_SORT_HEARTS, false)
            onOpenPackages: { root.activeNav = "packages"; pkgStore.loadFeatured(false) }
            onOpenAccount: { root.activeNav = "account"; root.refreshBarLayout() }
          }

          // 5. Updates View (Plugins + Packages)
          UpdatesView {
            anchors.fill: parent
            visible: root.subView === null && !root.showingPluginSearch && root.activeNav === "updates"
            store: store
            pkgStore: pkgStore
            installedRows: store.rows
            catalog: store.catalog
            previewsEnabled: store.previewsSupported
            onOpenPluginDetails: function(row, catEntry) { root.openPluginDetail(catEntry, row) }
            onOpenPackageDetails: function(pkg) { root.openPackageDetail(pkg) }
            onPreviewUndecodable: store.previewsSupported = false
          }

          // 6. Account / Installed Plugins / Bar Layout / Settings View
          AccountView {
            id: accountView
            anchors.fill: parent
            visible: root.subView === null && root.activeNav === "account"
            store: store
            pkgStore: pkgStore
            installedRows: store.rows
            catalog: store.catalog
            barSnapshot: root.barSnapshot
            previewsEnabled: store.previewsSupported
            userDisplayName: root.userDisplayName
            userInitials: root.userInitials
            globalSearchQuery: root.searchQuery
            onOpenPluginDetails: function(row, catEntry) { root.openPluginDetail(catEntry, row) }
            onRequestBarMove: function(snap, fromSec, fromIdx, sec, gap) {
              store.startBarMove(snap, fromSec, fromIdx, sec, gap)
            }
            onUseCurrentBarLayout: {
              root.refreshBarLayout()
              store.reconcileBarMove(true)
            }
            onPreviewUndecodable: store.previewsSupported = false
          }

          // 7. Plugin Detail Page (Reference Image 1 layout)
          PluginDetailView {
            anchors.fill: parent
            visible: root.subView !== null && root.subView.kind === "pluginDetail"
            store: store
            catalogEntry: root.subView && root.subView.kind === "pluginDetail" ? root.subView.entry : null
            installedRow: root.subView && root.subView.kind === "pluginDetail" ? root.subView.row : null
            previewsEnabled: store.previewsSupported
            watched: {
              var entry = root.subView && root.subView.kind === "pluginDetail" ? root.subView.entry : null
              var list = store.watchedIds
              return !!(entry && Array.isArray(list) && list.indexOf(entry.id) !== -1)
            }
            onBackRequested: root.subView = null
            onOpenSettingsRequested: {
              root.subView = null
              root.activeNav = "account"
              accountView.subTab = "settings"
              store.refreshUpdateData()
            }
            onInstallRequested: function(entry) { store.askInstall(entry) }
            onUpdateRequested: function(row) { store.startUpdate(row) }
            onRemoveRequested: function(row) { store.askRemove(row) }
            onEnableRequested: function(row) { store.enableRow(row) }
            onDisableRequested: function(row) { store.disableRow(row) }
            onMoveRequested: function(row, sec) { store.moveRowToSection(row, sec) }
            onStarRequested: function(entry) { store.toggleStar(entry) }
            onWatchRequested: function(entry) { store.toggleWatching(entry) }
            onOpenExternalUrl: function(url) { root.openExternalUrl(url) }
            onOpenGithubCandidates: function(cands, fb) { root.openGithubCandidates(cands, fb) }
            onCopyTextRequested: function(txt, msg) { root.copyToClipboard(txt, msg) }
            onPreviewUndecodable: store.previewsSupported = false
          }

          // 8. Package Detail Page (Reference Image 1 layout)
          PackageDetailView {
            anchors.fill: parent
            visible: root.subView !== null && root.subView.kind === "packageDetail"
            pkgStore: pkgStore
            seedPkg: root.subView && root.subView.kind === "packageDetail" ? root.subView.pkg : null
            onBackRequested: root.subView = null
            onOpenExternalUrl: function(url) { root.openExternalUrl(url) }
            onCopyTextRequested: function(txt, msg) { root.copyToClipboard(txt, msg) }
          }
        }

        // ================== TAHOE CONFIRMATION DIALOG OVERLAY ==================
        Rectangle {
          visible: store.confirming
          anchors.fill: parent
          z: 100
          color: Qt.rgba(0, 0, 0, 0.48)

          MouseArea { anchors.fill: parent; onClicked: store.cancelPending() }

          Rectangle {
            anchors.centerIn: parent
            width: Math.min(440, parent.width - 64)
            height: confirmCol.implicitHeight + 44
            radius: 16
            color: TahoePalette.cardElevated
            border.width: 1
            border.color: TahoePalette.sidebarBorder

            MouseArea { anchors.fill: parent }

            Column {
              id: confirmCol
              x: 24; y: 22
              width: parent.width - 48
              spacing: 14

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: store.pendingKind === "install" ? "Install Plugin?"
                  : (store.pendingKind === "remove" ? "Remove Plugin?"
                  : (store.pendingKind === "bulk-update" ? "Update All Plugins?"
                  : "Confirm Action"))
                color: TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 17
                font.weight: Font.Bold
              }

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: store.confirmMessage
                color: TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 13
                lineHeight: 1.38
                wrapMode: Text.WordWrap
              }

              Item { width: 1; height: 2 }

              Row {
                anchors.right: parent.right
                spacing: 10

                GetPillButton {
                  label: "Cancel"
                  variant: "subtle"
                  pillHeight: 30
                  onClicked: store.cancelPending()
                }

                GetPillButton {
                  label: store.pendingKind === "remove" ? "Remove"
                    : (store.pendingKind === "install" ? "Install" : "Confirm")
                  variant: store.pendingKind === "remove" ? "danger" : "primary"
                  pillHeight: 30
                  onClicked: store.confirmPending()
                }
              }
            }
          }
        }

        // ================== TAHOE BAR PLACEMENT CHOICE OVERLAY ==================
        Rectangle {
          visible: store.placing
          anchors.fill: parent
          z: 100
          color: Qt.rgba(0, 0, 0, 0.48)

          MouseArea { anchors.fill: parent; onClicked: store.cancelPending() }

          Rectangle {
            anchors.centerIn: parent
            width: Math.min(420, parent.width - 64)
            height: placeCol.implicitHeight + 44
            radius: 16
            color: TahoePalette.cardElevated
            border.width: 1
            border.color: TahoePalette.sidebarBorder

            MouseArea { anchors.fill: parent }

            Column {
              id: placeCol
              x: 24; y: 22
              width: parent.width - 48
              spacing: 12

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: "Choose Bar Placement"
                color: TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 17
                font.weight: Font.Bold
              }

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: store.placementMessage
                color: TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 13
                wrapMode: Text.WordWrap
              }

              Column {
                width: parent.width
                spacing: 6

                Repeater {
                  model: store.placementChoices || []
                  Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 36
                    radius: 10
                    color: choiceMouse.containsMouse ? TahoePalette.macBlue : TahoePalette.pillBg
                    border.width: 1
                    border.color: TahoePalette.pillBorder

                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: String(modelData.label || modelData.value || "")
                      color: choiceMouse.containsMouse ? "#ffffff" : TahoePalette.foreground
                      font.family: TahoePalette.fontFamily
                      font.pixelSize: 13
                      font.weight: Font.Medium
                    }
                    MouseArea {
                      id: choiceMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: store.choosePlacement(modelData.value)
                    }
                  }
                }
              }

              GetPillButton {
                anchors.right: parent.right
                label: "Cancel"
                variant: "subtle"
                onClicked: store.cancelPending()
              }
            }
          }
        }

        // ================== FLOATING STATUS TOAST ==================
        Rectangle {
          id: toast
          z: 120
          anchors.horizontalCenter: contentStage.horizontalCenter
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 20
          height: 36
          width: Math.min(contentStage.width - 48, toastLbl.implicitWidth + 32)
          radius: 18
          color: isError ? "#c42b23" : (TahoePalette.light ? "#1d1d1f" : "#343740")
          border.width: 1
          border.color: Qt.rgba(1, 1, 1, 0.14)
          opacity: shownToast ? 1.0 : 0.0
          visible: opacity > 0.01

          property bool shownToast: false
          property bool isError: false
          property string message: ""

          Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }

          function show(msg, err) {
            message = String(msg || "")
            isError = err === true
            shownToast = true
            toastTimer.restart()
          }

          Timer {
            id: toastTimer
            interval: 3400
            onTriggered: toast.shownToast = false
          }

          Text {
            id: toastLbl
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: toast.message
            color: "#ffffff"
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
            elide: Text.ElideRight
          }
        }
      }
    }
  }
}
