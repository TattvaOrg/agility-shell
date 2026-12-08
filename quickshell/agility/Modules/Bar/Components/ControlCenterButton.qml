import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

Rectangle {
    id: root

    property var notificationService: null
    property var controlCenterWidget: null
    property bool isHovered: mouseArea.containsMouse
    property bool isPressed: mouseArea.pressed
    readonly property bool isActive: AppState.isWidgetOpen("controlCenter")

    implicitHeight: SettingsService.barWidgetHeight
    implicitWidth: height
    width: implicitWidth
    height: implicitHeight
    Layout.preferredHeight: implicitHeight
    Layout.preferredWidth: implicitWidth
    Layout.alignment: Qt.AlignVCenter
    color: Theme.isLiquidGlass
        ? (root.isHovered && !root.isActive ? (Theme.isLightBar ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.09)) : "transparent")
        : (isActive ? (Theme.isLightBar ? Theme.barBgTertiary : Theme.bgAccent) : (isHovered ? Theme.barBgSecondary : "transparent"))
    radius: DisplayProfileService.gameModeActive ? 0 : height / 2
    visible: true
    scale: DisplayProfileService.gameModeActive ? 1 : (isPressed ? 0.92 : (isHovered ? 1.05 : 1))

    // Authentic Liquid Glass Active Capsule
    BorderImage {
        id: liquidActiveBorderImg
        anchors.fill: parent
        anchors.margins: -1
        source: Theme.isDark
            ? Qt.resolvedUrl("../../../assets/mac-tab-active-dark.png")
            : Qt.resolvedUrl("../../../assets/mac-tab-active-light.png")
        border { left: 18; top: 14; right: 18; bottom: 14 }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        opacity: (Theme.isLiquidGlass && (root.isActive || root.isPressed)) ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
        }
    }

    SvgIcon {
        id: tuneIcon

        anchors.centerIn: parent
        icon: Theme.isLiquidGlass ? "mac-control-center" : "tune"
        iconColor: root.isActive ? (Theme.isLightBar ? Theme.barFg : (Theme.isLiquidGlass ? "#FFFFFF" : Theme.accent)) : Theme.barFg
        iconSize: Theme.isLiquidGlass ? Constants.sizeLg + 2 : Constants.sizeLg
        flat: true

        Behavior on iconColor {
            ColorAnimation {
                duration: Constants.animFast
            }

        }

    }

    Timer {
        id: hoverTimer

        interval: 160
        repeat: false
        onTriggered: {
            if (SettingsService.barOpenOnHover && root.isHovered && !root.isActive) {
                AppState.openWidget("controlCenter");
            }
        }
    }

    MouseArea {
        id: mouseArea

        z: 10
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: {
            if (SettingsService.barOpenOnHover)
                hoverTimer.restart();
        }
        onExited: {
            hoverTimer.stop();
        }
        onClicked: {
            hoverTimer.stop();
            AppState.toggleWidget("controlCenter");
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Constants.animFast
        }

    }

    Behavior on scale {
        NumberAnimation {
            duration: Constants.animFast
            easing.type: Easing.OutBack
        }

    }

}
