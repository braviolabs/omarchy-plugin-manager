import QtQuick
import qs.Commons

// Authentic macOS App Store pill button:
// - Shelf style ("shelf"): frosted translucent pill with bold macOS blue text ("GET", "UPDATE")
// - Primary style ("primary"): solid macOS blue pill with bold white text (Detail page "GET")
// - Secondary style ("subtle"): subtle glass pill for "INSTALLED", "OPEN", "REMOVE"
// - Destructive style ("danger"): red tinted pill for "REMOVE"
Rectangle {
  id: root

  property string label: "GET"
  property string iconGlyph: ""
  property string variant: "shelf" // "shelf" | "primary" | "subtle" | "danger"
  property bool busy: false
  property bool enabled: true
  property int minWidth: variant === "primary" ? 84 : 64
  property int pillHeight: variant === "primary" ? 30 : 26

  signal clicked()

  readonly property bool hovered: mouseArea.containsMouse && root.enabled && !root.busy
  readonly property bool pressed: mouseArea.pressed && root.enabled && !root.busy

  implicitWidth: Math.max(minWidth, contentRow.implicitWidth + (variant === "primary" ? 28 : 22))
  implicitHeight: pillHeight
  width: implicitWidth
  height: implicitHeight
  radius: height / 2
  opacity: root.enabled ? (pressed ? 0.85 : 1.0) : 0.45

  color: {
    if (variant === "primary") {
      if (pressed) return TahoePalette.macBluePressed
      return hovered ? TahoePalette.macBlueHover : TahoePalette.macBlue
    }
    if (variant === "danger") {
      return hovered ? TahoePalette.tint(TahoePalette.red, 0.24)
        : TahoePalette.tint(TahoePalette.red, 0.14)
    }
    if (variant === "subtle") {
      return hovered ? TahoePalette.pillHover : TahoePalette.pillBg
    }
    return hovered ? TahoePalette.getPillHover : TahoePalette.getPillBg
  }

  border.width: variant === "primary" ? 0 : 1
  border.color: {
    if (variant === "danger") return TahoePalette.tint(TahoePalette.red, 0.28)
    return TahoePalette.light ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.06)
  }

  Behavior on color { ColorAnimation { duration: Style.duration(110) } }

  Row {
    id: contentRow
    anchors.centerIn: parent
    spacing: 5

    // Minimal macOS circular progress spinner when busy
    Item {
      visible: root.busy
      width: 12
      height: 12
      anchors.verticalCenter: parent.verticalCenter

      Rectangle {
        anchors.fill: parent
        radius: 6
        color: "transparent"
        border.width: 2
        border.color: labelText.color
        opacity: 0.3
      }
      Rectangle {
        width: 4; height: 4; radius: 2
        x: 4; y: 0
        color: labelText.color
        transformOrigin: Item.Center
      }
      RotationAnimation on rotation {
        running: root.busy && root.visible
        from: 0; to: 360
        duration: 850
        loops: Animation.Infinite
      }
    }

    Text {
      visible: !root.busy && root.iconGlyph !== ""
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.iconGlyph
      font.family: TahoePalette.iconFontFamily
      font.pixelSize: 12
      color: labelText.color
      renderType: Text.NativeRendering
    }

    Text {
      id: labelText
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.busy ? "…" : root.label
      font.family: TahoePalette.fontFamily
      font.pixelSize: root.variant === "primary" ? 13 : 12
      font.weight: Font.Bold
      font.letterSpacing: 0.3
      renderType: Text.NativeRendering
      color: {
        if (root.variant === "primary") return "#ffffff"
        if (root.variant === "danger") return TahoePalette.red
        if (root.variant === "subtle") return TahoePalette.secondary
        return TahoePalette.getPillText
      }
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    enabled: root.enabled && !root.busy
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: function(mouse) {
      mouse.accepted = true
      root.clicked()
    }
  }
}
