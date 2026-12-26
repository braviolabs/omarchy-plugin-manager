import QtQuick
import QtQuick.Effects

// Authentic macOS rounded squircle app/plugin/package icon.
// Displays a rounded preview image when available, or a lush macOS-style
// vertical gradient squircle with crisp glyph or initials.
Item {
  id: root

  property string imageSource: ""
  property var fallbackSources: []
  property string initials: "PL"
  property string iconGlyph: ""
  property color accentColor: TahoePalette.macBlue
  property real iconSize: 48
  property real cornerRadius: Math.round(iconSize * 0.235)
  property bool showShadow: false
  property bool previewsEnabled: true

  signal previewUndecodable()

  implicitWidth: iconSize
  implicitHeight: iconSize
  width: iconSize
  height: iconSize

  property int sourceIndex: 0
  onImageSourceChanged: sourceIndex = 0
  onFallbackSourcesChanged: sourceIndex = 0

  readonly property var resolvedSources: {
    var out = []
    if (!previewsEnabled) return out
    if (imageSource !== "") out.push(imageSource)
    if (fallbackSources && fallbackSources.length) {
      for (var i = 0; i < fallbackSources.length; i++) {
        var s = String(fallbackSources[i] || "")
        if (s !== "" && out.indexOf(s) === -1) out.push(s)
      }
    }
    return out
  }

  readonly property string activeSource: sourceIndex < resolvedSources.length
    ? resolvedSources[sourceIndex] : ""
  readonly property bool imageReady: previewImg.status === Image.Ready && activeSource !== ""

  readonly property color topGrad: Qt.lighter(accentColor, 1.24)
  readonly property color bottomGrad: Qt.darker(accentColor, 1.32)

  // Subtle ambient shadow for detail-page large icons
  Rectangle {
    visible: root.showShadow
    anchors.fill: parent
    anchors.topMargin: 4
    anchors.bottomMargin: -4
    radius: root.cornerRadius
    color: Qt.rgba(0, 0, 0, TahoePalette.light ? 0.14 : 0.42)
    opacity: 0.7
  }

  // Base squircle surface
  Rectangle {
    id: squircle
    anchors.fill: parent
    radius: root.cornerRadius
    clip: true
    gradient: Gradient {
      GradientStop { position: 0.0; color: root.imageReady ? "#14161a" : root.topGrad }
      GradientStop { position: 1.0; color: root.imageReady ? "#14161a" : root.bottomGrad }
    }

    // Glossy top sheen for gradient icons (macOS Tahoe Liquid Glass feel)
    Rectangle {
      visible: !root.imageReady
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      height: parent.height * 0.48
      radius: root.cornerRadius
      gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.24) }
        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
      }
    }

    // Glyph or Initials when no preview image is loaded
    Text {
      visible: !root.imageReady
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.iconGlyph !== "" ? root.iconGlyph : root.initials
      color: "#ffffff"
      font.family: root.iconGlyph !== "" ? TahoePalette.iconFontFamily : TahoePalette.fontFamily
      font.pixelSize: Math.round(root.iconSize * (root.iconGlyph !== "" ? 0.48 : 0.37))
      font.weight: Font.Bold
      renderType: Text.NativeRendering
    }

    // Masked rounded image via layer + MultiEffect
    Image {
      id: previewImg
      anchors.fill: parent
      source: root.activeSource
      asynchronous: true
      cache: true
      fillMode: Image.PreserveAspectCrop
      sourceSize.width: Math.max(96, Math.round(root.iconSize * 2))
      sourceSize.height: Math.max(96, Math.round(root.iconSize * 2))
      visible: false
      onStatusChanged: {
        if (status !== Image.Error) return
        if (root.sourceIndex === 0 && root.activeSource.indexOf(".webp") !== -1)
          root.previewUndecodable()
        root.sourceIndex++
      }
    }

    Rectangle {
      id: imgMask
      anchors.fill: parent
      radius: root.cornerRadius
      visible: false
      layer.enabled: true
    }

    MultiEffect {
      anchors.fill: parent
      visible: root.imageReady
      source: previewImg
      maskEnabled: true
      maskSource: imgMask
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
    }

    // Crisp hairline glass rim
    Rectangle {
      anchors.fill: parent
      radius: root.cornerRadius
      color: "transparent"
      border.width: 1
      border.color: TahoePalette.light ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.14)
    }
  }
}
