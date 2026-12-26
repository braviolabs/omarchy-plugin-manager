pragma Singleton

import QtQuick
import qs.Commons
import qs.Commons as Commons

// Authentic macOS Tahoe 26 App Store design tokens (Liquid Glass Dark Mode
// primary matching tahoe-app-store.jpg, plus crisp Light Mode adaptation
// matching the macOS App Store light reference).
QtObject {
  id: palette

  readonly property var theme: Commons.ShellColor || Commons.Color

  // Optional live override ("", "dark", "light") for Settings & testing
  property string modeOverride: ""

  readonly property color rawBg: theme && theme.popups && theme.popups.background
    ? theme.popups.background : "#1e1f22"
  readonly property real rawBgLum: 0.2126 * rawBg.r + 0.7152 * rawBg.g + 0.0722 * rawBg.b
  readonly property bool light: modeOverride === "light" ? true
    : modeOverride === "dark" ? false
    : rawBgLum > 0.45

  // ---- macOS Tahoe App Store Surfaces (sampled from tahoe-app-store.jpg) ----
  readonly property color windowBackground: light ? "#ffffff" : "#1f2024"
  readonly property color contentBackground: windowBackground

  // Floating Liquid Glass Sidebar (inset rounded card on the left)
  readonly property color sidebarTop: light ? "#f3f4f8" : "#282a30"
  readonly property color sidebarBottom: light ? "#eceef4" : "#1d1f24"
  readonly property color sidebarBorder: light ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.14)
  readonly property color sidebarInnerHighlight: light ? Qt.rgba(1, 1, 1, 0.70) : Qt.rgba(1, 1, 1, 0.07)
  readonly property color sidebarActivePill: light ? Qt.rgba(0, 0, 0, 0.075) : Qt.rgba(0, 0, 0, 0.30)
  readonly property color sidebarActiveBorder: light ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.06)
  readonly property color sidebarHoverPill: light ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.055)

  // Editorial & Content Cards
  readonly property color cardBackground: light ? "#f5f5f7" : "#2c2d31"
  readonly property color cardHover: light ? "#eceef2" : "#33353a"
  readonly property color cardElevated: light ? "#ffffff" : "#32343a"
  readonly property color cardBorder: light ? Qt.rgba(0, 0, 0, 0.07) : Qt.rgba(1, 1, 1, 0.075)

  // Search Pill (inside floating Tahoe sidebar)
  readonly property color searchFill: light ? Qt.rgba(0, 0, 0, 0.065) : Qt.rgba(1, 1, 1, 0.10)
  readonly property color searchFocusFill: light ? Qt.rgba(0, 0, 0, 0.085) : Qt.rgba(1, 1, 1, 0.13)
  readonly property color searchBorder: light ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.08)

  // Text & Dividers
  readonly property color foreground: light ? "#1d1d1f" : "#f5f5f7"
  readonly property color secondary: light ? Qt.rgba(0, 0, 0, 0.58) : Qt.rgba(1, 1, 1, 0.62)
  readonly property color muted: light ? Qt.rgba(0, 0, 0, 0.42) : Qt.rgba(1, 1, 1, 0.42)
  readonly property color hairline: light ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.095)
  readonly property color subtleDivider: light ? Qt.rgba(0, 0, 0, 0.065) : Qt.rgba(1, 1, 1, 0.075)

  // macOS Accent & Pill Colors
  readonly property color macBlue: light ? "#007aff" : "#0a84ff"
  readonly property color macBlueHover: light ? "#0066dc" : "#2a94ff"
  readonly property color macBluePressed: light ? "#0056bd" : "#006ee6"

  // Shelf GET button (subtle frosted pill with bold macOS blue label)
  readonly property color getPillBg: light ? "#f0f1f6" : Qt.rgba(1, 1, 1, 0.11)
  readonly property color getPillHover: light ? "#e4e6ee" : Qt.rgba(1, 1, 1, 0.17)
  readonly property color getPillText: macBlue

  // Segmented / Filter pills
  readonly property color pillBg: light ? Qt.rgba(0, 0, 0, 0.055) : Qt.rgba(1, 1, 1, 0.08)
  readonly property color pillHover: light ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.13)
  readonly property color pillBorder: light ? Qt.rgba(0, 0, 0, 0.09) : Qt.rgba(1, 1, 1, 0.11)
  readonly property color switchOffTrack: light ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.20)

  // Semantic accents
  readonly property color green: light ? "#28cd41" : "#30d158"
  readonly property color orange: light ? "#ff9500" : "#ff9f0a"
  readonly property color red: light ? "#ff3b30" : "#ff453a"
  readonly property color yellow: light ? "#ffcc00" : "#ffd60a"
  readonly property color purple: light ? "#af52de" : "#bf5af2"
  readonly property color pink: light ? "#ff2d55" : "#ff375f"
  readonly property color cyan: light ? "#32ade6" : "#64d2ff"

  // Typography (matching Finder & System Settings on Omarchy)
  readonly property string fontFamily: "Adwaita Sans"
  readonly property string monoFontFamily: Style.font.family
  readonly property string iconFontFamily: Style.font.family

  // Radii
  readonly property int sidebarRadius: 14
  readonly property int cardRadius: 14
  readonly property int smallCardRadius: 10
  readonly property int pillRadius: 999

  function shade(alpha) {
    return light ? Qt.rgba(0, 0, 0, alpha) : Qt.rgba(1, 1, 1, alpha)
  }

  function tint(colour, alpha) {
    return Qt.rgba(colour.r, colour.g, colour.b, alpha)
  }
}
