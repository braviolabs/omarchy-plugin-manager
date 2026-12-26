import QtQuick
import qs.Commons

// macOS App Store Detail Page for an Arch, Omarchy, or AUR package (matching
// Reference Image 1 layout: back chevron, 112px rounded icon, title, subtitle,
// solid blue GET / UPDATE / REMOVE pill, 6-column metadata strip, dependencies
// & external links).
Item {
  id: root

  required property var pkgStore
  property var seedPkg: null

  signal backRequested()
  signal openExternalUrl(string url)
  signal copyTextRequested(string text, string label)

  readonly property var pkg: {
    if (pkgStore && pkgStore.detailPackage && seedPkg
        && pkgStore.detailPackage.name === seedPkg.name) {
      return pkgStore.detailPackage
    }
    return seedPkg || ({})
  }

  readonly property string pkgName: String(pkg.name || "")
  readonly property bool isInstalled: pkg.installed === true
  readonly property bool isAur: pkg.source === "aur" || pkg.repo === "aur"
  readonly property bool hasUpdate: pkg.updateAvailable === true
  readonly property bool canRemove: isInstalled && pkg.removable === true
  readonly property string installCmd: isAur
    ? ("yay -S " + pkgName) : ("sudo pacman -S " + pkgName)

  component PkgMetaCell: Item {
    property string heading: ""
    property string value: ""
    property string sublabel: ""
    property bool showRightDivider: true
    height: 66

    Column {
      anchors.centerIn: parent
      width: parent.width - 12
      spacing: 3

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: parent.parent.heading
        color: TahoePalette.muted
        font.family: TahoePalette.fontFamily
        font.pixelSize: 10
        font.weight: Font.Bold
        font.letterSpacing: 0.5
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: parent.parent.value || "—"
        color: TahoePalette.secondary
        font.family: TahoePalette.fontFamily
        font.pixelSize: 16
        font.weight: Font.Bold
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: parent.parent.sublabel
        color: TahoePalette.muted
        font.family: TahoePalette.fontFamily
        font.pixelSize: 11
      }
    }

    Rectangle {
      visible: parent.showRightDivider
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: 1; height: 36
      color: TahoePalette.hairline
    }
  }

  Flickable {
    id: scroll
    anchors.fill: parent
    contentWidth: width
    contentHeight: col.implicitHeight + 40
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: col
      x: 32
      y: 16
      width: scroll.width - 64
      spacing: 22

      // Top bar: Back chevron + Copy command button
      Item {
        width: parent.width
        height: 34

        Rectangle {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: 32; height: 32; radius: 16
          color: backArea.containsMouse ? TahoePalette.pillHover : TahoePalette.pillBg
          border.width: 1
          border.color: TahoePalette.pillBorder
          Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -1
            textFormat: Text.PlainText
            text: "‹"
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 22
            font.weight: Font.Medium
          }
          MouseArea {
            id: backArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.backRequested()
          }
        }

        Rectangle {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: 32; height: 32; radius: 16
          color: shareArea.containsMouse ? TahoePalette.pillHover : TahoePalette.pillBg
          border.width: 1
          border.color: TahoePalette.pillBorder
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "󰮓"
            color: TahoePalette.foreground
            font.family: TahoePalette.iconFontFamily
            font.pixelSize: 15
          }
          MouseArea {
            id: shareArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.copyTextRequested(root.installCmd, "Install command copied")
          }
        }
      }

      // Hero Header
      Row {
        width: parent.width
        spacing: 22

        AppStoreIcon {
          iconSize: 112
          iconGlyph: root.pkg.icon ? String(root.pkg.icon) : ""
          initials: String(root.pkg.initials || "PK")
          accentColor: root.pkg.accent || (root.isAur ? TahoePalette.orange : TahoePalette.macBlue)
          previewsEnabled: false
          showShadow: true
        }

        Column {
          width: parent.width - 134
          anchors.verticalCenter: parent.verticalCenter
          spacing: 6

          Row {
            spacing: 8
            Text {
              textFormat: Text.PlainText
              text: root.pkgName
              color: TahoePalette.foreground
              font.family: TahoePalette.fontFamily
              font.pixelSize: 25
              font.weight: Font.Bold
            }
            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              height: 20
              width: srcLbl.implicitWidth + 14
              radius: 10
              color: TahoePalette.tint(root.isAur ? TahoePalette.orange : TahoePalette.macBlue, 0.18)
              Text {
                id: srcLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: root.isAur ? "AUR" : String(root.pkg.repo || "Repository").toUpperCase()
                color: root.isAur ? TahoePalette.orange : TahoePalette.macBlue
                font.family: TahoePalette.fontFamily
                font.pixelSize: 11
                font.weight: Font.Bold
              }
            }
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: String(root.pkg.description || (root.pkgStore.detailLoading ? "Loading package details…" : ""))
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 14
            wrapMode: Text.WordWrap
          }

          Item { width: 1; height: 4 }

          Row {
            spacing: 10

            GetPillButton {
              visible: !root.isInstalled
              label: "GET"
              variant: "primary"
              onClicked: root.pkgStore.installPackage(root.pkg)
            }

            GetPillButton {
              visible: root.isInstalled && root.hasUpdate
              label: "UPDATE"
              variant: "primary"
              onClicked: root.pkgStore.updatePackage(root.pkg)
            }

            GetPillButton {
              visible: root.isInstalled && !root.hasUpdate
              label: "INSTALLED"
              variant: "subtle"
              enabled: false
            }

            GetPillButton {
              visible: root.canRemove
              label: "REMOVE"
              variant: "danger"
              pillHeight: 30
              onClicked: root.pkgStore.removePackage(root.pkg)
            }
          }

          Text {
            visible: root.isInstalled && !root.canRemove && String(root.pkg.blockedReason || "") !== ""
            width: parent.width
            textFormat: Text.PlainText
            text: String(root.pkg.blockedReason || "")
            color: TahoePalette.muted
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
            wrapMode: Text.WordWrap
          }
        }
      }

      // 6-Column Metadata Strip
      Column {
        width: parent.width
        spacing: 0
        Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }

        Row {
          width: parent.width
          readonly property real cw: Math.floor(width / 6)

          PkgMetaCell {
            width: parent.cw
            heading: "SOURCE"
            value: root.isAur ? "AUR" : String(root.pkg.repo || "Arch")
            sublabel: root.isAur ? "via yay" : "via pacman"
          }
          PkgMetaCell {
            width: parent.cw
            heading: "VERSION"
            value: String(root.pkg.version || "—")
            sublabel: root.hasUpdate ? ("Installed " + root.pkg.installedVersion) : "Current"
          }
          PkgMetaCell {
            width: parent.cw
            heading: "SIZE"
            value: String(root.pkg.size || "—")
            sublabel: root.pkg.downloadSize ? ("DL " + root.pkg.downloadSize) : "Installed"
          }
          PkgMetaCell {
            width: parent.cw
            heading: root.isAur ? "VOTES" : "ARCH"
            value: root.isAur ? String(root.pkg.votes || 0) : String(root.pkg.architecture || "any")
            sublabel: root.isAur ? ("Pop " + (root.pkg.popularity || 0)) : "Architecture"
          }
          PkgMetaCell {
            width: parent.cw
            heading: "LICENSE"
            value: String(root.pkg.licenses || "—")
            sublabel: "Open Source"
          }
          PkgMetaCell {
            width: parent.width - parent.cw * 5
            heading: "MAINTAINER"
            value: String(root.pkg.maintainer || "Arch").split("<")[0].trim()
            sublabel: root.isAur ? "AUR Maintainer" : "Packager"
            showRightDivider: false
          }
        }

        Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }
      }

      // Dependencies & Links
      Row {
        width: parent.width
        spacing: 28

        Column {
          width: parent.width - 210
          spacing: 14

          Column {
            visible: (root.pkg.depends || []).length > 0
            width: parent.width
            spacing: 8
            Text {
              textFormat: Text.PlainText
              text: "Dependencies (" + (root.pkg.depends || []).length + ")"
              color: TahoePalette.foreground
              font.family: TahoePalette.fontFamily
              font.pixelSize: 15
              font.weight: Font.Bold
            }
            Flow {
              width: parent.width
              spacing: 6
              Repeater {
                model: (root.pkg.depends || []).slice(0, 24)
                Rectangle {
                  required property string modelData
                  height: 24
                  width: depLbl.implicitWidth + 16
                  radius: 12
                  color: TahoePalette.pillBg
                  border.width: 1
                  border.color: TahoePalette.pillBorder
                  Text {
                    id: depLbl
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: modelData
                    color: TahoePalette.secondary
                    font.family: TahoePalette.monoFontFamily
                    font.pixelSize: 11
                  }
                }
              }
            }
          }

          Column {
            visible: (root.pkg.requiredBy || []).length > 0
            width: parent.width
            spacing: 8
            Text {
              textFormat: Text.PlainText
              text: "Required By (" + (root.pkg.requiredBy || []).length + ")"
              color: TahoePalette.foreground
              font.family: TahoePalette.fontFamily
              font.pixelSize: 15
              font.weight: Font.Bold
            }
            Flow {
              width: parent.width
              spacing: 6
              Repeater {
                model: (root.pkg.requiredBy || []).slice(0, 20)
                Rectangle {
                  required property string modelData
                  height: 24
                  width: reqLbl.implicitWidth + 16
                  radius: 12
                  color: TahoePalette.pillBg
                  border.width: 1
                  border.color: TahoePalette.pillBorder
                  Text {
                    id: reqLbl
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: modelData
                    color: TahoePalette.secondary
                    font.family: TahoePalette.monoFontFamily
                    font.pixelSize: 11
                  }
                }
              }
            }
          }

          Text {
            visible: String(root.pkg.installedAt || "") !== ""
            textFormat: Text.PlainText
            text: "Installed: " + String(root.pkg.installedAt || "")
            color: TahoePalette.muted
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
          }
        }

        // Right links
        Column {
          width: 182
          spacing: 10

          Item {
            visible: String(root.pkg.url || "").indexOf("http") === 0
            anchors.right: parent.right
            width: webRow.implicitWidth
            height: webRow.implicitHeight
            Row {
              id: webRow
              spacing: 6
              Text {
                textFormat: Text.PlainText
                text: "Website"
                color: webArea.containsMouse ? TahoePalette.macBlueHover : TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 13
              }
              Text {
                textFormat: Text.PlainText
                text: "󰖟"
                color: TahoePalette.secondary
                font.family: TahoePalette.iconFontFamily
                font.pixelSize: 14
              }
            }
            MouseArea {
              id: webArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openExternalUrl(String(root.pkg.url))
            }
          }

          Item {
            visible: root.isAur && String(root.pkg.aurUrl || "") !== ""
            anchors.right: parent.right
            width: aurRow.implicitWidth
            height: aurRow.implicitHeight
            Row {
              id: aurRow
              spacing: 6
              Text {
                textFormat: Text.PlainText
                text: "AUR Package Page"
                color: aurArea.containsMouse ? TahoePalette.macBlueHover : TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 13
              }
              Text {
                textFormat: Text.PlainText
                text: "󰏗"
                color: TahoePalette.secondary
                font.family: TahoePalette.iconFontFamily
                font.pixelSize: 14
              }
            }
            MouseArea {
              id: aurArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openExternalUrl(String(root.pkg.aurUrl))
            }
          }

          Item {
            anchors.right: parent.right
            width: cliRow.implicitWidth
            height: cliRow.implicitHeight
            Row {
              id: cliRow
              spacing: 6
              Text {
                textFormat: Text.PlainText
                text: "Copy CLI Command"
                color: cliArea.containsMouse ? TahoePalette.macBlueHover : TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 13
              }
              Text {
                textFormat: Text.PlainText
                text: "󰆏"
                color: TahoePalette.secondary
                font.family: TahoePalette.iconFontFamily
                font.pixelSize: 14
              }
            }
            MouseArea {
              id: cliArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.copyTextRequested(root.installCmd, "Command copied: " + root.installCmd)
            }
          }
        }
      }
    }
  }

  OverlayScrollBar { target: scroll }
}
