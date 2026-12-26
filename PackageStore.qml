import QtQuick
import Quickshell
import Quickshell.Io

// Package management store for the macOS Tahoe App Store (separate from
// Omarchy plugins). Talks asynchronously to helpers/packages_helper.py
// (pacman, checkupdates, vercmp, AUR RPC v5) and helpers/package_action.sh
// (pacman / yay / omarchy update in a floating terminal).
Item {
  id: root

  readonly property string helperPy: decodeURIComponent(
    String(Qt.resolvedUrl("helpers/packages_helper.py")).replace(/^file:\/\//, ""))
  readonly property string actionSh: decodeURIComponent(
    String(Qt.resolvedUrl("helpers/package_action.sh")).replace(/^file:\/\//, ""))
  readonly property string doneFilePath: (Quickshell.env("XDG_CACHE_HOME")
    || (Quickshell.env("HOME") + "/.cache")) + "/omarchy/app-store-pkg-action.done"

  // ---- Featured & AUR popular ----
  property var shelves: []
  property var aurPopular: []
  property int installedCount: 0
  property bool featuredLoaded: false
  property bool featuredLoading: false
  property string featuredError: ""
  property string aurError: ""

  // ---- Search ----
  property string searchQuery: ""
  property string searchSource: "all" // "all" | "repo" | "aur"
  property var searchResults: []
  property int searchRepoCount: 0
  property int searchAurCount: 0
  property bool searching: false
  property string searchError: ""

  // ---- Installed ----
  property string installedFilter: "explicit" // "explicit" | "aur" | "bundled" | "all"
  property string installedQuery: ""
  property var installedPackages: []
  property var installedCounts: ({ all: 0, explicit: 0, aur: 0, bundled: 0 })
  property int installedTotal: 0
  property bool installedLoaded: false
  property bool installedLoading: false
  property string installedError: ""

  // ---- Updates ----
  property var repoUpdates: []
  property var aurUpdates: []
  property string omarchyVersion: ""
  property int updatesTotalCount: 0
  property bool updatesLoaded: false
  property bool updatesLoading: false
  property string repoUpdatesError: ""
  property string aurUpdatesError: ""
  property double updatesCheckedAt: 0

  // ---- Package Detail ----
  property var detailPackage: null
  property bool detailLoading: false
  property string detailError: ""

  signal noticePosted(string text, bool isError)

  function loadFeatured(force) {
    if (featuredLoading) return
    if (featuredLoaded && !force) return
    featuredLoading = true
    featuredError = ""
    featuredProc.command = ["python3", helperPy, "featured"]
    featuredProc.running = true
  }

  function runSearch(query, source) {
    var q = String(query || "").trim()
    var src = String(source || searchSource || "all")
    searchQuery = q
    searchSource = src
    if (q === "") {
      searchResults = []
      searchRepoCount = 0
      searchAurCount = 0
      searchError = ""
      searching = false
      return
    }
    searchDebounce.pendingQuery = q
    searchDebounce.pendingSource = src
    searchDebounce.restart()
  }

  Timer {
    id: searchDebounce
    interval: 220
    property string pendingQuery: ""
    property string pendingSource: "all"
    onTriggered: {
      if (searchProc.running) {
        searchProc.running = false
      }
      root.searching = true
      root.searchError = ""
      searchProc.command = ["python3", root.helperPy, "search", pendingQuery,
                            "--source", pendingSource, "--limit", "60"]
      searchProc.running = true
    }
  }

  function loadInstalled(filterMode, query) {
    if (filterMode !== undefined) installedFilter = String(filterMode)
    if (query !== undefined) installedQuery = String(query)
    if (installedProc.running) {
      installedRefreshOwed = true
      return
    }
    installedRefreshOwed = false
    installedLoading = true
    installedError = ""
    installedProc.command = ["python3", helperPy, "installed",
                             "--filter", installedFilter, "--query", installedQuery]
    installedProc.running = true
  }

  property bool installedRefreshOwed: false

  function checkUpdates(force) {
    if (updatesLoading) return
    if (updatesLoaded && !force) return
    updatesLoading = true
    repoUpdatesError = ""
    aurUpdatesError = ""
    var cmd = ["python3", helperPy, "updates"]
    if (force) cmd.push("--force")
    updatesProc.command = cmd
    updatesProc.running = true
  }

  function loadPackageInfo(name, sourceHint) {
    var pkgName = String(name || "").trim()
    if (pkgName === "") return
    if (detailProc.running) detailProc.running = false
    detailLoading = true
    detailError = ""
    detailProc.command = ["python3", helperPy, "info", pkgName,
                          "--source", String(sourceHint || "auto")]
    detailProc.running = true
  }

  function installPackage(pkg) {
    if (!pkg || !pkg.name) return
    var action = pkg.source === "aur" ? "install-aur" : "install-repo"
    noticePosted("Launching installer for " + pkg.name + "…", false)
    Quickshell.execDetached(["bash", actionSh, action, String(pkg.name)])
  }

  function updatePackage(pkg) {
    if (!pkg || !pkg.name) return
    noticePosted("Launching update for " + pkg.name + "…", false)
    Quickshell.execDetached(["bash", actionSh, "update-pkg", String(pkg.name)])
  }

  function removePackage(pkg) {
    if (!pkg || !pkg.name) return
    noticePosted("Launching removal confirmation for " + pkg.name + "…", false)
    Quickshell.execDetached(["bash", actionSh, "remove", String(pkg.name)])
  }

  function launchSystemUpdate() {
    noticePosted("Launching Omarchy System Update…", false)
    Quickshell.execDetached(["bash", actionSh, "update-system"])
  }

  function launchAurTui() {
    noticePosted("Opening AUR Package Picker…", false)
    Quickshell.execDetached(["bash", actionSh, "aur-tui"])
  }

  function launchPkgTui() {
    noticePosted("Opening Official Package Picker…", false)
    Quickshell.execDetached(["bash", actionSh, "pkg-tui"])
  }

  function refreshAllAfterAction() {
    featuredLoaded = false
    loadFeatured(true)
    if (installedLoaded) loadInstalled(installedFilter, installedQuery)
    if (searchQuery !== "") runSearch(searchQuery, searchSource)
    if (detailPackage && detailPackage.name) loadPackageInfo(detailPackage.name, detailPackage.source)
    checkUpdates(true)
  }

  // Watch the completion stamp written by package_action.sh so the Store
  // refreshes automatically the moment a terminal install/remove finishes.
  property string lastDoneStamp: ""
  FileView {
    id: doneWatcher
    path: root.doneFilePath
    watchChanges: true
    printErrors: false
    onFileChanged: {
      reload()
      var stamp = text().trim()
      if (stamp !== "" && stamp !== root.lastDoneStamp) {
        root.lastDoneStamp = stamp
        root.refreshAllAfterAction()
      }
    }
    Component.onCompleted: {
      var initial = text().trim()
      if (initial !== "") root.lastDoneStamp = initial
    }
  }

  Process {
    id: featuredProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.featuredLoading = false
        try {
          var data = JSON.parse(text)
          if (data && data.ok) {
            root.shelves = data.shelves || []
            root.aurPopular = data.aurPopular || []
            root.installedCount = Number(data.installedCount || 0)
            root.aurError = String(data.aurError || "")
            root.featuredLoaded = true
          } else {
            root.featuredError = data && data.error ? String(data.error) : "Could not load packages"
          }
        } catch (e) {
          root.featuredError = "Could not parse package catalog"
        }
      }
    }
    onRunningChanged: if (!running && root.featuredLoading) root.featuredLoading = false
  }

  Process {
    id: searchProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.searching = false
        try {
          var data = JSON.parse(text)
          if (data && data.ok) {
            root.searchResults = data.results || []
            root.searchRepoCount = Number(data.repoCount || 0)
            root.searchAurCount = Number(data.aurCount || 0)
            root.searchError = String(data.aurError || "")
          } else {
            root.searchError = data && data.error ? String(data.error) : "Package search failed"
          }
        } catch (e) {
          root.searchError = "Could not parse search results"
        }
      }
    }
    onRunningChanged: if (!running && root.searching) root.searching = false
  }

  Process {
    id: installedProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.installedLoading = false
        try {
          var data = JSON.parse(text)
          if (data && data.ok) {
            root.installedPackages = data.packages || []
            root.installedCounts = data.counts || { all: 0, explicit: 0, aur: 0, bundled: 0 }
            root.installedTotal = Number(data.total || 0)
            root.installedCount = Number(root.installedCounts.all || root.installedCount)
            root.installedLoaded = true
          } else {
            root.installedError = data && data.error ? String(data.error) : "Could not read installed packages"
          }
        } catch (e) {
          root.installedError = "Could not parse installed packages"
        }
        if (root.installedRefreshOwed) root.loadInstalled(root.installedFilter, root.installedQuery)
      }
    }
    onRunningChanged: if (!running && root.installedLoading) root.installedLoading = false
  }

  Process {
    id: updatesProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.updatesLoading = false
        try {
          var data = JSON.parse(text)
          if (data && data.ok) {
            root.repoUpdates = data.repoUpdates || []
            root.aurUpdates = data.aurUpdates || []
            root.omarchyVersion = String(data.omarchyVersion || "")
            root.updatesTotalCount = Number(data.totalCount || 0)
            root.repoUpdatesError = String(data.repoError || "")
            root.aurUpdatesError = String(data.aurError || "")
            root.updatesCheckedAt = Number(data.checkedAt || 0)
            root.updatesLoaded = true
          } else {
            root.repoUpdatesError = data && data.error ? String(data.error) : "Update check failed"
          }
        } catch (e) {
          root.repoUpdatesError = "Could not parse package updates"
        }
      }
    }
    onRunningChanged: if (!running && root.updatesLoading) root.updatesLoading = false
  }

  Process {
    id: detailProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.detailLoading = false
        try {
          var data = JSON.parse(text)
          if (data && data.ok && data.package) {
            root.detailPackage = data.package
          } else {
            root.detailError = data && data.error ? String(data.error) : "Package details unavailable"
          }
        } catch (e) {
          root.detailError = "Could not parse package details"
        }
      }
    }
    onRunningChanged: if (!running && root.detailLoading) root.detailLoading = false
  }
}
