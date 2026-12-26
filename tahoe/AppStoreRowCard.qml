import QtQuick
import qs.Commons

// Authentic macOS App Store 3-column shelf row (matching reference image 2:
// rounded 48px icon, title + subtitle/badge, right-aligned GET/UPDATE pill,
// subtle bottom divider). Works seamlessly for both Omarchy Plugins and Packages.
Item {
  id: root

  property string title: ""
  property string subtitle: ""
  property string badgeText: ""
  property color badgeColor: TahoePalette.macBlue
  property string imageSource: ""
  property var fallbackSources: []
  property string initials: "PL"
  property string iconGlyph: ""
  property color accentColor: TahoePalette.macBlue
  property bool previewsEnabled: true

  property string actionLabel: "GET"
  property string actionVariant: "shelf" // "shelf" | "primary" | "subtle" | "danger"
  property bool actionBusy: false
  property bool actionEnabled: true
  property string subActionCaption: ""
  property bool showDivider: true

  signal opened()
  signal actionTriggered()
  signal previewUndecodable()

  implicitHeight: 68
  height: implicitHeight

  Rectangle {
    anchors.fill: parent
    anchors.leftMargin: -6
    anchors.rightMargin: -6
    radius: 10
    color: rowHover.containsMouse ? TahoePalette.shade(0.05) : "transparent"
    Behavior on color { ColorAnimation { duration: Style.duration(110) } }
  }

  MouseArea {
    id: rowHover
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.opened()
  }

  AppStoreIcon {
    id: icon
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    iconSize: 48
    imageSource: root.imageSource
    fallbackSources: root.fallbackSources
    initials: root.initials
    iconGlyph: root.iconGlyph
    accentColor: root.accentColor
    previewsEnabled: root.previewsEnabled
    onPreviewUndecodable: root.previewUndecodable()
  }

  Column {
    id: textCol
    anchors.left: icon.right
    anchors.leftMargin: 12
    anchors.right: actionCol.left
    anchors.rightMargin: 10
    anchors.verticalCenter: parent.verticalCenter
    spacing: 2

    Row {
      width: parent.width
      spacing: 5

      Text {
        id: titleLbl
        textFormat: Text.PlainText
        text: root.title
        width: Math.min(implicitWidth, parent.width - (badgePill.visible ? badgePill.width + 6 : 0))
        elide: Text.ElideRight
        color: TahoePalette.foreground
        font.family: TahoePalette.fontFamily
        font.pixelSize: 14
        font.weight: Font.Medium
        renderType: Text.NativeRendering
      }

      Rectangle {
        id: badgePill
        visible: root.badgeText !== ""
        anchors.verticalCenter: parent.verticalCenter
        width: badgeLbl.implicitWidth + 8
        height: 15
        radius: 4
        color: TahoePalette.tint(root.badgeColor, 0.16)

        Text {
          id: badgeLbl
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: root.badgeText
          color: root.badgeColor
          font.family: TahoePalette.fontFamily
          font.pixelSize: 10
          font.weight: Font.DemiBold
          renderType: Text.NativeRendering
        }
      }
    }

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: root.subtitle
      elide: Text.ElideRight
      color: TahoePalette.secondary
      font.family: TahoePalette.fontFamily
      font.pixelSize: 12
      renderType: Text.NativeRendering
    }
  }

  Column {
    id: actionCol
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    spacing: 2

    GetPillButton {
      anchors.horizontalCenter: parent.horizontalCenter
      label: root.actionLabel
      variant: root.actionVariant
      busy: root.actionBusy
      enabled: root.actionEnabled
      onClicked: root.actionTriggered()
    }

    Text {
      visible: root.subActionCaption !== ""
      anchors.horizontalCenter: parent.horizontalCenter
      textFormat: Text.PlainText
      text: root.subActionCaption
      color: TahoePalette.muted
      font.family: TahoePalette.fontFamily
      font.pixelSize: 9
      renderType: Text.NativeRendering
    }
  }

  // Subtle macOS App Store bottom separator aligned with title text
  Rectangle {
    visible: root.showDivider
    anchors.left: textCol.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: 1
    color: TahoePalette.subtleDivider
  }
}
