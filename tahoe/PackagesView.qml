import QtQuick
import qs.Commons

// Dedicated "Packages" area in the macOS Tahoe App Store (separate from Omarchy
// plugins). Powered by pacman (Arch & Omarchy repos) + yay / AUR RPC v5.
Item {
  id: root

  required property var pkgStore
  property string globalSearchQuery: ""

  signal openPackageDetails(var pkg)

  // Sub-tab inside Packages: "discover" | "aur" | "installed" | "updates"
  property string subTab: "discover"
  property string searchSourceFilter: "all" // "all" | "repo" | "aur"

  readonly property bool isSearching: String(globalSearchQuery || "").trim() !== ""

  onGlobalSearchQueryChanged: {
    if (subTab === "installed") {
      pkgStore.loadInstalled(pkgStore.installedFilter, globalSearchQuery)
    } else if (isSearching) {
      pkgStore.runSearch(globalSearchQuery, searchSourceFilter)
    }
  }

  onSubTabChanged: {
    if (subTab === "installed" && !pkgStore.installedLoaded) {
      pkgStore.loadInstalled("explicit", globalSearchQuery)
    } else if (subTab === "updates" && !pkgStore.updatesLoaded) {
      pkgStore.checkUpdates(false)
    }
  }

  readonly property var subTabs: [
    { id: "discover", label: "Featured" },
    { id: "aur", label: "AUR" },
    { id: "installed", label: "Installed" },
    { id: "updates", label: "Updates" }
  ]

  function pkgActionLabel(pkg) {
    if (!pkg) return "GET"
    if (pkg.installed) return "INSTALLED"
    return "GET"
  }

  function pkgActionVariant(pkg) {
    if (!pkg) return "shelf"
    return pkg.installed ? "subtle" : "shelf"
  }

  function triggerPkgAction(pkg) {
    if (!pkg) return
    if (pkg.installed) {
      root.openPackageDetails(pkg)
      return
    }
    pkgStore.installPackage(pkg)
  }

  Flickable {
    id: scroll
    anchors.fill: parent
    contentWidth: width
    contentHeight: col.implicitHeight + 36
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: col
      x: 28
      y: 22
      width: scroll.width - 56
      spacing: 20

      // ---- Header: "Packages" + Sub-tab pill bar + AUR TUI launcher ----
      Item {
        width: parent.width
        height: 40

        Text {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "Packages"
          color: TahoePalette.foreground
          font.family: TahoePalette.fontFamily
          font.pixelSize: 30
          font.weight: Font.Bold
          renderType: Text.NativeRendering
        }

        Row {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          GetPillButton {
            label: "AUR TUI"
            iconGlyph: "󰆍"
            variant: "subtle"
            pillHeight: 28
            onClicked: root.pkgStore.launchAurTui()
          }

          GetPillButton {
            label: "REFRESH"
            iconGlyph: "󰑐"
            variant: "subtle"
            pillHeight: 28
            busy: root.pkgStore.featuredLoading || root.pkgStore.installedLoading || root.pkgStore.updatesLoading
            onClicked: {
              if (root.subTab === "installed") root.pkgStore.loadInstalled(root.pkgStore.installedFilter, root.globalSearchQuery)
              else if (root.subTab === "updates") root.pkgStore.checkUpdates(true)
              else root.pkgStore.loadFeatured(true)
            }
          }
        }
      }

      // ---- Segmented Liquid Glass Sub-Tab Switcher ----
      Item {
        width: parent.width
        height: 34

        Rectangle {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          height: 32
          width: segRow.implicitWidth + 8
          radius: 16
          color: TahoePalette.pillBg
          border.width: 1
          border.color: TahoePalette.pillBorder

          Row {
            id: segRow
            anchors.centerIn: parent
            spacing: 4

            Repeater {
              model: root.subTabs
              Rectangle {
                required property var modelData
                readonly property bool active: root.subTab === modelData.id
                height: 24
                width: segLbl.implicitWidth + (updDot.visible ? 36 : 26)
                radius: 12
                color: active ? TahoePalette.macBlue
                  : (segArea.containsMouse ? TahoePalette.pillHover : "transparent")
                Behavior on color { ColorAnimation { duration: Style.duration(110) } }

                Row {
                  anchors.centerIn: parent
                  spacing: 5
                  Text {
                    id: segLbl
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: modelData.label
                    color: active ? "#ffffff" : TahoePalette.foreground
                    font.family: TahoePalette.fontFamily
                    font.pixelSize: 12
                    font.weight: active ? Font.DemiBold : Font.Medium
                  }
                  Rectangle {
                    id: updDot
                    visible: modelData.id === "updates" && root.pkgStore.updatesTotalCount > 0
                    anchors.verticalCenter: parent.verticalCenter
                    height: 16
                    width: Math.max(16, updCountLbl.implicitWidth + 8)
                    radius: 8
                    color: active ? Qt.rgba(1, 1, 1, 0.28) : TahoePalette.red
                    Text {
                      id: updCountLbl
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: String(root.pkgStore.updatesTotalCount)
                      color: "#ffffff"
                      font.family: TahoePalette.fontFamily
                      font.pixelSize: 10
                      font.weight: Font.Bold
                    }
                  }
                }

                MouseArea {
                  id: segArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.subTab = modelData.id
                }
              }
            }
          }
        }

        // Source filter pills when searching
        Row {
          visible: root.isSearching && root.subTab !== "installed"
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 6

          Repeater {
            model: [
              { id: "all", label: "All Sources" },
              { id: "repo", label: "Official Repos" },
              { id: "aur", label: "AUR" }
            ]
            Rectangle {
              required property var modelData
              readonly property bool active: root.searchSourceFilter === modelData.id
              height: 26
              width: sfLbl.implicitWidth + 18
              radius: 13
              color: active ? TahoePalette.tint(TahoePalette.macBlue, 0.22) : TahoePalette.pillBg
              border.width: 1
              border.color: active ? TahoePalette.tint(TahoePalette.macBlue, 0.45) : TahoePalette.pillBorder
              Text {
                id: sfLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: modelData.label
                color: active ? TahoePalette.macBlue : TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.searchSourceFilter = modelData.id
                  root.pkgStore.runSearch(root.globalSearchQuery, modelData.id)
                }
              }
            }
          }
        }
      }

      // ================== SEARCH RESULTS OVERLAY (when typing in sidebar Search) ==================
      Column {
        visible: root.isSearching && root.subTab !== "installed"
        width: parent.width
        spacing: 12

        Item {
          width: parent.width
          height: 26
          Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.pkgStore.searching
              ? ("Searching Arch & AUR for “" + root.globalSearchQuery + "”…")
              : ("Results for “" + root.globalSearchQuery + "” (" + root.pkgStore.searchResults.length + ")")
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 17
            font.weight: Font.Bold
          }
          Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: !root.pkgStore.searching
              ? (root.pkgStore.searchRepoCount + " repo · " + root.pkgStore.searchAurCount + " AUR") : ""
            color: TahoePalette.muted
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
          }
        }

        Rectangle {
          visible: !root.pkgStore.searching && root.pkgStore.searchResults.length === 0
          width: parent.width
          height: 110
          radius: TahoePalette.cardRadius
          color: TahoePalette.cardBackground
          border.width: 1
          border.color: TahoePalette.cardBorder
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "No Arch or AUR packages matched “" + root.globalSearchQuery + "”."
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 14
          }
        }

        Grid {
          id: searchGrid
          visible: root.pkgStore.searchResults.length > 0
          width: parent.width
          columns: width >= 720 ? 3 : (width >= 460 ? 2 : 1)
          columnSpacing: 22
          rowSpacing: 0

          Repeater {
            model: root.pkgStore.searchResults
            AppStoreRowCard {
              required property var modelData
              required property int index
              width: Math.floor((searchGrid.width - (searchGrid.columns - 1) * searchGrid.columnSpacing) / searchGrid.columns)
              title: String(modelData.name || "")
              subtitle: String(modelData.description || "")
              badgeText: modelData.source === "aur" ? "AUR" : String(modelData.repo || "repo").toUpperCase()
              badgeColor: modelData.source === "aur" ? TahoePalette.orange : TahoePalette.macBlue
              initials: String(modelData.initials || "PK")
              accentColor: modelData.accent || TahoePalette.macBlue
              previewsEnabled: false
              actionLabel: root.pkgActionLabel(modelData)
              actionVariant: root.pkgActionVariant(modelData)
              subActionCaption: modelData.source === "aur" && modelData.votes > 0
                ? ("▲ " + modelData.votes) : String(modelData.version || "")
              showDivider: index < root.pkgStore.searchResults.length - searchGrid.columns
              onOpened: root.openPackageDetails(modelData)
              onActionTriggered: root.triggerPkgAction(modelData)
            }
          }
        }
      }

      // ================== SUB-TAB 1: FEATURED PACKAGES ==================
      Column {
        visible: !root.isSearching && root.subTab === "discover"
        width: parent.width
        spacing: 22

        // Packages & AUR Hero Banner
        Rectangle {
          width: parent.width
          height: 154
          radius: TahoePalette.cardRadius
          clip: true
          gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "#1d273b" }
            GradientStop { position: 0.55; color: "#223456" }
            GradientStop { position: 1.0; color: "#0e4ea3" }
          }
          border.width: 1
          border.color: Qt.rgba(1, 1, 1, 0.14)

          Column {
            anchors.left: parent.left
            anchors.leftMargin: 24
            anchors.right: heroPkgActions.left
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Text {
              textFormat: Text.PlainText
              text: "ARCH LINUX · OMARCHY · AUR"
              color: Qt.rgba(1, 1, 1, 0.70)
              font.family: TahoePalette.fontFamily
              font.pixelSize: 10
              font.weight: Font.Bold
              font.letterSpacing: 0.8
            }
            Text {
              textFormat: Text.PlainText
              text: "Install any Arch or AUR package"
              color: "#ffffff"
              font.family: TahoePalette.fontFamily
              font.pixelSize: 22
              font.weight: Font.Bold
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: "Use Search in the sidebar to query official repositories & the Arch User Repository via pacman and yay."
              color: Qt.rgba(1, 1, 1, 0.80)
              font.family: TahoePalette.fontFamily
              font.pixelSize: 12
              wrapMode: Text.WordWrap
            }
          }

          Column {
            id: heroPkgActions
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            GetPillButton {
              label: "BROWSE AUR"
              variant: "primary"
              minWidth: 132
              onClicked: root.subTab = "aur"
            }
            GetPillButton {
              label: "INSTALLED (" + root.pkgStore.installedCount + ")"
              variant: "subtle"
              minWidth: 132
              onClicked: root.subTab = "installed"
            }
          }
        }

        // Curated Official Package Shelves
        Repeater {
          model: root.pkgStore.shelves

          Column {
            id: pkgShelf
            required property var modelData
            width: parent.width
            spacing: 12

            Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }

            Column {
              width: parent.width
              spacing: 2
              Text {
                textFormat: Text.PlainText
                text: String(pkgShelf.modelData.title || "")
                color: TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 19
                font.weight: Font.Bold
              }
              Text {
                textFormat: Text.PlainText
                text: String(pkgShelf.modelData.subtitle || "")
                color: TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
              }
            }

            Grid {
              id: shelfPkgGrid
              width: parent.width
              columns: width >= 720 ? 3 : (width >= 460 ? 2 : 1)
              columnSpacing: 22
              rowSpacing: 0

              Repeater {
                model: pkgShelf.modelData.packages || []
                AppStoreRowCard {
                  required property var modelData
                  required property int index
                  width: Math.floor((shelfPkgGrid.width - (shelfPkgGrid.columns - 1) * shelfPkgGrid.columnSpacing) / shelfPkgGrid.columns)
                  title: String(modelData.name || "")
                  subtitle: String(modelData.description || "")
                  badgeText: String(modelData.repo || "extra").toUpperCase()
                  badgeColor: TahoePalette.macBlue
                  iconGlyph: String(modelData.icon || "")
                  initials: String(modelData.initials || "PK")
                  accentColor: modelData.accent || TahoePalette.macBlue
                  previewsEnabled: false
                  actionLabel: root.pkgActionLabel(modelData)
                  actionVariant: root.pkgActionVariant(modelData)
                  subActionCaption: String(modelData.category || "")
                  showDivider: index < (pkgShelf.modelData.packages || []).length - shelfPkgGrid.columns
                  onOpened: root.openPackageDetails(modelData)
                  onActionTriggered: root.triggerPkgAction(modelData)
                }
              }
            }
          }
        }

        // Popular on AUR Shelf right on Discover too
        Column {
          visible: root.pkgStore.aurPopular.length > 0
          width: parent.width
          spacing: 12

          Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }

          Item {
            width: parent.width
            height: 28
            Text {
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "Popular on AUR"
              color: TahoePalette.foreground
              font.family: TahoePalette.fontFamily
              font.pixelSize: 19
              font.weight: Font.Bold
            }
            Text {
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: "See All"
              color: TahoePalette.macBlue
              font.family: TahoePalette.fontFamily
              font.pixelSize: 14
              font.weight: Font.Medium
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.subTab = "aur"
              }
            }
          }

          Grid {
            id: aurPreviewGrid
            width: parent.width
            columns: width >= 720 ? 3 : (width >= 460 ? 2 : 1)
            columnSpacing: 22
            rowSpacing: 0

            Repeater {
              model: root.pkgStore.aurPopular.slice(0, 9)
              AppStoreRowCard {
                required property var modelData
                required property int index
                width: Math.floor((aurPreviewGrid.width - (aurPreviewGrid.columns - 1) * aurPreviewGrid.columnSpacing) / aurPreviewGrid.columns)
                title: String(modelData.name || "")
                subtitle: String(modelData.description || "")
                badgeText: "AUR"
                badgeColor: TahoePalette.orange
                initials: String(modelData.initials || "AU")
                accentColor: modelData.accent || TahoePalette.orange
                previewsEnabled: false
                actionLabel: root.pkgActionLabel(modelData)
                actionVariant: root.pkgActionVariant(modelData)
                subActionCaption: modelData.votes > 0 ? ("▲ " + modelData.votes) : ""
                showDivider: index < Math.min(9, root.pkgStore.aurPopular.length) - aurPreviewGrid.columns
                onOpened: root.openPackageDetails(modelData)
                onActionTriggered: root.triggerPkgAction(modelData)
              }
            }
          }
        }
      }

      // ================== SUB-TAB 2: AUR CATALOG ==================
      Column {
        visible: !root.isSearching && root.subTab === "aur"
        width: parent.width
        spacing: 14

        Row {
          width: parent.width
          spacing: 12
          Text {
            textFormat: Text.PlainText
            text: "Arch User Repository (powered by yay)"
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 13
          }
        }

        Rectangle {
          visible: root.pkgStore.aurError !== ""
          width: parent.width
          height: 54
          radius: TahoePalette.smallCardRadius
          color: TahoePalette.tint(TahoePalette.orange, 0.14)
          border.width: 1
          border.color: TahoePalette.tint(TahoePalette.orange, 0.32)
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "AUR check error: " + root.pkgStore.aurError
            color: TahoePalette.orange
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
          }
        }

        Grid {
          id: aurFullGrid
          width: parent.width
          columns: width >= 720 ? 3 : (width >= 460 ? 2 : 1)
          columnSpacing: 22
          rowSpacing: 0

          Repeater {
            model: root.pkgStore.aurPopular
            AppStoreRowCard {
              required property var modelData
              required property int index
              width: Math.floor((aurFullGrid.width - (aurFullGrid.columns - 1) * aurFullGrid.columnSpacing) / aurFullGrid.columns)
              title: String(modelData.name || "")
              subtitle: String(modelData.description || "")
              badgeText: "AUR"
              badgeColor: TahoePalette.orange
              initials: String(modelData.initials || "AU")
              accentColor: modelData.accent || TahoePalette.orange
              previewsEnabled: false
              actionLabel: root.pkgActionLabel(modelData)
              actionVariant: root.pkgActionVariant(modelData)
              subActionCaption: modelData.votes > 0 ? ("▲ " + modelData.votes + " · " + modelData.version) : String(modelData.version || "")
              showDivider: index < root.pkgStore.aurPopular.length - aurFullGrid.columns
              onOpened: root.openPackageDetails(modelData)
              onActionTriggered: root.triggerPkgAction(modelData)
            }
          }
        }
      }

      // ================== SUB-TAB 3: INSTALLED PACKAGES ==================
      Column {
        visible: root.subTab === "installed"
        width: parent.width
        spacing: 14

        // Filter pills (Explicit / AUR / Bundled / All)
        Flow {
          width: parent.width
          spacing: 8
          Repeater {
            model: [
              { id: "explicit", label: "Explicit (" + (root.pkgStore.installedCounts.explicit || 0) + ")" },
              { id: "aur", label: "AUR (" + (root.pkgStore.installedCounts.aur || 0) + ")" },
              { id: "bundled", label: "Bundled (" + (root.pkgStore.installedCounts.bundled || 0) + ")" },
              { id: "all", label: "All (" + (root.pkgStore.installedCounts.all || 0) + ")" }
            ]
            Rectangle {
              required property var modelData
              readonly property bool active: root.pkgStore.installedFilter === modelData.id
              height: 28
              width: instFilterLbl.implicitWidth + 22
              radius: 14
              color: active ? TahoePalette.macBlue
                : (instFilterArea.containsMouse ? TahoePalette.pillHover : TahoePalette.pillBg)
              border.width: active ? 0 : 1
              border.color: TahoePalette.pillBorder
              Text {
                id: instFilterLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: modelData.label
                color: active ? "#ffffff" : TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
                font.weight: active ? Font.DemiBold : Font.Medium
              }
              MouseArea {
                id: instFilterArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pkgStore.loadInstalled(modelData.id, root.globalSearchQuery)
              }
            }
          }
        }

        Text {
          visible: root.pkgStore.installedLoading
          textFormat: Text.PlainText
          text: "Reading installed packages from pacman…"
          color: TahoePalette.secondary
          font.family: TahoePalette.fontFamily
          font.pixelSize: 13
        }

        Column {
          visible: !root.pkgStore.installedLoading
          width: parent.width
          spacing: 0

          Repeater {
            model: root.pkgStore.installedPackages

            AppStoreRowCard {
              required property var modelData
              required property int index
              width: parent.width
              title: String(modelData.name || "")
              subtitle: String(modelData.version || "") + " · " + String(modelData.size || "")
                + (modelData.description ? (" — " + modelData.description) : "")
              badgeText: modelData.critical ? "CORE"
                : (modelData.source === "aur" ? "AUR"
                : (modelData.bundled ? "BUNDLED" : ""))
              badgeColor: modelData.critical ? TahoePalette.muted
                : (modelData.source === "aur" ? TahoePalette.orange : TahoePalette.macBlue)
              initials: String(modelData.initials || "PK")
              accentColor: modelData.accent || TahoePalette.macBlue
              previewsEnabled: false
              actionLabel: modelData.removable ? "REMOVE" : "PROTECTED"
              actionVariant: modelData.removable ? "danger" : "subtle"
              actionEnabled: modelData.removable === true
              showDivider: index < root.pkgStore.installedPackages.length - 1
              onOpened: root.openPackageDetails(modelData)
              onActionTriggered: {
                if (modelData.removable) root.pkgStore.removePackage(modelData)
              }
            }
          }
        }
      }

      // ================== SUB-TAB 4: PACKAGE UPDATES ==================
      Column {
        visible: !root.isSearching && root.subTab === "updates"
        width: parent.width
        spacing: 16

        Item {
          width: parent.width
          height: 36

          Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.pkgStore.updatesLoading
              ? "Checking Arch & AUR repositories…"
              : (root.pkgStore.updatesTotalCount > 0
                 ? (root.pkgStore.updatesTotalCount + " Package Updates Available")
                 : "All Packages Are Up to Date")
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 18
            font.weight: Font.Bold
          }

          GetPillButton {
            visible: root.pkgStore.updatesTotalCount > 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: "UPDATE SYSTEM"
            variant: "primary"
            onClicked: root.pkgStore.launchSystemUpdate()
          }
        }

        Column {
          visible: root.pkgStore.repoUpdates.length > 0
          width: parent.width
          spacing: 6

          Text {
            textFormat: Text.PlainText
            text: "OFFICIAL & OMARCHY REPOSITORIES (" + root.pkgStore.repoUpdates.length + ")"
            color: TahoePalette.muted
            font.family: TahoePalette.fontFamily
            font.pixelSize: 11
            font.weight: Font.Bold
            font.letterSpacing: 0.6
          }

          Repeater {
            model: root.pkgStore.repoUpdates
            AppStoreRowCard {
              required property var modelData
              required property int index
              width: parent.width
              title: String(modelData.name || "")
              subtitle: String(modelData.oldVersion || "") + " → " + String(modelData.newVersion || "")
              badgeText: "REPO"
              badgeColor: TahoePalette.macBlue
              initials: String(modelData.initials || "PK")
              accentColor: modelData.accent || TahoePalette.macBlue
              previewsEnabled: false
              actionLabel: "UPDATE"
              actionVariant: "shelf"
              showDivider: index < root.pkgStore.repoUpdates.length - 1
              onOpened: root.openPackageDetails(modelData)
              onActionTriggered: root.pkgStore.launchSystemUpdate()
            }
          }
        }

        Column {
          visible: root.pkgStore.aurUpdates.length > 0
          width: parent.width
          spacing: 6

          Text {
            textFormat: Text.PlainText
            text: "AUR UPDATES (" + root.pkgStore.aurUpdates.length + ")"
            color: TahoePalette.muted
            font.family: TahoePalette.fontFamily
            font.pixelSize: 11
            font.weight: Font.Bold
            font.letterSpacing: 0.6
          }

          Repeater {
            model: root.pkgStore.aurUpdates
            AppStoreRowCard {
              required property var modelData
              required property int index
              width: parent.width
              title: String(modelData.name || "")
              subtitle: String(modelData.oldVersion || "") + " → " + String(modelData.newVersion || "")
              badgeText: "AUR"
              badgeColor: TahoePalette.orange
              initials: String(modelData.initials || "AU")
              accentColor: modelData.accent || TahoePalette.orange
              previewsEnabled: false
              actionLabel: "UPDATE"
              actionVariant: "shelf"
              showDivider: index < root.pkgStore.aurUpdates.length - 1
              onOpened: root.openPackageDetails(modelData)
              onActionTriggered: root.pkgStore.updatePackage(modelData)
            }
          }
        }
      }
    }
  }

  OverlayScrollBar { target: scroll }
}
