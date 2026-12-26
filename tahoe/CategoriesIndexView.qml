import QtQuick
import qs.Commons

// Authentic macOS App Store "Categories" grid with colorful macOS squircle
// icons, plugin counts, and quick links to every Omarchy Marketplace category.
Item {
  id: root

  property var catalog: []
  property int installedPluginCount: 0
  property int installedPackageCount: 0

  signal openCategory(string title, var categoryNames)
  signal openAllPlugins()
  signal openPackages()
  signal openAccount()

  readonly property var categoryMeta: ({
    "Widgets": { icon: "󱓟", color: "#0a84ff", desc: "Bar indicators, clocks, weather & live monitors" },
    "Productivity": { icon: "", color: "#30d158", desc: "Focus timers, notes, launchers & workflows" },
    "System": { icon: "󰒓", color: "#8e8e93", desc: "Power, audio, network & Hyprland controls" },
    "Hardware": { icon: "󰍛", color: "#ff9f0a", desc: "Battery, Bluetooth, audio devices & sensors" },
    "Desktop": { icon: "󰍹", color: "#5e5ce6", desc: "Docks, app switchers, menus & workspaces" },
    "Appearance": { icon: "󰏘", color: "#ff375f", desc: "Themes, cursors, lock screens & visual effects" },
    "Developer Tools": { icon: "󰅩", color: "#64d2ff", desc: "Git, ports, containers, AI agents & dev utilities" },
    "Other": { icon: "󰐱", color: "#bf5af2", desc: "Community experiments, fun & miscellaneous" }
  })

  readonly property var categoryCards: {
    var counts = {}
    var list = catalog || []
    for (var i = 0; i < list.length; i++) {
      var cat = String(list[i].category || "Other")
      counts[cat] = (counts[cat] || 0) + 1
    }
    var order = ["Widgets", "Productivity", "System", "Hardware", "Desktop", "Appearance", "Developer Tools", "Other"]
    var out = []
    for (var j = 0; j < order.length; j++) {
      var name = order[j]
      if (!counts[name] && list.length > 0) continue
      var meta = categoryMeta[name] || { icon: "󰐱", color: "#0a84ff", desc: "Omarchy shell plugins" }
      out.push({
        name: name,
        count: counts[name] || 0,
        icon: meta.icon,
        color: meta.color,
        desc: meta.desc
      })
    }
    // Include any extra dynamic categories
    for (var k in counts) {
      if (order.indexOf(k) === -1 && counts[k] > 0) {
        out.push({
          name: k,
          count: counts[k],
          icon: "󰐱",
          color: "#0a84ff",
          desc: "Community plugins"
        })
      }
    }
    return out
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

      Item {
        width: parent.width
        height: 40

        Text {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "Categories"
          color: TahoePalette.foreground
          font.family: TahoePalette.fontFamily
          font.pixelSize: 30
          font.weight: Font.Bold
          renderType: Text.NativeRendering
        }

        GetPillButton {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          label: "BROWSE ALL (" + root.catalog.length + ")"
          variant: "shelf"
          onClicked: root.openAllPlugins()
        }
      }

      // Quick shortcuts row: Packages & Installed Plugins
      Row {
        width: parent.width
        spacing: 14

        Rectangle {
          width: Math.floor((parent.width - 14) / 2)
          height: 76
          radius: TahoePalette.cardRadius
          color: pkgTileMouse.containsMouse ? TahoePalette.cardHover : TahoePalette.cardBackground
          border.width: 1
          border.color: TahoePalette.cardBorder
          Behavior on color { ColorAnimation { duration: Style.duration(110) } }

          Row {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 14

            AppStoreIcon {
              anchors.verticalCenter: parent.verticalCenter
              iconSize: 46
              iconGlyph: "󰏖"
              accentColor: "#ff375f"
            }

            Column {
              width: parent.width - 66
              anchors.verticalCenter: parent.verticalCenter
              spacing: 2
              Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: "Arch & AUR Packages"
                color: TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 15
                font.weight: Font.Bold
              }
              Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.installedPackageCount > 0
                  ? (root.installedPackageCount + " installed · Search repos & AUR")
                  : "Browse & install official & AUR packages"
                color: TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
              }
            }
          }
          MouseArea {
            id: pkgTileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openPackages()
          }
        }

        Rectangle {
          width: parent.width - Math.floor((parent.width - 14) / 2) - 14
          height: 76
          radius: TahoePalette.cardRadius
          color: instTileMouse.containsMouse ? TahoePalette.cardHover : TahoePalette.cardBackground
          border.width: 1
          border.color: TahoePalette.cardBorder
          Behavior on color { ColorAnimation { duration: Style.duration(110) } }

          Row {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 14

            AppStoreIcon {
              anchors.verticalCenter: parent.verticalCenter
              iconSize: 46
              iconGlyph: "󰐱"
              accentColor: "#0a84ff"
            }

            Column {
              width: parent.width - 66
              anchors.verticalCenter: parent.verticalCenter
              spacing: 2
              Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: "Installed Plugins & Bar Layout"
                color: TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 15
                font.weight: Font.Bold
              }
              Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.installedPluginCount + " plugins installed · Manage & arrange bar"
                color: TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
              }
            }
          }
          MouseArea {
            id: instTileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openAccount()
          }
        }
      }

      Rectangle {
        width: parent.width
        height: 1
        color: TahoePalette.hairline
      }

      // Main Categories Grid
      Grid {
        id: catGrid
        width: parent.width
        columns: width >= 660 ? 2 : 1
        columnSpacing: 16
        rowSpacing: 12

        Repeater {
          model: root.categoryCards

          Rectangle {
            required property var modelData
            width: Math.floor((catGrid.width - (catGrid.columns - 1) * catGrid.columnSpacing) / catGrid.columns)
            height: 82
            radius: TahoePalette.smallCardRadius + 2
            color: catMouse.containsMouse ? TahoePalette.cardHover : TahoePalette.cardBackground
            border.width: 1
            border.color: TahoePalette.cardBorder
            Behavior on color { ColorAnimation { duration: Style.duration(110) } }

            Row {
              anchors.fill: parent
              anchors.margins: 14
              spacing: 14

              AppStoreIcon {
                anchors.verticalCenter: parent.verticalCenter
                iconSize: 48
                iconGlyph: modelData.icon
                accentColor: modelData.color
              }

              Column {
                width: parent.width - 90
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Row {
                  spacing: 8
                  Text {
                    textFormat: Text.PlainText
                    text: modelData.name
                    color: TahoePalette.foreground
                    font.family: TahoePalette.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    renderType: Text.NativeRendering
                  }
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: modelData.count > 0 ? String(modelData.count) : ""
                    color: TahoePalette.muted
                    font.family: TahoePalette.fontFamily
                    font.pixelSize: 12
                    renderType: Text.NativeRendering
                  }
                }

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: modelData.desc
                  color: TahoePalette.secondary
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 12
                  elide: Text.ElideRight
                  renderType: Text.NativeRendering
                }
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: "›"
                color: TahoePalette.muted
                font.family: TahoePalette.fontFamily
                font.pixelSize: 20
              }
            }

            MouseArea {
              id: catMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openCategory(modelData.name, [modelData.name])
            }
          }
        }
      }
    }
  }

  OverlayScrollBar { target: scroll }
}
