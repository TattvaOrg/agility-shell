import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

SettingRowTemplate {
    id: root

    property alias checked: settingSwitch.checked

    signal toggled(bool checked)

    Switch {
        id: settingSwitch

        z: 10
        Layout.alignment: Qt.AlignVCenter
        opacity: root.enabled ? 1 : 0.45
        onToggled: root.toggled(checked)
        implicitWidth: 46
        implicitHeight: 26
        padding: 0
        leftPadding: 0
        rightPadding: 0
        topPadding: 0
        bottomPadding: 0

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        indicator: Item {
            implicitWidth: 46
            implicitHeight: 26

            // ─── LIQUID GLASS MODE (Authentic Apple Liquid Glass Button Asset) ───
            Item {
                id: liquidGlassContainer
                anchors.centerIn: parent
                width: 49
                height: 38
                visible: Theme.isLiquidGlass
                scale: settingSwitch.pressed ? 0.96 : 1.0

                Behavior on scale {
                    NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                }

                Image {
                    id: liquidOffImg
                    anchors.fill: parent
                    source: Theme.isDark
                        ? Qt.resolvedUrl("../../../assets/toggle-liquid-off.png")
                        : Qt.resolvedUrl("../../../assets/toggle-liquid-off-light.png")
                    fillMode: Image.PreserveAspectFit
                    opacity: settingSwitch.checked ? 0.0 : 1.0
                    Behavior on opacity {
                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                    }
                }

                Image {
                    id: liquidOnImg
                    anchors.fill: parent
                    source: Theme.isDark
                        ? Qt.resolvedUrl("../../../assets/toggle-liquid-on.png")
                        : Qt.resolvedUrl("../../../assets/toggle-liquid-on-light.png")
                    fillMode: Image.PreserveAspectFit
                    opacity: settingSwitch.checked ? 1.0 : 0.0
                    Behavior on opacity {
                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                    }
                }
            }

            // ─── STANDARD MODE (Classic macOS Toggle: Blue When ON, Neutral When OFF) ───
            Rectangle {
                id: standardSwitchTrack
                anchors.centerIn: parent
                width: 42
                height: 22
                radius: 11
                visible: !Theme.isLiquidGlass

                // Apple System Blue (#007AFF) when ON (changed from green), subtle neutral when OFF
                color: settingSwitch.checked ? "#007AFF" : (Theme.isDark ? "#39393D" : "#E9E9EB")
                border.width: 1
                border.color: settingSwitch.checked ? "#0071E3" : (Theme.isDark ? "#48484A" : "#D1D1D6")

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
                    opacity: settingSwitch.checked ? 0.85 : 0
                    visible: opacity > 0

                    Behavior on opacity {
                        NumberAnimation { duration: 160 }
                    }
                }

                // macOS Switch Pure White Capsule Knob
                Rectangle {
                    id: knob

                    x: settingSwitch.checked ? (parent.width - width - 2) : 2
                    y: 2
                    width: settingSwitch.pressed ? 27 : 24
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
        }
    }
}
