import QtQuick
import qs.Commons

// Authentic macOS Tahoe pill toggle switch
Item {
  id: root
  property bool checked: false
  property bool enabled: true
  signal toggled(bool next)

  implicitWidth: 38
  implicitHeight: 22
  width: implicitWidth
  height: implicitHeight
  opacity: enabled ? 1.0 : 0.45

  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: root.checked ? TahoePalette.macBlue : TahoePalette.switchOffTrack
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }

    Rectangle {
      id: knob
      width: 18
      height: 18
      radius: 9
      y: 2
      x: root.checked ? parent.width - width - 2 : 2
      color: "#ffffff"
      Behavior on x {
        NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
      }
      Rectangle {
        anchors.fill: parent
        radius: 9
        color: "transparent"
        border.width: 0.5
        border.color: Qt.rgba(0, 0, 0, 0.16)
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.enabled
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: root.toggled(!root.checked)
  }
}
