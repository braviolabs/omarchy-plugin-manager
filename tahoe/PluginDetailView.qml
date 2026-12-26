import QtQuick
import qs.Commons
import "../Model.js" as Model

// Pixel-faithful macOS App Store Detail Page (matching Reference Image 1:
// Back chevron top-left, share/star/watch top-right, 112px rounded icon +
// bold title + subtitle + blue pill GET / UPDATE / INSTALLED + Enable switch,
// 6-column metadata strip with vertical dividers, large preview showcase,
// compatibility badge, description + right-hand links).
Item {
  id: root

  required property var store
  property var catalogEntry: null
  property var installedRow: null
  property bool previewsEnabled: true
  property bool watched: false

  signal backRequested()
  signal openSettingsRequested()
  signal installRequested(var entry)
  signal updateRequested(var row)
  signal removeRequested(var row)
  signal enableRequested(var row)
  signal disableRequested(var row)
  signal moveRequested(var row, string section)
  signal starRequested(var entry)
  signal watchRequested(var entry)
  signal openExternalUrl(string url)
  signal openGithubCandidates(var candidates, string fallbackUrl)
  signal copyTextRequested(string text, string label)
  signal previewUndecodable()

  readonly property bool isInstalled: installedRow !== null || (catalogEntry && catalogEntry.installed === true)
  readonly property bool isVerified: (catalogEntry && catalogEntry.verified === true)
    || (installedRow && store && store.verifiedIds && store.verifiedIds[installedRow.id] === true)
  readonly property bool hasUpdate: installedRow && installedRow.behind === true && installedRow.pinnedEligible === true
  readonly property bool canInstall: !isInstalled && catalogEntry && catalogEntry.installable === true
  readonly property bool canEnable: installedRow ? Model.canEnable(installedRow) : false
  readonly property bool canDisable: installedRow ? Model.canDisable(installedRow) : false
  readonly property bool canRemove: installedRow ? installedRow.removable === true : false
  readonly property bool canMove: installedRow ? Model.canMove(installedRow) : false

  readonly property string pluginId: installedRow ? String(installedRow.id || "")
    : (catalogEntry ? String(catalogEntry.id || "") : "")
  readonly property string pluginName: installedRow ? String(installedRow.name || "")
    : (catalogEntry ? String(catalogEntry.name || "") : "")
  readonly property string pluginDesc: (catalogEntry && catalogEntry.description)
    ? String(catalogEntry.description)
    : (installedRow && installedRow.description ? String(installedRow.description) : "")
  readonly property string pluginAuthor: {
    if (catalogEntry && catalogEntry.author) return String(catalogEntry.author)
    if (installedRow) return Model.authorLabel(installedRow)
    return "Community"
  }
  readonly property string pluginCategory: catalogEntry && catalogEntry.category
    ? String(catalogEntry.category)
    : (installedRow && installedRow.group === "built-in" ? "Built-in" : "Plugin")
  readonly property string pluginKinds: {
    if (installedRow && installedRow.kinds) return Model.kindsLabel(installedRow.kinds)
    if (catalogEntry && catalogEntry.kinds) return Model.kindsLabel(catalogEntry.kinds)
    return "Plugin"
  }
  readonly property string pluginVersion: {
    if (installedRow) return Model.versionLabel(installedRow) || "Local"
    if (catalogEntry) return Model.catalogVersionLabel(catalogEntry) || "Latest"
    return "—"
  }
  readonly property int starCount: catalogEntry && catalogEntry.stars ? Number(catalogEntry.stars)
    : (store && store.starsById && store.starsById[pluginId] ? Number(store.starsById[pluginId]) : 0)
  readonly property int heartCount: catalogEntry && catalogEntry.marketplaceHearts ? Number(catalogEntry.marketplaceHearts)
    : (store && store.heartsById && store.heartsById[pluginId] ? Number(store.heartsById[pluginId]) : 0)
  readonly property string repoUrl: {
    if (catalogEntry && catalogEntry.repo) return Model.browsableUrl(catalogEntry.repo)
    if (installedRow) return Model.rowRepoUrl(installedRow)
    return ""
  }
  readonly property string initials: catalogEntry && catalogEntry.initials
    ? String(catalogEntry.initials)
    : (pluginName.length >= 2 ? pluginName.slice(0, 2).toUpperCase() : "PL")
  readonly property color accentColor: catalogEntry && catalogEntry.accent
    ? Model.accentColor(catalogEntry.accent) : TahoePalette.macBlue

  readonly property var previewSources: {
    if (installedRow) return Model.installedPreviewCandidates(installedRow, catalogEntry, previewsEnabled)
    if (catalogEntry) return Model.previewCandidates(catalogEntry, previewsEnabled)
    return []
  }
  property int previewIndex: 0
  onPluginIdChanged: {
    previewIndex = 0
    scroll.contentY = 0
  }
  readonly property string previewSource: previewIndex < previewSources.length
    ? String(previewSources[previewIndex] || "") : ""
  readonly property bool isBusy: store && store.busy && (store.busyRowId === pluginId || store.busyId === pluginName)
  readonly property string blockedReason: !isInstalled && catalogEntry && !catalogEntry.installable
    ? Model.installBlockedReason(catalogEntry) : ""

  readonly property var barSections: [
    { id: "left", label: "Left" },
    { id: "centerBegin", label: "Center L" },
    { id: "center", label: "Center" },
    { id: "centerEnd", label: "Center R" },
    { id: "right", label: "Right" },
    { id: "tray", label: "Tray" }
  ]

  // Reusable metadata column matching Reference Image 1
  component MetaCell: Item {
    property string heading: ""
    property string value: ""
    property string sublabel: ""
    property string glyph: ""
    property color glyphColor: TahoePalette.secondary
    property bool showRightDivider: true
    property bool clickable: false
    signal clicked()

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
        renderType: Text.NativeRendering
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4

        Text {
          visible: parent.parent.parent.glyph !== ""
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: parent.parent.parent.glyph
          color: parent.parent.parent.glyphColor
          font.family: TahoePalette.iconFontFamily
          font.pixelSize: 16
          renderType: Text.NativeRendering
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: parent.parent.parent.value
          width: Math.min(implicitWidth, parent.parent.width - (parent.parent.parent.glyph !== "" ? 22 : 0))
          elide: Text.ElideRight
          color: parent.parent.parent.clickable ? TahoePalette.macBlue : TahoePalette.secondary
          font.family: TahoePalette.fontFamily
          font.pixelSize: 17
          font.weight: Font.Bold
          renderType: Text.NativeRendering
        }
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
        renderType: Text.NativeRendering
      }
    }

    Rectangle {
      visible: parent.showRightDivider
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: 1
      height: 36
      color: TahoePalette.hairline
    }

    MouseArea {
      anchors.fill: parent
      enabled: parent.clickable
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: parent.clicked()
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

      // ---- TOP ACTION BAR: Back chevron on left, Share/Star/Watch on right ----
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

        Row {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          // Watch / Bookmark button
          Rectangle {
            visible: root.catalogEntry !== null
            height: 30
            width: watchRow.implicitWidth + 20
            radius: 15
            color: root.watched ? TahoePalette.tint(TahoePalette.macBlue, 0.18)
              : (watchArea.containsMouse ? TahoePalette.pillHover : TahoePalette.pillBg)
            border.width: 1
            border.color: root.watched ? TahoePalette.tint(TahoePalette.macBlue, 0.40) : TahoePalette.pillBorder

            Row {
              id: watchRow
              anchors.centerIn: parent
              spacing: 5
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: root.watched ? "󰃀" : "󰃃"
                color: root.watched ? TahoePalette.macBlue : TahoePalette.secondary
                font.family: TahoePalette.iconFontFamily
                font.pixelSize: 13
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: root.watched ? "Watching" : "Watch"
                color: root.watched ? TahoePalette.macBlue : TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
              }
            }
            MouseArea {
              id: watchArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.watchRequested(root.catalogEntry)
            }
          }

          // GitHub Star button
          Rectangle {
            visible: root.catalogEntry !== null && Model.starSlugFor(root.catalogEntry) !== ""
            height: 30
            width: starRow.implicitWidth + 20
            radius: 15
            color: starArea.containsMouse ? TahoePalette.pillHover : TahoePalette.pillBg
            border.width: 1
            border.color: TahoePalette.pillBorder

            Row {
              id: starRow
              anchors.centerIn: parent
              spacing: 5
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: "★"
                color: TahoePalette.yellow
                font.pixelSize: 13
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: root.starCount > 0 ? String(root.starCount) : "Star"
                color: TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
              }
            }
            MouseArea {
              id: starArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.starRequested(root.catalogEntry)
            }
          }

          // Share / Copy Repo URL icon button (matches top-right share icon in Reference Image 1)
          Rectangle {
            visible: root.repoUrl !== ""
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
              onClicked: root.copyTextRequested(root.repoUrl, "Repository URL copied")
            }
          }
        }
      }

      // ---- HERO HEADER: 112px Icon + Title + Subtitle + Blue GET Pill ----
      Row {
        width: parent.width
        spacing: 22

        AppStoreIcon {
          iconSize: 116
          imageSource: root.previewSource
          fallbackSources: root.previewSources
          initials: root.initials
          accentColor: root.accentColor
          previewsEnabled: root.previewsEnabled
          showShadow: true
          onPreviewUndecodable: root.previewUndecodable()
        }

        Column {
          width: parent.width - 138
          anchors.verticalCenter: parent.verticalCenter
          spacing: 6

          Row {
            width: parent.width
            spacing: 8

            Text {
              textFormat: Text.PlainText
              text: root.pluginName
              width: Math.min(implicitWidth, parent.width - (verBadge.visible ? verBadge.width + 10 : 0))
              elide: Text.ElideRight
              color: TahoePalette.foreground
              font.family: TahoePalette.fontFamily
              font.pixelSize: 25
              font.weight: Font.Bold
              renderType: Text.NativeRendering
            }

            Rectangle {
              id: verBadge
              visible: root.isVerified
              anchors.verticalCenter: parent.verticalCenter
              height: 20
              width: verBadgeLbl.implicitWidth + 14
              radius: 10
              color: TahoePalette.tint(TahoePalette.macBlue, 0.16)
              border.width: 1
              border.color: TahoePalette.tint(TahoePalette.macBlue, 0.30)

              Text {
                id: verBadgeLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: "✓ Verified"
                color: TahoePalette.macBlue
                font.family: TahoePalette.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
              }
            }
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.pluginDesc !== "" ? root.pluginDesc : root.pluginId
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 14
            maximumLineCount: 2
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            renderType: Text.NativeRendering
          }

          Item { width: 1; height: 4 }

          // Action Row: Primary Blue Pill + Installed controls (Enable Switch / Remove)
          Flow {
            width: parent.width
            spacing: 10

            // Primary GET / UPDATE / INSTALLED pill
            GetPillButton {
              visible: !root.isInstalled || root.hasUpdate
              label: root.hasUpdate ? "UPDATE" : (root.canInstall ? "GET" : "UNVERIFIED")
              variant: (root.hasUpdate || root.canInstall) ? "primary" : "subtle"
              busy: root.isBusy
              enabled: root.hasUpdate || root.canInstall
              onClicked: {
                if (root.hasUpdate) root.updateRequested(root.installedRow)
                else if (root.canInstall) root.installRequested(root.catalogEntry)
              }
            }

            // Installed state badge
            GetPillButton {
              visible: root.isInstalled && !root.hasUpdate
              label: "INSTALLED"
              variant: "subtle"
              enabled: false
            }

            // Enable / Disable switch when installed
            Rectangle {
              visible: root.installedRow !== null && (root.canEnable || root.canDisable)
              height: 30
              width: enableRow.implicitWidth + 20
              radius: 15
              color: TahoePalette.pillBg
              border.width: 1
              border.color: TahoePalette.pillBorder

              Row {
                id: enableRow
                anchors.centerIn: parent
                spacing: 8
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: root.installedRow && root.installedRow.enabled ? "Enabled" : "Disabled"
                  color: TahoePalette.foreground
                  font.family: TahoePalette.fontFamily
                  font.pixelSize: 12
                  font.weight: Font.Medium
                }
                MacSwitch {
                  anchors.verticalCenter: parent.verticalCenter
                  checked: root.installedRow ? root.installedRow.enabled === true : false
                  enabled: !root.isBusy
                  onToggled: function(next) {
                    if (next) root.enableRequested(root.installedRow)
                    else root.disableRequested(root.installedRow)
                  }
                }
              }
            }

            // Remove button when removable
            GetPillButton {
              visible: root.canRemove
              label: "REMOVE"
              variant: "danger"
              pillHeight: 30
              busy: root.isBusy
              onClicked: root.removeRequested(root.installedRow)
            }
          }

          // Helpful note when unverified install is blocked by default
          Flow {
            visible: root.blockedReason !== ""
            width: parent.width
            spacing: 6
            Text {
              textFormat: Text.PlainText
              text: root.blockedReason
              color: TahoePalette.orange
              font.family: TahoePalette.fontFamily
              font.pixelSize: 12
              wrapMode: Text.WordWrap
            }
            Text {
              textFormat: Text.PlainText
              text: "Open Store Settings →"
              color: TahoePalette.macBlue
              font.family: TahoePalette.fontFamily
              font.pixelSize: 12
              font.weight: Font.Medium
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openSettingsRequested()
              }
            }
          }
        }
      }

      // ---- 6-COLUMN METADATA STRIP (Exact Reference Image 1 Layout) ----
      Column {
        width: parent.width
        spacing: 0

        Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }

        Row {
          width: parent.width
          readonly property real cellW: Math.floor(width / 6)

          MetaCell {
            width: parent.cellW
            heading: "STARS"
            value: root.starCount > 0 ? String(root.starCount) : "—"
            glyph: root.starCount > 0 ? "★" : ""
            glyphColor: TahoePalette.yellow
            sublabel: "GitHub"
          }

          MetaCell {
            width: parent.cellW
            heading: "LOVED"
            value: root.heartCount > 0 ? String(root.heartCount) : "—"
            glyph: root.heartCount > 0 ? "♥" : ""
            glyphColor: TahoePalette.pink
            sublabel: "Marketplace"
          }

          MetaCell {
            width: parent.cellW
            heading: "CATEGORY"
            value: root.pluginCategory
            sublabel: "Omarchy"
          }

          MetaCell {
            width: parent.cellW
            heading: "DEVELOPER"
            value: root.pluginAuthor
            sublabel: "Author"
          }

          MetaCell {
            width: parent.cellW
            heading: "TYPE"
            value: root.pluginKinds
            sublabel: "Shell Plugin"
          }

          MetaCell {
            width: parent.width - parent.cellW * 5
            heading: "VERSION"
            value: root.pluginVersion
            sublabel: root.hasUpdate ? "Update Ready" : (root.isVerified ? "Verified" : "Release")
            showRightDivider: false
            clickable: root.repoUrl !== ""
            onClicked: {
              if (root.installedRow) {
                var cands = Model.versionReleaseCandidates(root.installedRow)
                var fb = Model.versionFallbackUrl(root.installedRow)
                if (cands && cands.length > 0) root.openGithubCandidates(cands, fb)
                else if (fb !== "") root.openExternalUrl(fb)
              } else if (root.catalogEntry) {
                var cCands = Model.catalogVersionReleaseCandidates(root.catalogEntry)
                var cFb = Model.catalogVersionFallbackUrl(root.catalogEntry)
                if (cCands && cCands.length > 0) root.openGithubCandidates(cCands, cFb)
                else if (cFb !== "") root.openExternalUrl(cFb)
              }
            }
          }
        }

        Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }
      }

      // ---- LARGE SCREENSHOT / PREVIEW SHOWCASE (matching Image 1 cards) ----
      Rectangle {
        visible: root.previewSource !== ""
        width: parent.width
        height: showcaseImg.status === Image.Ready && showcaseImg.implicitWidth > 0
          ? Math.max(220, Math.min(390, Math.round(width * showcaseImg.implicitHeight / showcaseImg.implicitWidth)))
          : 280
        radius: TahoePalette.cardRadius
        color: TahoePalette.light ? "#eef0f5" : "#14161a"
        border.width: 1
        border.color: TahoePalette.cardBorder
        clip: true

        Image {
          id: showcaseImg
          anchors.fill: parent
          anchors.margins: 8
          source: root.previewSource
          asynchronous: true
          cache: true
          fillMode: Image.PreserveAspectFit
          sourceSize.width: 1200
          onStatusChanged: {
            if (status !== Image.Error) return
            if (root.previewIndex === 0 && root.previewSource.indexOf(".webp") !== -1)
              root.previewUndecodable()
            root.previewIndex++
          }
        }

        Text {
          visible: showcaseImg.status === Image.Loading
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: "Loading preview…"
          color: TahoePalette.muted
          font.family: TahoePalette.fontFamily
          font.pixelSize: 13
        }
      }

      // ---- COMPATIBILITY BAR (matching "Mac" icon bar in Reference Image 1) ----
      Row {
        spacing: 8
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "󰍹"
          color: TahoePalette.secondary
          font.family: TahoePalette.iconFontFamily
          font.pixelSize: 15
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "Works on Omarchy Shell"
            + (root.isVerified ? " · Verified Marketplace Snapshot" : " · Community Plugin")
            + " · " + root.pluginId
          color: TahoePalette.secondary
          font.family: TahoePalette.fontFamily
          font.pixelSize: 12
        }
      }

      Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }

      // ---- BAR PLACEMENT SELECTOR (when installed bar-widget!) ----
      Column {
        visible: root.canMove
        width: parent.width
        spacing: 10

        Text {
          textFormat: Text.PlainText
          text: "Bar Placement"
          color: TahoePalette.foreground
          font.family: TahoePalette.fontFamily
          font.pixelSize: 15
          font.weight: Font.Bold
        }

        Flow {
          width: parent.width
          spacing: 8
          Repeater {
            model: root.barSections
            Rectangle {
              required property var modelData
              readonly property bool active: root.installedRow && root.installedRow.barSection === modelData.id
              height: 28
              width: secLbl.implicitWidth + 22
              radius: 14
              color: active ? TahoePalette.macBlue
                : (secArea.containsMouse ? TahoePalette.pillHover : TahoePalette.pillBg)
              border.width: active ? 0 : 1
              border.color: TahoePalette.pillBorder

              Text {
                id: secLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: modelData.label
                color: active ? "#ffffff" : TahoePalette.foreground
                font.family: TahoePalette.fontFamily
                font.pixelSize: 12
                font.weight: active ? Font.DemiBold : Font.Medium
              }
              MouseArea {
                id: secArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: !active && !root.isBusy
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.moveRequested(root.installedRow, modelData.id)
              }
            }
          }
        }

        Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }
      }

      // ---- DESCRIPTION + RIGHT-ALIGNED LINKS (Exact Reference Image 1 footer) ----
      Row {
        width: parent.width
        spacing: 28

        Column {
          width: parent.width - 210
          spacing: 10

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.pluginDesc !== "" ? root.pluginDesc : "No description provided for this plugin."
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 14
            lineHeight: 1.45
            wrapMode: Text.WordWrap
            renderType: Text.NativeRendering
          }

          Text {
            visible: root.installedRow && Model.updateStatus(root.installedRow) !== ""
            width: parent.width
            textFormat: Text.PlainText
            text: root.installedRow ? ("Update status: " + Model.updateStatus(root.installedRow)) : ""
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
            wrapMode: Text.WordWrap
          }

          Text {
            visible: root.catalogEntry && root.catalogEntry.verifiedCommit
            width: parent.width
            textFormat: Text.PlainText
            text: root.catalogEntry && root.catalogEntry.verifiedCommit
              ? ("Verified commit: " + Model.shortSha(root.catalogEntry.verifiedCommit)) : ""
            color: TahoePalette.muted
            font.family: TahoePalette.monoFontFamily
            font.pixelSize: 12
          }
        }

        // Right-aligned links column (matches Developer / Website / Support in Image 1)
        Column {
          width: 182
          spacing: 10

          Text {
            anchors.right: parent.right
            textFormat: Text.PlainText
            text: root.pluginAuthor
            color: TahoePalette.macBlue
            font.family: TahoePalette.fontFamily
            font.pixelSize: 13
            font.weight: Font.Medium
          }

          Item {
            visible: root.repoUrl !== ""
            anchors.right: parent.right
            width: repoLinkRow.implicitWidth
            height: repoLinkRow.implicitHeight
            Row {
              id: repoLinkRow
              spacing: 6
              Text {
                textFormat: Text.PlainText
                text: "GitHub Repository"
                color: repoLinkArea.containsMouse ? TahoePalette.macBlueHover : TahoePalette.secondary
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
              id: repoLinkArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openExternalUrl(root.repoUrl)
            }
          }

          Item {
            visible: root.repoUrl !== ""
            anchors.right: parent.right
            width: copyLinkRow.implicitWidth
            height: copyLinkRow.implicitHeight
            Row {
              id: copyLinkRow
              spacing: 6
              Text {
                textFormat: Text.PlainText
                text: "Copy Install Command"
                color: copyLinkArea.containsMouse ? TahoePalette.macBlueHover : TahoePalette.secondary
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
              id: copyLinkArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.copyTextRequested("omarchy plugin add " + root.repoUrl, "Install command copied")
            }
          }

          Item {
            visible: root.installedRow && Model.updateCompareUrl(root.installedRow) !== ""
            anchors.right: parent.right
            width: cmpLinkRow.implicitWidth
            height: cmpLinkRow.implicitHeight
            Row {
              id: cmpLinkRow
              spacing: 6
              Text {
                textFormat: Text.PlainText
                text: "Compare Changes"
                color: cmpLinkArea.containsMouse ? TahoePalette.macBlueHover : TahoePalette.secondary
                font.family: TahoePalette.fontFamily
                font.pixelSize: 13
              }
              Text {
                textFormat: Text.PlainText
                text: "󰜘"
                color: TahoePalette.secondary
                font.family: TahoePalette.iconFontFamily
                font.pixelSize: 14
              }
            }
            MouseArea {
              id: cmpLinkArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openExternalUrl(Model.updateCompareUrl(root.installedRow))
            }
          }
        }
      }
    }
  }

  OverlayScrollBar { target: scroll }
}
