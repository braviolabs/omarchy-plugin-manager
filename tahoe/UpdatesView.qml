import QtQuick
import qs.Commons
import "../Model.js" as Model

// Authentic macOS App Store "Updates" tab combining Omarchy Plugin updates
// and Arch/Omarchy/AUR Package updates in one clean screen.
Item {
  id: root

  required property var store
  required property var pkgStore
  property var installedRows: []
  property var catalog: []
  property bool previewsEnabled: true

  signal openPluginDetails(var row, var catalogEntry)
  signal openPackageDetails(var pkg)
  signal previewUndecodable()

  readonly property var outdatedPlugins: {
    var rows = installedRows || []
    var out = []
    for (var i = 0; i < rows.length; i++) {
      if (rows[i].behind === true) out.push(rows[i])
    }
    return out
  }

  readonly property int totalUpdates: outdatedPlugins.length + (pkgStore ? pkgStore.updatesTotalCount : 0)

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

      // Header
      Item {
        width: parent.width
        height: 40

        Text {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "Updates"
          color: TahoePalette.foreground
          font.family: TahoePalette.fontFamily
          font.pixelSize: 30
          font.weight: Font.Bold
          renderType: Text.NativeRendering
        }

        Row {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          GetPillButton {
            visible: root.store.bulkUpdatableCount > 0
            label: "UPDATE ALL PLUGINS"
            variant: "primary"
            pillHeight: 28
            busy: root.store.busy
            onClicked: root.store.askBulkUpdate()
          }

          GetPillButton {
            label: "CHECK AGAIN"
            iconGlyph: "󰑐"
            variant: "subtle"
            pillHeight: 28
            busy: root.store.checkingUpdates || root.pkgStore.updatesLoading
            onClicked: {
              root.store.checkUpdates()
              root.pkgStore.checkUpdates(true)
            }
          }
        }
      }

      // All Up to Date Empty State
      Rectangle {
        visible: root.totalUpdates === 0 && !root.store.checkingUpdates && !root.pkgStore.updatesLoading
        width: parent.width
        height: 170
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
            text: "󰄬"
            color: TahoePalette.green
            font.family: TahoePalette.iconFontFamily
            font.pixelSize: 34
          }
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: "All Plugins and Packages Are Up to Date"
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 17
            font.weight: Font.Bold
          }
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: root.pkgStore.omarchyVersion !== ""
              ? ("Omarchy " + root.pkgStore.omarchyVersion + " · Verified plugin & package updates checked")
              : "Every installed plugin, Arch repository package, and AUR package is current."
            color: TahoePalette.secondary
            font.family: TahoePalette.fontFamily
            font.pixelSize: 12
          }
        }
      }

      // ---- SECTION 1: PLUGIN UPDATES ----
      Column {
        visible: root.outdatedPlugins.length > 0
        width: parent.width
        spacing: 10

        Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }

        Item {
          width: parent.width
          height: 26
          Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: "Plugin Updates (" + root.outdatedPlugins.length + ")"
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 18
            font.weight: Font.Bold
          }
        }

        Column {
          width: parent.width
          spacing: 0

          Repeater {
            model: root.outdatedPlugins

            AppStoreRowCard {
              required property var modelData
              required property int index
              readonly property var catEntry: Model.findRow(root.catalog || [], modelData.id)
              width: parent.width
              title: String(modelData.name || "")
              subtitle: Model.updateStatus(modelData) || "Update available"
              badgeText: modelData.pinnedEligible ? "VERIFIED" : "UNVERIFIED"
              badgeColor: modelData.pinnedEligible ? TahoePalette.macBlue : TahoePalette.orange
              imageSource: root.previewsEnabled && catEntry && catEntry.thumbnail ? String(catEntry.thumbnail) : ""
              fallbackSources: Model.installedPreviewCandidates(modelData, catEntry, root.previewsEnabled)
              initials: catEntry && catEntry.initials ? String(catEntry.initials)
                : String(modelData.name || "PL").slice(0, 2).toUpperCase()
              accentColor: catEntry && catEntry.accent ? Model.accentColor(catEntry.accent) : TahoePalette.macBlue
              previewsEnabled: root.previewsEnabled
              actionLabel: modelData.pinnedEligible ? "UPDATE" : "VIEW"
              actionVariant: modelData.pinnedEligible ? "shelf" : "subtle"
              actionBusy: root.store.busy && root.store.busyRowId === modelData.id
              showDivider: index < root.outdatedPlugins.length - 1
              onOpened: root.openPluginDetails(modelData, catEntry)
              onActionTriggered: {
                if (modelData.pinnedEligible) root.store.startUpdate(modelData)
                else root.openPluginDetails(modelData, catEntry)
              }
              onPreviewUndecodable: root.previewUndecodable()
            }
          }
        }
      }

      // ---- SECTION 2: PACKAGE & AUR UPDATES ----
      Column {
        visible: root.pkgStore.updatesTotalCount > 0
        width: parent.width
        spacing: 10

        Rectangle { width: parent.width; height: 1; color: TahoePalette.hairline }

        Item {
          width: parent.width
          height: 30
          Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: "Package & AUR Updates (" + root.pkgStore.updatesTotalCount + ")"
            color: TahoePalette.foreground
            font.family: TahoePalette.fontFamily
            font.pixelSize: 18
            font.weight: Font.Bold
          }
          GetPillButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: "UPDATE SYSTEM"
            variant: "primary"
            pillHeight: 26
            onClicked: root.pkgStore.launchSystemUpdate()
          }
        }

        Column {
          width: parent.width
          spacing: 0
          Repeater {
            model: (root.pkgStore.repoUpdates || []).concat(root.pkgStore.aurUpdates || [])
            AppStoreRowCard {
              required property var modelData
              required property int index
              readonly property int listLen: (root.pkgStore.repoUpdates || []).length + (root.pkgStore.aurUpdates || []).length
              width: parent.width
              title: String(modelData.name || "")
              subtitle: String(modelData.oldVersion || "") + " → " + String(modelData.newVersion || "")
              badgeText: modelData.source === "aur" ? "AUR" : "REPO"
              badgeColor: modelData.source === "aur" ? TahoePalette.orange : TahoePalette.macBlue
              initials: String(modelData.initials || "PK")
              accentColor: modelData.accent || TahoePalette.macBlue
              previewsEnabled: false
              actionLabel: "UPDATE"
              actionVariant: "shelf"
              showDivider: index < listLen - 1
              onOpened: root.openPackageDetails(modelData)
              onActionTriggered: {
                if (modelData.source === "aur") root.pkgStore.updatePackage(modelData)
                else root.pkgStore.launchSystemUpdate()
              }
            }
          }
        }
      }
    }
  }

  OverlayScrollBar { target: scroll }
}
