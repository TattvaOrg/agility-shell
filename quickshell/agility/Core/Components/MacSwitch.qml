import Qt5Compat.GraphicalEffects
import QtQuick
import Quickshell
import qs.Core
import qs.Core.Services

Item {
    id: root

    property bool checked: false
    property bool enabled: true
    property color activeColor: Theme.isLiquidGlass ? "#1694F3" : "#007AFF" // Apple System Blue

    signal toggled(bool checked)

    implicitWidth: 46
    implicitHeight: 26

    opacity: root.enabled ? 1.0 : 0.45

    // ─── LIQUID GLASS MODE (Authentic Apple Liquid Glass Button Asset) ───
    Item {
        id: liquidGlassContainer
        anchors.centerIn: parent
        width: 49
        height: 38
        visible: Theme.isLiquidGlass
        scale: mouseArea.pressed ? 0.96 : 1.0

        Behavior on scale {
            NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
        }

        Image {
            id: liquidOffImg
            anchors.fill: parent
            source: Theme.isDark
                ? Qt.resolvedUrl("../../assets/toggle-liquid-off.png")
                : Qt.resolvedUrl("../../assets/toggle-liquid-off-light.png")
            fillMode: Image.PreserveAspectFit
            opacity: root.checked ? 0.0 : 1.0
            Behavior on opacity {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }

        Image {
            id: liquidOnImg
            anchors.fill: parent
            source: Theme.isDark
                ? Qt.resolvedUrl("../../assets/toggle-liquid-on.png")
                : Qt.resolvedUrl("../../assets/toggle-liquid-on-light.png")
            fillMode: Image.PreserveAspectFit
            opacity: root.checked ? 1.0 : 0.0
            Behavior on opacity {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }
    }

    // ─── STANDARD MODE (Classic macOS Toggle: Blue When ON, Neutral When OFF) ───
    Rectangle {
        id: track
        anchors.centerIn: parent
        width: 42
        height: 22
        radius: 11
        visible: !Theme.isLiquidGlass

        // Apple System Blue (#007AFF) when ON (changed from green), subtle neutral when OFF
        color: root.checked ? root.activeColor : (Theme.isDark ? "#39393D" : "#E9E9EB")
        border.width: 1
        border.color: root.checked ? "#0071E3" : (Theme.isDark ? "#48484A" : "#D1D1D6")

        Behavior on color {
            ColorAnimation { duration: 160 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 160 }
        }

        // macOS Switch "On" Vertical Tick Indicator (| at x: 8.5, y: 7)
        Rectangle {
            x: 8.5
            y: 7
            width: 1.2
            height: 8
            radius: 0.6
            color: "#FFFFFF"
            opacity: root.checked ? 0.85 : 0
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation { duration: 160 }
            }
        }

        // Pure white macOS capsule knob
        Rectangle {
            id: knob
            x: root.checked ? (track.width - width - 2) : 2
            y: 2
            width: mouseArea.pressed ? 27 : 24
            height: 18
            radius: 9
            color: "#FFFFFF"
            border.width: 0.5
            border.color: "#00000014"

            layer.enabled: true
            layer.effect: DropShadow {
                transparentBorder: true
                color: "#00000030"
                radius: 3
                samples: 9
                verticalOffset: 1.2
            }

            Behavior on x {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on width {
                NumberAnimation {
                    duration: 120
                    easing.type: Easing.OutQuad
                }
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        enabled: root.enabled
        onClicked: {
            root.checked = !root.checked;
            root.toggled(root.checked);
        }
    }
}
