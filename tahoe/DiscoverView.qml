import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Commons
import "../Model.js" as Model

// Pixel-faithful macOS Tahoe 26 App Store Discover view (matching tahoe-app-store.jpg
// and the multi-column plugin shelves in reference image 2).
Item {
  id: root

  required property var store
  property var catalog: []
  property var installedRows: []
  property bool previewsEnabled: true
  property bool catalogLoading: false
  property string catalogError: ""

  signal openPluginDetails(var entry)
  signal installPlugin(var entry)
  signal openPackagesRequested()
  signal openCategoriesRequested()
  signal openSeeAll(string title, string sortMode, string filterMode)
  signal previewUndecodable()

  // ---- Curated Plugin Collections from the live Marketplace catalog ----
  readonly property var tahoePickEntries: {
    var list = catalog || []
    if (list.length === 0) return []
    // Prefer verified plugins with previews & high hearts/stars
    var scored = []
    for (var i = 0; i < list.length; i++) {
      var e = list[i]
      var score = (e.verified ? 10000 : 0)
        + (e.thumbnail ? 2000 : 0)
        + Number(e.marketplaceHearts || 0) * 15
        + Number(e.stars || 0) * 3
      scored.push({ entry: e, score: score })
    }
    scored.sort(function(a, b) { return b.score - a.score })
    var out = []
    for (var j = 0; j < Math.min(9, scored.length); j++) out.push(scored[j].entry)
    return out
  }

  readonly property var recentEntries: {
    var list = Model.sortCatalog(catalog || [], Model.CATALOG_SORT_RECENTLY_ADDED)
    return list.slice(0, 9)
  }

  readonly property var lovedEntries: {
    var list = Model.sortCatalog(catalog || [], Model.CATALOG_SORT_HEARTS)
    return list.slice(0, 9)
  }

  readonly property var starredEntries: {
    var list = Model.sortCatalog(catalog || [], Model.CATALOG_SORT_STARS)
    return list.slice(0, 9)
  }

  // Hero carousel: slide 0 is the authentic macOS Tahoe 26 Liquid Glass showcase,
  // slides 1..3 spotlight top verified community plugins with live previews.
  property int heroIndex: 0
  readonly property var heroSlides: {
    var slides = [{
      isShowcase: true,
      eyebrow: "MAJOR UPDATE",
      title: "See what’s\nnew in\nOmarchy Plugins",
      subtitle: "A gorgeous new look,\nsupercharged Plugins\nand Packages.",
      image: Qt.resolvedUrl("../assets/tahoe-hero.jpg"),
      entry: null
    }]
    var picks = tahoePickEntries
    for (var i = 0; i < Math.min(3, picks.length); i++) {
      var e = picks[i]
      slides.push({
        isShowcase: false,
        eyebrow: e.verified ? "VERIFIED SPOTLIGHT" : "FEATURED PLUGIN",
        title: String(e.name || ""),
        subtitle: String(e.description || ""),
        image: previewsEnabled && e.thumbnail ? e.thumbnail : Qt.resolvedUrl("../assets/tahoe-hero.jpg"),
        entry: e
      })
    }
    return slides
  }
  readonly property var currentHero: heroSlides[Math.min(heroIndex, Math.max(0, heroSlides.length - 1))]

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

  // Reusable macOS App Store 3-column shelf component
  component PluginShelf: Column {
    id: shelf
    property string heading: ""
    property var entries: []
    property string seeAllSort: Model.CATALOG_SORT_HEARTS
    property string seeAllFilter: "all"

    width: parent.width
    spacing: 12

    // Top hairline divider
    Rectangle {
      width: parent.width
      height: 1
      color: TahoePalette.hairline
    }

    Item {
      width: parent.width
      height: 28

      Text {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: shelf.heading
        color: TahoePalette.foreground
        font.family: TahoePalette.fontFamily
        font.pixelSize: 19
        font.weight: Font.Bold
        renderType: Text.NativeRendering
      }

      Text {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: "See All"
        color: seeAllMouse.containsMouse ? TahoePalette.macBlueHover : TahoePalette.macBlue
        font.family: TahoePalette.fontFamily
        font.pixelSize: 14
        font.weight: Font.Medium
        renderType: Text.NativeRendering

        MouseArea {
          id: seeAllMouse
          anchors.fill: parent
          anchors.margins: -6
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.openSeeAll(shelf.heading, shelf.seeAllSort, shelf.seeAllFilter)
        }
      }
    }

    Grid {
      id: shelfGrid
      width: parent.width
      columns: width >= 720 ? 3 : (width >= 460 ? 2 : 1)
      columnSpacing: 22
      rowSpacing: 0

      Repeater {
        model: shelf.entries

        AppStoreRowCard {
          required property var modelData
          required property int index
          width: Math.floor((shelfGrid.width - (shelfGrid.columns - 1) * shelfGrid.columnSpacing) / shelfGrid.columns)
          title: String(modelData.name || "")
          subtitle: String(modelData.category || "Plugin")
            + (modelData.marketplaceHearts > 0 ? " · ♥ " + modelData.marketplaceHearts
               : (modelData.stars > 0 ? " · ★ " + modelData.stars : ""))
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
          subActionCaption: modelData.installed ? "" : (modelData.verified ? "Verified" : "Community")
          showDivider: index < shelf.entries.length - shelfGrid.columns
          onOpened: root.openPluginDetails(modelData)
          onActionTriggered: root.triggerRowAction(modelData)
          onPreviewUndecodable: root.previewUndecodable()
        }
      }
    }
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
      spacing: 20

      // ---- Page Header: "Discover" ----
      Item {
        width: parent.width
        height: 40

        Text {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "Discover"
          color: TahoePalette.foreground
          font.family: TahoePalette.fontFamily
          font.pixelSize: 30
          font.weight: Font.Bold
          renderType: Text.NativeRendering
        }

        // Subtle live catalog count / loading indicator on top right
        Text {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.catalogLoading ? "Refreshing catalog…"
            : (root.catalog.length > 0 ? root.catalog.length + " Plugins" : "")
          color: TahoePalette.muted
          font.family: TahoePalette.fontFamily
          font.pixelSize: 12
          renderType: Text.NativeRendering
        }
      }

      // ---- HERO BANNER CARD (exact Tahoe 26 Liquid Glass proportion) ----
      Rectangle {
        id: heroCard
        width: parent.width
        height: Math.max(250, Math.min(310, Math.round(width * 0.36)))
        radius: TahoePalette.cardRadius
        color: "#1c2a3a"
        clip: true

        // Right-side visual canvas (Tahoe blue wave or featured plugin preview)
        Item {
          id: heroArtContainer
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          anchors.right: parent.right
          width: Math.round(parent.width * 0.67)

          Image {
            id: heroImg
            anchors.fill: parent
            source: root.currentHero ? root.currentHero.image : Qt.resolvedUrl("../assets/tahoe-hero.jpg")
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
          }

          // Fallback blue Tahoe gradient if image still loading
          Rectangle {
            anchors.fill: parent
            visible: heroImg.status !== Image.Ready
            gradient: Gradient {
              orientation: Gradient.Horizontal
              GradientStop { position: 0.0; color: "#2b5aa0" }
              GradientStop { position: 0.5; color: "#1565d8" }
              GradientStop { position: 1.0; color: "#0b2e6e" }
            }
          }

          // Center circular translucent blue play/explore button (signature Tahoe hero visual)
          Rectangle {
            anchors.centerIn: parent
            width: 56
            height: 56
            radius: 28
            color: heroMouse.containsMouse ? Qt.rgba(10/255, 102/255, 224/255, 0.92)
              : Qt.rgba(16/255, 86/255, 198/255, 0.84)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.25)
            Behavior on color { ColorAnimation { duration: Style.duration(130) } }

            Text {
              anchors.centerIn: parent
              anchors.horizontalCenterOffset: 2
              textFormat: Text.PlainText
              text: "▶"
              color: "#ffffff"
              font.pixelSize: 18
              renderType: Text.NativeRendering
            }
          }
        }

        // Left frosted blue-slate editorial panel (exact 33-36% split from tahoe-app-store.jpg)
        Rectangle {
          id: heroLeftPanel
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          width: Math.round(parent.width * 0.36)
          gradient: Gradient {
            GradientStop { position: 0.0; color: "#2c3c4c" }
            GradientStop { position: 0.55; color: "#253445" }
            GradientStop { position: 1.0; color: "#1c2836" }
          }

          // Subtle luminous vertical edge highlight
          Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: Qt.rgba(1, 1, 1, 0.08)
          }

          Item {
            anchors.fill: parent
            anchors.margins: 22

            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.topMargin: 12
              spacing: 8

              Text {
                textFormat: Text.PlainText
                text: root.currentHero ? root.currentHero.eyebrow : "MAJOR UPDATE"
                color: Qt.rgba(1, 1, 1, 0.72)
                font.family: TahoePalette.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 0.8
                renderType: Text.NativeRendering
              }

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: root.currentHero ? root.currentHero.title : "See what’s\nnew in\nOmarchy Plugins"
                color: "#ffffff"
                font.family: TahoePalette.fontFamily
                font.pixelSize: 21
                font.weight: Font.Bold
                lineHeight: 1.12
                maximumLineCount: 3
                elide: Text.ElideRight
                wrapMode: Text.WordWrap
                renderType: Text.NativeRendering
              }
            }

            Text {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              textFormat: Text.PlainText
              text: root.currentHero ? root.currentHero.subtitle : ""
              color: Qt.rgba(1, 1, 1, 0.82)
              font.family: TahoePalette.fontFamily
              font.pixelSize: 12
              lineHeight: 1.28
              maximumLineCount: 3
              elide: Text.ElideRight
              wrapMode: Text.WordWrap
              renderType: Text.NativeRendering
            }
          }
        }

        // Rounded outer glass border overlay
        Rectangle {
          anchors.fill: parent
          radius: TahoePalette.cardRadius
          color: "transparent"
          border.width: 1
          border.color: Qt.rgba(1, 1, 1, 0.12)
        }

        MouseArea {
          id: heroMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (root.currentHero && root.currentHero.entry) {
              root.openPluginDetails(root.currentHero.entry)
            } else {
              root.openSeeAll("Plugins That Look Great on macOS Tahoe", Model.CATALOG_SORT_HEARTS, "verified")
            }
          }
        }

        // Carousel previous/next chevrons on hover
        Rectangle {
          visible: root.heroSlides.length > 1 && (heroMouse.containsMouse || prevBtnMouse.containsMouse)
          anchors.left: parent.left
          anchors.leftMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          width: 30; height: 30; radius: 15
          color: Qt.rgba(0, 0, 0, 0.48)
          border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "‹"
            color: "#ffffff"
            font.pixelSize: 18
            font.weight: Font.Bold
          }
          MouseArea {
            id: prevBtnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.heroIndex = (root.heroIndex - 1 + root.heroSlides.length) % root.heroSlides.length
          }
        }

        Rectangle {
          visible: root.heroSlides.length > 1 && (heroMouse.containsMouse || nextBtnMouse.containsMouse)
          anchors.right: parent.right
          anchors.rightMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          width: 30; height: 30; radius: 15
          color: Qt.rgba(0, 0, 0, 0.48)
          border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "›"
            color: "#ffffff"
            font.pixelSize: 18
            font.weight: Font.Bold
          }
          MouseArea {
            id: nextBtnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.heroIndex = (root.heroIndex + 1) % root.heroSlides.length
          }
        }

        // Subtle pagination dots at bottom right
        Row {
          visible: root.heroSlides.length > 1
          anchors.right: parent.right
          anchors.rightMargin: 14
          anchors.bottom: parent.bottom
          anchors.bottomMargin: 12
          spacing: 6
          Repeater {
            model: root.heroSlides.length
            Rectangle {
              required property int index
              width: index === root.heroIndex ? 16 : 6
              height: 6
              radius: 3
              color: index === root.heroIndex ? "#ffffff" : Qt.rgba(1, 1, 1, 0.42)
              Behavior on width { NumberAnimation { duration: Style.duration(150) } }
            }
          }
        }
      }

      // ---- TWO SIDE-BY-SIDE EDITORIAL CARDS (exact tahoe-app-store.jpg layout) ----
      Row {
        width: parent.width
        spacing: 16

        // Left Editorial Card: Packages & AUR
        Rectangle {
          id: packagesPromoCard
          width: Math.floor((parent.width - 16) / 2)
          height: 170
          radius: TahoePalette.cardRadius
          color: leftCardMouse.containsMouse ? TahoePalette.cardHover : TahoePalette.cardBackground
          border.width: 1
          border.color: TahoePalette.cardBorder
          Behavior on color { ColorAnimation { duration: Style.duration(120) } }

          Column {
            anchors.left: parent.left
            anchors.leftMargin: 22
            anchors.right: leftBadgeWrap.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Text {
              textFormat: Text.PlainText
              text: "GET STARTED"
              color: TahoePalette.muted
              font.family: TahoePalette.fontFamily
              font.pixelSize: 10
              font.weight: Font.Bold
              font.letterSpacing: 0.7
              renderType: Text.NativeRendering
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: "Packages & AUR\nis your new home"
              color: TahoePalette.foreground
              font.family: TahoePalette.fontFamily
              font.pixelSize: 17
              font.weight: Font.Bold
              lineHeight: 1.16
              maximumLineCount: 3
              elide: Text.ElideRight
              wrapMode: Text.WordWrap
              renderType: Text.NativeRendering
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: "Install Arch & AUR packages\nwith yay — all right here."
              color: TahoePalette.secondary
              font.family: TahoePalette.fontFamily
              font.pixelSize: 12
              lineHeight: 1.28
              maximumLineCount: 2
              elide: Text.ElideRight
              wrapMode: Text.WordWrap
              renderType: Text.NativeRendering
            }
          }

          // Circular dark badge holding coral-red glossy squircle icon (matches Apple Games badge in tahoe-app-store.jpg)
          Rectangle {
            id: leftBadgeWrap
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            width: 118
            height: 118
            radius: 59
            color: TahoePalette.light ? "#251418" : "#170b0d"
            border.width: 1
            border.color: Qt.rgba(255/255, 80/255, 70/255, 0.22)

            Rectangle {
              anchors.centerIn: parent
              width: 74
              height: 74
              radius: 18
              gradient: Gradient {
                GradientStop { position: 0.0; color: "#ff7866" }
                GradientStop { position: 1.0; color: "#ff3b30" }
              }
              border.width: 1
              border.color: Qt.rgba(1, 1, 1, 0.25)

              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: "󰏖"
                color: "#ffffff"
                font.family: TahoePalette.iconFontFamily
                font.pixelSize: 38
                renderType: Text.NativeRendering
              }
            }
          }

          MouseArea {
            id: leftCardMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openPackagesRequested()
          }
        }

        // Right Editorial Card: Welcome to the Plugin Store!
        Rectangle {
          id: welcomePromoCard
          width: parent.width - packagesPromoCard.width - 16
          height: 170
          radius: TahoePalette.cardRadius
          color: rightCardMouse.containsMouse ? TahoePalette.cardHover : TahoePalette.cardBackground
          border.width: 1
          border.color: TahoePalette.cardBorder
          Behavior on color { ColorAnimation { duration: Style.duration(120) } }

          Column {
            anchors.left: parent.left
            anchors.leftMargin: 22
            anchors.right: rightBadgeWrap.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Text {
              textFormat: Text.PlainText
              text: "FROM THE EDITORS"
              color: TahoePalette.muted
              font.family: TahoePalette.fontFamily
              font.pixelSize: 10
              font.weight: Font.Bold
              font.letterSpacing: 0.7
              renderType: Text.NativeRendering
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: "Welcome to the\nPlugin Store!"
              color: TahoePalette.foreground
              font.family: TahoePalette.fontFamily
              font.pixelSize: 17
              font.weight: Font.Bold
              lineHeight: 1.16
              maximumLineCount: 3
              elide: Text.ElideRight
              wrapMode: Text.WordWrap
              renderType: Text.NativeRendering
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: "Take a tour and find your\nnext favourite plugin."
              color: TahoePalette.secondary
              font.family: TahoePalette.fontFamily
              font.pixelSize: 12
              lineHeight: 1.28
              maximumLineCount: 2
              elide: Text.ElideRight
              wrapMode: Text.WordWrap
              renderType: Text.NativeRendering
            }
          }

          // Circular blue Mac App Store disc (exact match to tahoe-app-store.jpg right card!)
          Item {
            id: rightBadgeWrap
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            width: 118
            height: 118

            Item {
              id: storeCircleSource
              anchors.fill: parent
              visible: false
              layer.enabled: true
              Image {
                anchors.centerIn: parent
                width: parent.width * 1.34
                height: parent.height * 1.34
                source: Qt.resolvedUrl("../assets/app-store-light.png")
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 320
                sourceSize.height: 320
                smooth: true
              }
            }

            Rectangle {
              id: storeCircleMask
              anchors.fill: parent
              radius: 59
              visible: false
              layer.enabled: true
            }

            MultiEffect {
              anchors.fill: parent
              source: storeCircleSource
              maskEnabled: true
              maskSource: storeCircleMask
              maskThresholdMin: 0.5
              maskSpreadAtMin: 1.0
            }
          }

          MouseArea {
            id: rightCardMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openCategoriesRequested()
          }
        }
      }

      // ---- Loading / Error placeholder when catalog hasn't arrived yet ----
      Rectangle {
        visible: root.catalog.length === 0
        width: parent.width
        height: 120
        radius: TahoePalette.cardRadius
        color: TahoePalette.cardBackground
        border.width: 1
        border.color: TahoePalette.cardBorder

        Column {
          anchors.centerIn: parent
          spacing: 8
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: root.catalogLoading ? "Loading Omarchy Plugin Marketplace…"
              : (root.catalogError !== "" ? root.catalogError : "No plugins loaded yet")
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 14
            renderType: Text.NativeRendering
          }
          GetPillButton {
            visible: !root.catalogLoading
            anchors.horizontalCenter: parent.horizontalCenter
            label: "RETRY"
            variant: "primary"
            onClicked: root.store.loadCatalog(true)
          }
        }
      }

      // ---- SHELF 1: exact title from tahoe-app-store.jpg with "Plugins" instead of "Apps" ----
      PluginShelf {
        visible: root.tahoePickEntries.length > 0
        heading: "Plugins That Look Great on macOS Tahoe"
        entries: root.tahoePickEntries
        seeAllSort: Model.CATALOG_SORT_HEARTS
        seeAllFilter: "verified"
      }

      // ---- SHELF 2: exact title from reference image 2 with "Plugins" instead of "Apps" ----
      PluginShelf {
        visible: root.recentEntries.length > 0
        heading: "Great New Plugins and Updates"
        entries: root.recentEntries
        seeAllSort: Model.CATALOG_SORT_RECENTLY_ADDED
        seeAllFilter: "all"
      }

      // ---- SHELF 3: Most Loved ----
      PluginShelf {
        visible: root.lovedEntries.length > 0
        heading: "Most Loved Plugins"
        entries: root.lovedEntries
        seeAllSort: Model.CATALOG_SORT_HEARTS
        seeAllFilter: "all"
      }

      // ---- SHELF 4: Top Starred ----
      PluginShelf {
        visible: root.starredEntries.length > 0
        heading: "Top Starred on GitHub"
        entries: root.starredEntries
        seeAllSort: Model.CATALOG_SORT_STARS
        seeAllFilter: "all"
      }
    }
  }

  OverlayScrollBar { target: scroll }
}
