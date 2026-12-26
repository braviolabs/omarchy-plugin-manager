import QtQuick
import qs.Commons
import "../Model.js" as Model
import ".." as Parent

// Account / Installed Plugins view — opened by clicking the user profile row at
// the bottom of the sidebar (just like the real macOS App Store). Gives full
// control over Installed Plugins (enable/disable, update, remove, filter),
// Bar Layout arrangement, and Store Preferences.
Item {
  id: root

  required property var store
  required property var pkgStore
  property var installedRows: []
  property var catalog: []
  property var barSnapshot: null
  property bool previewsEnabled: true
  property string userDisplayName: "User"
  property string userInitials: "U"
  property string globalSearchQuery: ""

  signal openPluginDetails(var row, var catalogEntry)
  signal requestBarMove(var snapshot, string fromSection, int fromIndex, string section, int gap)
  signal useCurrentBarLayout()
  signal previewUndecodable()

  property string subTab: "installed" // "installed" | "bar" | "settings"
  property string groupFilter: "installed" // "installed" | "built-in" | "all"

  readonly property var filteredInstalled: {
    var rows = Model.filterRows(installedRows || [], "all", "all", globalSearchQuery, groupFilter)
    return rows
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

      // ---- Account Header Card ----
      Row {
        width: parent.width
        spacing: 16

        Rectangle {
          width: 60; height: 60; radius: 30
          color: TahoePalette.light ? "#d8dae2" : "#3a3c42"
          border.width: 1
          border.color: TahoePalette.cardBorder

          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: root.userInitials
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 22
            font.weight: Font.Bold
          }
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 3
          Text {
            textFormat: Text.PlainText
            text: root.userDisplayName
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 24
            font.weight: Font.Bold
          }
          Text {
            textFormat: Text.PlainText
            text: root.store.installedTotal + " Installed Plugins · "
              + (root.pkgStore.installedCount > 0 ? root.pkgStore.installedCount + " Packages · " : "")
              + "Omarchy Shell"
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 13
          }
        }
      }

      // ---- Segmented Sub-Tab Control ----
      Rectangle {
        height: 32
        width: acctSegRow.implicitWidth + 8
        radius: 16
        color: TahoePalette.pillBg
        border.width: 1
        border.color: TahoePalette.pillBorder

        Row {
          id: acctSegRow
          anchors.centerIn: parent
          spacing: 4

          Repeater {
            model: [
              { id: "installed", label: "Installed Plugins" },
              { id: "bar", label: "Bar Layout" },
              { id: "settings", label: "Store Settings" }
            ]
            Rectangle {
              required property var modelData
              readonly property bool active: root.subTab === modelData.id
              height: 24
              width: aLbl.implicitWidth + 26
              radius: 12
              color: active ? TahoePalette.macBlue
                : (aMouse.containsMouse ? TahoePalette.pillHover : "transparent")

              Text {
                id: aLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: modelData.label
                color: active ? "#ffffff" : TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
                font.weight: active ? Font.DemiBold : Font.Medium
              }
              MouseArea {
                id: aMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  root.subTab = modelData.id
                  if (modelData.id === "settings") root.store.refreshUpdateData()
                }
              }
            }
          }
        }
      }

      Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }

      // ================== SUB-TAB 1: INSTALLED PLUGINS ==================
      Column {
        visible: root.subTab === "installed"
        width: parent.width
        spacing: 14

        Flow {
          width: parent.width
          spacing: 8

          Repeater {
            model: [
              { id: "installed", label: "Community Plugins" },
              { id: "built-in", label: "Built-in" },
              { id: "all", label: "All" }
            ]
            Rectangle {
              required property var modelData
              readonly property bool active: root.groupFilter === modelData.id
              height: 26
              width: gLbl.implicitWidth + 20
              radius: 13
              color: active ? TahoePalette.tint(TahoePalette.macBlue, 0.22) : TahoePalette.pillBg
              border.width: 1
              border.color: active ? TahoePalette.tint(TahoePalette.macBlue, 0.45) : TahoePalette.pillBorder
              Text {
                id: gLbl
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
                onClicked: root.groupFilter = modelData.id
              }
            }
          }
        }

        Column {
          width: parent.width
          spacing: 0

          Repeater {
            model: root.filteredInstalled

            Item {
              id: instItem
              required property var modelData
              required property int index
              readonly property var catEntry: Model.findRow(root.catalog || [], modelData.id)
              readonly property bool canToggle: Model.canEnable(modelData) || Model.canDisable(modelData)
              readonly property bool rowBusy: root.store.busy && root.store.busyRowId === modelData.id

              width: parent.width
              height: 70

              Rectangle {
                anchors.fill: parent
                anchors.leftMargin: -6
                anchors.rightMargin: -6
                radius: 10
                color: instHover.containsMouse ? TahoePalette.shade(0.05) : "transparent"
              }

              MouseArea {
                id: instHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openPluginDetails(modelData, instItem.catEntry)
              }

              AppStoreIcon {
                id: rIcon
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                iconSize: 48
                imageSource: root.previewsEnabled && instItem.catEntry && instItem.catEntry.thumbnail
                  ? String(instItem.catEntry.thumbnail) : ""
                fallbackSources: Model.installedPreviewCandidates(modelData, instItem.catEntry, root.previewsEnabled)
                initials: instItem.catEntry && instItem.catEntry.initials
                  ? String(instItem.catEntry.initials)
                  : String(modelData.name || "PL").slice(0, 2).toUpperCase()
                accentColor: instItem.catEntry && instItem.catEntry.accent
                  ? Model.accentColor(instItem.catEntry.accent) : TahoePalette.macBlue
                previewsEnabled: root.previewsEnabled
                onPreviewUndecodable: root.previewUndecodable()
              }

              Column {
                anchors.left: rIcon.right
                anchors.leftMargin: 12
                anchors.right: rControls.left
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Row {
                  width: parent.width
                  spacing: 6
                  Text {
                    textFormat: Text.PlainText
                    text: String(modelData.name || "")
                    width: Math.min(implicitWidth, parent.width - 120)
                    elide: Text.ElideRight
                    color: TahoePalette.foreground
                    font.family: TahoePalette.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Medium
                  }
                  Rectangle {
                    visible: String(modelData.barSection || "") !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    height: 16
                    width: secBadgeLbl.implicitWidth + 10
                    radius: 4
                    color: TahoePalette.pillBg
                    Text {
                      id: secBadgeLbl
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: String(modelData.barSection || "")
                      color: TahoePalette.muted
                      font.family: TahoePalette.fontFamily
                      font.pixelSize: 10
                    }
                  }
                }

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: (Model.versionLabel(modelData) ? (Model.versionLabel(modelData) + " · ") : "")
                    + String(modelData.description || modelData.id || "")
                  elide: Text.ElideRight
                  color: TahoePalette.secondary
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 12
                }
              }

              Row {
                id: rControls
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                GetPillButton {
                  visible: modelData.behind === true && modelData.pinnedEligible === true
                  label: "UPDATE"
                  variant: "shelf"
                  busy: instItem.rowBusy
                  onClicked: root.store.startUpdate(modelData)
                }

                MacSwitch {
                  visible: instItem.canToggle
                  anchors.verticalCenter: parent.verticalCenter
                  checked: modelData.enabled === true
                  enabled: !root.store.busy
                  onToggled: function(next) {
                    if (next) root.store.enableRow(modelData)
                    else root.store.disableRow(modelData)
                  }
                }

                GetPillButton {
                  visible: modelData.removable === true
                  label: "REMOVE"
                  variant: "danger"
                  busy: instItem.rowBusy
                  onClicked: root.store.askRemove(modelData)
                }
              }

              Rectangle {
                visible: index < root.filteredInstalled.length - 1
                anchors.left: rIcon.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: TahoePalette.subtleDivider
              }
            }
          }
        }
      }

      // ================== SUB-TAB 2: BAR LAYOUT ARRANGE ==================
      Parent.BarLayoutPane {
        visible: root.subTab === "bar"
        width: parent.width
        height: 440
        snapshot: root.barSnapshot
        labels: {
          var map = {}
          var list = root.installedRows || []
          for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].id) map[list[i].id] = String(list[i].name || list[i].id)
          }
          return map
        }
        busy: root.store.busy
        fill: TahoePalette.cardBackground
        rowFill: TahoePalette.cardElevated
        foreground: TahoePalette.foreground
        mutedForeground: TahoePalette.secondary
        borderColor: TahoePalette.cardBorder
        accent: TahoePalette.macBlue
        fontFamily: TahoePalette.fontFamily
        radius: TahoePalette.smallCardRadius + 2
        onMoveRequested: function(snap, fromSec, fromIdx, sec, gap) {
          root.requestBarMove(snap, fromSec, fromIdx, sec, gap)
        }
      }

      // ================== SUB-TAB 3: STORE SETTINGS ==================
      Column {
        visible: root.subTab === "settings"
        width: parent.width
        spacing: 14

        // Appearance card (Auto / Dark / Light)
        Rectangle {
          width: parent.width
          height: 62
          radius: TahoePalette.smallCardRadius + 2
          color: TahoePalette.cardBackground
          border.width: 1
          border.color: TahoePalette.cardBorder

          Item {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16

            Column {
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              spacing: 2
              Text {
                textFormat: Text.PlainText
                text: "Appearance"
                color: TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 14
                font.weight: Font.Medium
              }
              Text {
                textFormat: Text.PlainText
                text: "Follow active Omarchy theme or preview Dark / Light mode"
                color: TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
              }
            }

            Row {
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: 6
              Repeater {
                model: [
                  { id: "", label: "Auto" },
                  { id: "dark", label: "Dark" },
                  { id: "light", label: "Light" }
                ]
                Rectangle {
                  required property var modelData
                  readonly property bool active: TahoePalette.modeOverride === modelData.id
                  height: 26
                  width: apLbl.implicitWidth + 20
                  radius: 13
                  color: active ? TahoePalette.macBlue : TahoePalette.pillBg
                  border.width: active ? 0 : 1
                  border.color: TahoePalette.pillBorder
                  Text {
                    id: apLbl
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: modelData.label
                    color: active ? "#ffffff" : TahoePalette.foreground
                    font.family: TahoePalette.fontFamily
                    font.pixelSize: 12
                    font.weight: active ? Font.DemiBold : Font.Medium
                  }
                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: TahoePalette.modeOverride = modelData.id
                  }
                }
              }
            }
          }
        }

        // Security & Verification settings card
        Rectangle {
          width: parent.width
          height: secSettingsCol.implicitHeight + 28
          radius: TahoePalette.smallCardRadius + 2
          color: TahoePalette.cardBackground
          border.width: 1
          border.color: TahoePalette.cardBorder

          Column {
            id: secSettingsCol
            x: 16; y: 14
            width: parent.width - 32
            spacing: 14

            Item {
              width: parent.width
              height: 40
              Column {
                anchors.left: parent.left
                anchors.right: unvInstSw.left
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                  textFormat: Text.PlainText
                  text: "Allow installing unverified plugins"
                  color: TahoePalette.foreground
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 14
                  font.weight: Font.Medium
                }
                Text {
                  textFormat: Text.PlainText
                  text: "Show GET buttons for community plugins that have not been reviewed by the marketplace"
                  color: TahoePalette.secondary
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 12
                  elide: Text.ElideRight
                  width: parent.width
                }
              }
              MacSwitch {
                id: unvInstSw
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: root.store.allowUnverifiedInstalls
                enabled: !root.store.busy
                onToggled: function(next) { root.store.setAllowUnverifiedInstalls(next) }
              }
            }

            Rectangle { width: parent.width; height: 1; color: TahoePalette.subtleDivider }

            Item {
              width: parent.width
              height: 40
              Column {
                anchors.left: parent.left
                anchors.right: unvUpdSw.left
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                  textFormat: Text.PlainText
                  text: "Allow updating to unverified commits"
                  color: TahoePalette.foreground
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 14
                  font.weight: Font.Medium
                }
                Text {
                  textFormat: Text.PlainText
                  text: "Permit plugin updates beyond the last marketplace-verified snapshot"
                  color: TahoePalette.secondary
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 12
                  elide: Text.ElideRight
                  width: parent.width
                }
              }
              MacSwitch {
                id: unvUpdSw
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: root.store.allowUnverifiedUpdates
                enabled: !root.store.busy
                onToggled: function(next) { root.store.setAllowUnverifiedUpdates(next) }
              }
            }
          }
        }
      }
    }
  }

  OverlayScrollBar { target: scroll }
}
