import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

Rectangle {
    id: root

    readonly property bool isActive: AppState.isWidgetOpen("clock")
    readonly property bool isHovered: clockMouseArea.containsMouse
    readonly property bool isPressed: clockMouseArea.pressed

    radius: height / 2
    color: Theme.isLiquidGlass && isHovered && !isActive
        ? (Theme.isLightBar ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.09))
        : "transparent"

    implicitWidth: mainLayout.implicitWidth + (Theme.isLiquidGlass ? 16 : 0)
    implicitHeight: Math.max(SettingsService.barWidgetHeight, mainLayout.implicitHeight + 4)
    width: implicitWidth
    height: implicitHeight

    BorderImage {
        id: liquidActiveBorderImg
        anchors.fill: parent
        anchors.margins: -2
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

    RowLayout {
        id: mainLayout

        anchors.centerIn: parent
        spacing: 0

        ThemedText {
            id: baseTimeText

            text: {
                const t = SystemInfoService.currentTime;
                if (SettingsService.clock24h)
                    return Qt.formatDateTime(t, "HH:mm");

                const h = t.getHours() % 12 || 12;
                const m = t.getMinutes().toString().padStart(2, "0");
                return h + ":" + m;
            }
            font.bold: true
            color: Theme.barFg
        }

        ThemedText {
            id: secondsText

            text: Qt.formatDateTime(SystemInfoService.currentTime, ":ss")
            font.bold: true
            color: Theme.barMuted
            opacity: SettingsService.clockSeconds ? 1 : 0
            Layout.preferredWidth: SettingsService.clockSeconds ? implicitWidth : 0
            clip: true

            Behavior on Layout.preferredWidth {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutQuint
                }

            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Constants.animNormal
                }

            }

        }

        ThemedText {
            id: apText

            text: " " + (SystemInfoService.currentTime.getHours() >= 12 ? "PM" : "AM")
            font.bold: true
            color: Theme.isLightBar ? Theme.barFg : Theme.accent
            visible: !SettingsService.clock24h
        }

        Item {
            Layout.preferredWidth: SettingsService.clockShowDate ? Constants.sizeXs : 0

            Behavior on Layout.preferredWidth {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutQuint
                }

            }

        }

        ThemedText {
            text: ""
            opacity: SettingsService.clockShowDate ? 1 : 0
            Layout.preferredWidth: SettingsService.clockShowDate ? implicitWidth : 0
            clip: true
            customSize: Constants.sizeXs - 2
            color: Theme.barMuted

            Behavior on Layout.preferredWidth {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutQuint
                }

            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Constants.animNormal
                }

            }

        }

        Item {
            Layout.preferredWidth: SettingsService.clockShowDate ? Constants.sizeXs : 0

            Behavior on Layout.preferredWidth {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutQuint
                }

            }

        }

        ThemedText {
            id: dateText

            text: Qt.formatDateTime(SystemInfoService.currentTime, "ddd, d MMM")
            color: Theme.barMuted
            font.bold: true
            opacity: SettingsService.clockShowDate ? 1 : 0
            Layout.preferredWidth: SettingsService.clockShowDate ? implicitWidth : 0
            clip: true

            Behavior on Layout.preferredWidth {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutQuint
                }

            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Constants.animNormal
                }

            }

        }

    }

    Timer {
        id: hoverTimer

        interval: 160
        repeat: false
        onTriggered: {
            if (SettingsService.barOpenOnHover && clockMouseArea.containsMouse && !AppState.isWidgetOpen("clock")) {
                AppState.openWidget("clock");
            }
        }
    }

    MouseArea {
        id: clockMouseArea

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
            AppState.toggleWidget("clock");
        }
    }

}
