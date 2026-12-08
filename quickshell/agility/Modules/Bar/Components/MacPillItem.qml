import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property string text: ""
    property bool isBold: false
    property string icon: ""
    property int iconSize: 16
    property bool isActive: false
    property color normalColor: Theme.barFg
    property real horizontalPadding: (text !== "" && icon !== "") ? 10 : (text !== "" ? 11 : 8)
    property real verticalPadding: 2
    property bool scaleOnPress: true
    property string tooltip: ""

    signal clicked()
    signal rightClicked()

    readonly property bool isHovered: mouseArea.containsMouse
    readonly property bool isPressed: mouseArea.pressed
    readonly property color effectiveContentColor: {
        if (isActive || isPressed)
            return Theme.isLightBar ? "#000000" : "#FFFFFF";
        if (isHovered)
            return Theme.isLightBar ? "#1C1C1E" : "#FFFFFF";
        return Theme.isLightBar ? "#2C2C2E" : (normalColor !== undefined ? normalColor : "#ECECEC");
    }

    implicitHeight: 26
    implicitWidth: Math.max(icon !== "" && text === "" ? implicitHeight : 24, contentRow.implicitWidth + horizontalPadding * 2)
    height: 26
    width: implicitWidth
    Layout.alignment: Qt.AlignVCenter
    scale: (scaleOnPress && isPressed) ? 0.95 : 1.0

    Behavior on scale {
        NumberAnimation {
            duration: 120
            easing.type: Easing.OutQuad
        }
    }

    // ─── AUTHENTIC MAC LIQUID PILL CAPSULE BACKGROUND (Active / Clicked state) ───
    BorderImage {
        id: liquidActiveBorderImg
        anchors.fill: parent
        source: Theme.isLightBar
            ? Qt.resolvedUrl("../../../assets/mac-tab-active-light.png")
            : Qt.resolvedUrl("../../../assets/mac-tab-active-dark.png")
        border { left: 13; top: 10; right: 13; bottom: 10 }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        opacity: (root.isActive || root.isPressed) ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: 130
                easing.type: Easing.OutCubic
            }
        }
    }

    // ─── SUBTLE HOVER PILL BACKGROUND (macOS Translucent Hover) ───
    Rectangle {
        id: hoverPillBg
        anchors.fill: parent
        radius: height / 2
        color: Theme.isLightBar ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.09)
        border.width: Theme.isLiquidGlass ? 0.5 : 0
        border.color: Theme.isLightBar ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.12)
        opacity: (root.isHovered && !root.isActive && !root.isPressed) ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: 120
                easing.type: Easing.OutQuad
            }
        }
    }

    // ─── ITEM CONTENT ROW (Icon + Text) ───
    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        SvgIcon {
            id: itemIcon
            visible: root.icon !== ""
            icon: root.icon
            iconSize: root.iconSize
            iconColor: root.effectiveContentColor
            flat: true
            Layout.alignment: Qt.AlignVCenter

            Behavior on iconColor {
                ColorAnimation { duration: 120 }
            }
        }

        ThemedText {
            id: itemText
            visible: root.text !== ""
            text: root.text
            font.bold: root.isBold
            font.weight: root.isBold ? Font.DemiBold : Font.Normal
            font.family: "Inter, Cantarell, " + Constants.fontFamily
            color: root.effectiveContentColor
            customSize: root.isBold ? 13 : 13
            Layout.alignment: Qt.AlignVCenter

            Behavior on color {
                ColorAnimation { duration: 120 }
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
            } else {
                root.clicked();
            }
        }
    }

    ThemedTooltip {
        visible: root.tooltip !== "" && root.isHovered && !root.isActive
        text: root.tooltip
    }
}
