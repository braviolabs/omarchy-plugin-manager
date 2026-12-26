import QtQuick
import qs.Commons
import "../Model.js" as Model

// Category / Collection / Search Results feed view for Appearance, Productivity,
// Widgets, Develop, "See All" collections, and global Plugin Search.
Item {
  id: root

  required property var store
  property string heading: "Plugins"
  property string subtitle: ""
  property var categoryNames: [] // empty = all categories
  property string searchQuery: ""
  property string sortMode: Model.CATALOG_SORT_HEARTS
  property bool verifiedOnly: false
  property bool showBackButton: false
  property var catalog: []
  property var installedRows: []
  property bool previewsEnabled: true

  signal backRequested()
  signal openPluginDetails(var entry)
  signal installPlugin(var entry)
  signal previewUndecodable()

  property int displayLimit: 60

  onCategoryNamesChanged: displayLimit = 60
  onSearchQueryChanged: displayLimit = 60
  onSortModeChanged: displayLimit = 60
  onVerifiedOnlyChanged: displayLimit = 60

  readonly property var filteredEntries: {
    var sorted = Model.sortCatalog(catalog || [], sortMode)
    var q = String(searchQuery || "").trim().toLowerCase()
    var cats = categoryNames || []
    var out = []
    for (var i = 0; i < sorted.length; i++) {
      var e = sorted[i]
      if (verifiedOnly && e.verified !== true) continue
      if (cats.length > 0 && cats.indexOf(e.category) === -1) continue
      if (q !== "") {
        var hay = (String(e.name || "") + " " + String(e.description || "")
          + " " + String(e.author || "") + " " + String(e.category || "")
          + " " + String(e.id || "")).toLowerCase()
        if (hay.indexOf(q) === -1) continue
      }
      out.push(e)
    }
    return out
  }

  readonly property var visibleEntries: filteredEntries.slice(0, displayLimit)

  readonly property var sortChoices: [
    { id: Model.CATALOG_SORT_HEARTS, label: "Most Loved" },
    { id: Model.CATALOG_SORT_STARS, label: "Top Starred" },
    { id: Model.CATALOG_SORT_RECENTLY_ADDED, label: "Newest" },
    { id: Model.CATALOG_SORT_NAME, label: "A–Z" }
  ]

  function rowActionLabel(entry) {
    if (!entry) return "GET"
    if (entry.installed) {
      var row = Model.findRow(installedRows || [], entry.id)
      if (row && row.behind && row.pinnedEligible) return "UPDATE"
      return "INSTALLED"
    }
    return entry.installable ? "GET" : "VIEW"
  }

  function rowActionVariant(entry) {
    if (!entry) return "shelf"
    if (entry.installed) {
      var row = Model.findRow(installedRows || [], entry.id)
      if (row && row.behind && row.pinnedEligible) return "shelf"
      return "subtle"
    }
    return entry.installable ? "shelf" : "subtle"
  }

  function triggerRowAction(entry) {
    if (!entry) return
    if (entry.installed) {
      var row = Model.findRow(installedRows || [], entry.id)
      if (row && row.behind && row.pinnedEligible) {
        store.startUpdate(row)
        return
      }
      openPluginDetails(entry)
      return
    }
    if (entry.installable) installPlugin(entry)
    else openPluginDetails(entry)
  }

  Flickable {
    id: scroll
    anchors.fill: parent
    contentWidth: width
    contentHeight: contentCol.implicitHeight + 36
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: contentCol
      x: 28
      y: 22
      width: scroll.width - 56
      spacing: 16

      // Back button when drilled into a "See All" or specific category
      Item {
        visible: root.showBackButton
        width: parent.width
        height: 28

        Row {
          spacing: 6
          anchors.verticalCenter: parent.verticalCenter

          Text {
            textFormat: Text.PlainText
            text: "‹"
            color: backMouse.containsMouse ? TahoePalette.macBlueHover : TahoePalette.macBlue
            font.family: TahoePalette.fontFamily
            font.pixelSize: 22
            font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
          }
          Text {
            textFormat: Text.PlainText
            text: "Back"
            color: backMouse.containsMouse ? TahoePalette.macBlueHover : TahoePalette.macBlue
            font.family: TahoePalette.fontFamily
            font.pixelSize: 14
            font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        MouseArea {
          id: backMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.backRequested()
        }
      }

      // Page Header
      Column {
        width: parent.width
        spacing: 4

        Item {
          width: parent.width
          height: 38

          Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.heading
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 29
            font.weight: Font.Bold
            renderType: Text.NativeRendering
          }

          Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.filteredEntries.length + " plugins"
            color: TahoePalette.muted
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
            renderType: Text.NativeRendering
          }
        }

        Text {
          visible: root.subtitle !== ""
          width: parent.width
          textFormat: Text.PlainText
          text: root.subtitle
          color: TahoePalette.secondary
          font.family: TahoePalette.fontFamily
          font.pixelSize: 13
          renderType: Text.NativeRendering
        }
      }

      // Filter & Sort Liquid Glass Pill Bar
      Flow {
        width: parent.width
        spacing: 8

        Repeater {
          model: root.sortChoices
          Rectangle {
            required property var modelData
            readonly property bool active: root.sortMode === modelData.id
            height: 28
            width: sortLbl.implicitWidth + 22
            radius: 14
            color: active ? TahoePalette.macBlue
              : (sortMouse.containsMouse ? TahoePalette.pillHover : TahoePalette.pillBg)
            border.width: active ? 0 : 1
            border.color: TahoePalette.pillBorder
            Behavior on color { ColorAnimation { duration: Style.duration(110) } }

            Text {
              id: sortLbl
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: modelData.label
              color: active ? "#ffffff" : TahoePalette.foreground
              font.family: TahoePalette.fontFamily
              font.pixelSize: 12
              font.weight: active ? Font.DemiBold : Font.Medium
              renderType: Text.NativeRendering
            }
            MouseArea {
              id: sortMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.sortMode = modelData.id
            }
          }
        }

        // Verified Only pill toggle
        Rectangle {
          height: 28
          width: verLbl.implicitWidth + 24
          radius: 14
          color: root.verifiedOnly ? TahoePalette.tint(TahoePalette.green, 0.22)
            : (verMouse.containsMouse ? TahoePalette.pillHover : TahoePalette.pillBg)
          border.width: 1
          border.color: root.verifiedOnly ? TahoePalette.tint(TahoePalette.green, 0.45) : TahoePalette.pillBorder

          Text {
            id: verLbl
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: root.verifiedOnly ? "✓ Verified Only" : "Verified Only"
            color: root.verifiedOnly ? TahoePalette.green : TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
            font.weight: Font.Medium
            renderType: Text.NativeRendering
          }
          MouseArea {
            id: verMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.verifiedOnly = !root.verifiedOnly
          }
        }
      }

      // Featured Spotlight Strip (top 2 plugins with large preview banners when not searching)
      Row {
        visible: root.searchQuery === "" && root.visibleEntries.length >= 2
        width: parent.width
        spacing: 16

        Repeater {
          model: root.visibleEntries.slice(0, 2)

          Rectangle {
            required property var modelData
            width: Math.floor((parent.width - 16) / 2)
            height: 158
            radius: TahoePalette.cardRadius
            color: featMouse.containsMouse ? TahoePalette.cardHover : TahoePalette.cardBackground
            border.width: 1
            border.color: TahoePalette.cardBorder
            clip: true
            Behavior on color { ColorAnimation { duration: Style.duration(120) } }

            Row {
              anchors.fill: parent
              anchors.margins: 18
              spacing: 16

              Column {
                width: parent.width - 116
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                  textFormat: Text.PlainText
                  text: (modelData.verified ? "VERIFIED · " : "") + String(modelData.category || "PLUGIN").toUpperCase()
                  color: TahoePalette.macBlue
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 10
                  font.weight: Font.Bold
                  font.letterSpacing: 0.6
                  renderType: Text.NativeRendering
                }

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: String(modelData.name || "")
                  color: TahoePalette.foreground
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 18
                  font.weight: Font.Bold
                  elide: Text.ElideRight
                  renderType: Text.NativeRendering
                }

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: String(modelData.description || "")
                  color: TahoePalette.secondary
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 12
                  maximumLineCount: 2
                  wrapMode: Text.WordWrap
                  elide: Text.ElideRight
                  renderType: Text.NativeRendering
                }

                Item { width: 1; height: 4 }

                GetPillButton {
                  label: root.rowActionLabel(modelData)
                  variant: root.rowActionVariant(modelData) === "shelf" ? "primary" : "subtle"
                  busy: root.store.busy && root.store.busyRowId === modelData.id
                  onClicked: root.triggerRowAction(modelData)
                }
              }

              AppStoreIcon {
                anchors.verticalCenter: parent.verticalCenter
                iconSize: 96
                imageSource: root.previewsEnabled && modelData.thumbnail ? String(modelData.thumbnail) : ""
                fallbackSources: Model.previewCandidates(modelData, root.previewsEnabled)
                initials: String(modelData.initials || "PL")
                accentColor: Model.accentColor(modelData.accent)
                previewsEnabled: root.previewsEnabled
                showShadow: true
                onPreviewUndecodable: root.previewUndecodable()
              }
            }

            MouseArea {
              id: featMouse
              anchors.fill: parent
              z: -1
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openPluginDetails(modelData)
            }
          }
        }
      }

      Rectangle {
        width: parent.width
        height: 1
        color: TahoePalette.hairline
      }

      // Empty state
      Rectangle {
        visible: root.visibleEntries.length === 0
        width: parent.width
        height: 140
        radius: TahoePalette.cardRadius
        color: TahoePalette.cardBackground
        border.width: 1
        border.color: TahoePalette.cardBorder

        Column {
          anchors.centerIn: parent
          spacing: 6
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: "No matching plugins found"
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 15
            font.weight: Font.DemiBold
          }
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: "Try another search term or turn off Verified Only."
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
          }
        }
      }

      // Main 2/3-column macOS App Store plugin list grid
      Grid {
        id: feedGrid
        visible: root.visibleEntries.length > 0
        width: parent.width
        columns: width >= 720 ? 3 : (width >= 460 ? 2 : 1)
        columnSpacing: 22
        rowSpacing: 0

        Repeater {
          model: root.visibleEntries

          AppStoreRowCard {
            required property var modelData
            required property int index
            width: Math.floor((feedGrid.width - (feedGrid.columns - 1) * feedGrid.columnSpacing) / feedGrid.columns)
            title: String(modelData.name || "")
            subtitle: String(modelData.description || modelData.category || "")
            badgeText: modelData.verified ? "✓" : ""
            badgeColor: TahoePalette.macBlue
            imageSource: root.previewsEnabled && modelData.thumbnail ? String(modelData.thumbnail) : ""
            fallbackSources: Model.previewCandidates(modelData, root.previewsEnabled)
            initials: String(modelData.initials || "PL")
            accentColor: Model.accentColor(modelData.accent)
            previewsEnabled: root.previewsEnabled
            actionLabel: root.rowActionLabel(modelData)
            actionVariant: root.rowActionVariant(modelData)
            actionBusy: root.store.busy && root.store.busyRowId === modelData.id
            subActionCaption: modelData.marketplaceHearts > 0 ? ("♥ " + modelData.marketplaceHearts)
              : (modelData.stars > 0 ? ("★ " + modelData.stars) : "")
            showDivider: index < root.visibleEntries.length - feedGrid.columns
            onOpened: root.openPluginDetails(modelData)
            onActionTriggered: root.triggerRowAction(modelData)
            onPreviewUndecodable: root.previewUndecodable()
          }
        }
      }

      // Load More pill
      Item {
        visible: root.filteredEntries.length > root.displayLimit
        width: parent.width
        height: 44

        GetPillButton {
          anchors.centerIn: parent
          label: "SHOW MORE (" + (root.filteredEntries.length - root.displayLimit) + " MORE)"
          variant: "subtle"
          minWidth: 180
          onClicked: root.displayLimit += 60
        }
      }
    }
  }

  OverlayScrollBar { target: scroll }
}
