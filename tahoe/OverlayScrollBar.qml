import QtQuick
import qs.Commons

// Subtle macOS Tahoe overlay scrollbar for any Flickable
Item {
  id: root
  required property Flickable target
  visible: target && target.contentHeight > target.height + 2
  anchors.top: target.top
  anchors.bottom: target.bottom
  anchors.right: target.right
  anchors.topMargin: 6
  anchors.bottomMargin: 6
  anchors.rightMargin: 3
  width: 8
  z: 20

  readonly property bool active: target.moving || hoverArea.containsMouse || dragArea.pressed
  readonly property real ratio: target.contentHeight > 0
    ? Math.min(1, target.height / target.contentHeight) : 1
  readonly property real thumbH: Math.max(28, Math.round(height * ratio))
  readonly property real maxTravel: Math.max(1, height - thumbH)
  readonly property real scrollRatio: target.contentHeight > target.height
    ? Math.max(0, Math.min(1, target.contentY / (target.contentHeight - target.height))) : 0

  Rectangle {
    id: thumb
    width: root.active ? 6 : 4
    height: root.thumbH
    anchors.right: parent.right
    y: Math.round(root.scrollRatio * root.maxTravel)
    radius: width / 2
    color: TahoePalette.light ? Qt.rgba(0, 0, 0, 0.34) : Qt.rgba(1, 1, 1, 0.34)
    opacity: root.active ? 0.92 : 0.35
    Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
    Behavior on width { NumberAnimation { duration: Style.duration(120) } }
  }

  HoverHandler { id: hoverArea }
  MouseArea {
    id: dragArea
    anchors.fill: parent
    preventStealing: true
    property real startY: 0
    property real startContentY: 0
    onPressed: function(mouse) {
      startY = mouse.y
      startContentY = root.target.contentY
    }
    onPositionChanged: function(mouse) {
      if (!pressed) return
      var dy = mouse.y - startY
      var maxScroll = Math.max(0, root.target.contentHeight - root.target.height)
      var next = startContentY + (dy / root.maxTravel) * maxScroll
      root.target.contentY = Math.max(0, Math.min(maxScroll, next))
    }
  }
}
