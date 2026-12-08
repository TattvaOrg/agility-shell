import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property string label: ""
    property string icon: ""
    property string suffix: "%"
    property int decimals: 0
    property color accentColor: "#007AFF" // Apple System Blue
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property real value: 0
    property bool enabled: true
    property bool showValue: true
    readonly property bool pressed: internalSlider.pressed

    signal moved(real val)
    signal iconClicked()

    Layout.fillWidth: true
    implicitHeight: root.label !== "" ? (labelRow.implicitHeight + mainRow.implicitHeight + 4) : 26

    ColumnLayout {
        anchors.fill: parent
        spacing: Constants.size2Xs

        RowLayout {
            id: labelRow

            Layout.fillWidth: true
            visible: root.label !== ""

            ThemedText {
                text: root.label
                customSize: 13
                font.weight: Font.Medium
                color: Theme.fg
                Layout.fillWidth: true
            }

            ThemedText {
                text: {
                    let v = root.decimals > 0 ? root.value.toFixed(root.decimals) : Math.round(root.value);
                    return v + (root.suffix !== "" ? root.suffix : "");
                }
                customSize: 11
                color: Theme.muted
                visible: root.showValue && root.icon === ""
            }

        }

        RowLayout {
            id: mainRow

            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: Constants.sizeSm

            // Left Icon
            SvgIcon {
                id: sliderIcon

                icon: root.icon
                iconSize: 18
                flat: true
                iconColor: root.enabled ? Theme.fg : Theme.muted
                bgColor: "transparent"
                visible: root.icon !== ""
                Layout.alignment: Qt.AlignVCenter

                MouseArea {
                    anchors.fill: parent
                    cursorShape: parent.visible ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.iconClicked()
                }

                Behavior on iconColor {
                    ColorAnimation {
                        duration: Constants.animFast
                    }

                }

            }

            // Center Slider
            Slider {
                id: internalSlider

                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: 24
                from: root.from
                to: root.to
                stepSize: root.stepSize
                value: root.value
                enabled: root.enabled
                leftPadding: 0
                rightPadding: 0
                topPadding: 0
                bottomPadding: 0
                onMoved: {
                    root.moved(internalSlider.value);
                }

                HoverHandler {
                    id: sliderHover

                    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        let step = (root.to - root.from) / 20;
                        if (root.stepSize > 0 && root.stepSize > step)
                            step = root.stepSize;

                        let delta = event.angleDelta.y > 0 ? step : -step;
                        let newVal = Math.max(root.from, Math.min(root.to, root.value + delta));
                        if (newVal !== root.value)
                            root.moved(newVal);

                    }
                }

                // macOS Slider Track: 8px Frosted Glass Capsule in Liquid Glass mode, 4px in Standard mode
                background: Rectangle {
                    id: trackRect

                    x: internalSlider.leftPadding
                    y: Math.round(internalSlider.topPadding + (internalSlider.availableHeight - height) / 2)
                    width: internalSlider.availableWidth
                    height: Theme.isLiquidGlass ? 8 : 4
                    radius: height / 2
                    color: Theme.isLiquidGlass
                        ? (Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.12) : Qt.rgba(0.0, 0.0, 0.0, 0.08))
                        : (Theme.isDark ? Qt.rgba(120 / 255, 120 / 255, 128 / 255, 0.36) : Qt.rgba(0, 0, 0, 0.15))
                    border.width: Theme.isLiquidGlass ? 0.8 : 0
                    border.color: Theme.isLiquidGlass
                        ? (Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.24) : Qt.rgba(1.0, 1.0, 1.0, 0.65))
                        : "transparent"

                    Behavior on height {
                        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                    }
                    Behavior on radius {
                        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                    }
                    Behavior on color {
                        ColorAnimation { duration: 160 }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: 160 }
                    }

                    // Top specular edge on unfilled glass track
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 0.5
                        height: 1
                        radius: parent.radius
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.28)
                        visible: Theme.isLiquidGlass
                    }

                    // Active Liquid Progress Fill
                    Rectangle {
                        id: progressRect

                        width: {
                            if (internalSlider.visualPosition <= 0) return 0;
                            if (internalSlider.visualPosition >= 1.0) return parent.width;
                            return Math.min(parent.width, sliderHandle.x + sliderHandle.width / 2);
                        }
                        height: parent.height
                        radius: parent.radius
                        color: root.enabled ? root.accentColor : Theme.muted

                        gradient: (Theme.isLiquidGlass && root.enabled) ? sliderLiquidGrad : null

                        Gradient {
                            id: sliderLiquidGrad
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#1086DE" }
                            GradientStop { position: 0.6; color: "#22A4FF" }
                            GradientStop { position: 1.0; color: "#38B6FF" }
                        }

                        // Top specular gloss line on active liquid progress
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 0.5
                            height: 1.5
                            radius: parent.radius
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.75)
                            visible: Theme.isLiquidGlass && parent.width > 2
                        }

                        Behavior on width {
                            enabled: HyprlandService.enableAnimations && !internalSlider.pressed && !sliderHover.hovered

                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutQuad
                            }
                        }
                    }
                }

                // macOS Toggle Capsule Cap: Authentic Pill Knob (24x18, expands to 27 on press)
                handle: Rectangle {
                    id: sliderHandle

                    readonly property real trackWidth: internalSlider.availableWidth - width

                    x: Math.round(internalSlider.leftPadding + internalSlider.visualPosition * trackWidth)
                    y: Math.round(internalSlider.topPadding + (internalSlider.availableHeight - height) / 2)
                    width: internalSlider.pressed ? 27 : 24
                    height: 18
                    radius: 9

                    color: Theme.isLiquidGlass ? "transparent" : "#FFFFFF"
                    gradient: Theme.isLiquidGlass ? liquidKnobGrad : null

                    Gradient {
                        id: liquidKnobGrad
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.98) }
                        GradientStop { position: 0.35; color: Qt.rgba(0.95, 0.97, 1.0, 0.90) }
                        GradientStop { position: 0.70; color: Qt.rgba(0.86, 0.90, 0.98, 0.75) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.78, 0.84, 0.95, 0.58) }
                    }

                    border.width: Theme.isLiquidGlass ? 0.8 : 0.5
                    border.color: Theme.isLiquidGlass
                        ? (Theme.isDark ? Qt.rgba(1.0, 1.0, 1.0, 0.65) : Qt.rgba(1.0, 1.0, 1.0, 0.92))
                        : (Theme.isDark ? "#00000030" : "#00000018")

                    scale: sliderHover.hovered && !internalSlider.pressed ? 1.02 : 1.0
                    transformOrigin: Item.Center

                    // Top Specular Gloss Highlight along Capsule Cap (Liquid Glass)
                    Rectangle {
                        anchors.top: parent.top
                        anchors.topMargin: 1
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 4
                        height: 7
                        radius: 3.5
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.92) }
                            GradientStop { position: 1.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.06) }
                        }
                        visible: Theme.isLiquidGlass
                    }

                    // Inner Glass Bevel Rim
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1.0
                        radius: parent.radius - 1.0
                        color: "transparent"
                        border.width: 0.5
                        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.40)
                        visible: Theme.isLiquidGlass
                    }

                    layer.enabled: true
                    layer.effect: DropShadow {
                        transparentBorder: true
                        color: Theme.isLiquidGlass ? "#00000045" : "#00000035"
                        radius: 3
                        samples: 9
                        verticalOffset: 1.2
                    }

                    Behavior on width {
                        NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                    }

                    Behavior on x {
                        enabled: HyprlandService.enableAnimations && !internalSlider.pressed && !sliderHover.hovered

                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutQuad
                        }
                    }
                }

            }

            // Right Value Readout
            ThemedText {
                id: valueLabel

                text: {
                    let v = root.decimals > 0 ? root.value.toFixed(root.decimals) : Math.round(root.value);
                    return v + (root.suffix !== "" ? root.suffix : "");
                }
                customSize: 11
                color: root.enabled ? Theme.fg : Theme.muted
                visible: root.showValue
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
            }

        }

    }

}
