import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar
import qs.Modules.Bar.Components

Item {
    id: root

    property var notificationService: null
    property var mainPanelWidget: null
    property var controlCenterWidget: null
    property var notificationsCenterWidget: null

    readonly property real baseBarHeight: BarStyleConfig.barHeight("pill")
    readonly property real currentHeight: baseBarHeight
    readonly property real thicknessScale: Math.max(0.68, Math.min(1.4, root.baseBarHeight / 38.0))

    readonly property real centerWidth: pillContainer.isAttached ? root.width : pillContainer.implicitWidth
    readonly property real centerX: pillContainer.isAttached ? 0 : Math.round((root.width - centerWidth) / 2)
    readonly property real leftWidth: 0
    readonly property real rightWidth: 0
    readonly property bool isOccupied: false
    readonly property bool isExpanded: false
    readonly property string activeBarStyle: "pill"
    readonly property bool isOverlayActive: false
    readonly property bool isOpen: false
    readonly property bool needsFocus: false
    readonly property real blockX: centerX
    readonly property real blockY: 0
    readonly property real blockWidth: centerWidth
    readonly property real blockHeight: baseBarHeight

    anchors.fill: parent
    implicitWidth: pillContainer.implicitWidth

    Process {
        id: maximizeNiriProc
        command: ["niri", "msg", "action", "maximize-column"]
    }

    function close() {
    }

    Rectangle {
        id: pillContainer

        readonly property bool isMacLayout: SettingsService.pillWidgetLayout === "mac" || SettingsService.pillWidgetLayout === "distributed" || SettingsService.pillWidgetLayout === ""
        readonly property bool isDistributed: SettingsService.pillWidgetLayout === "distributed" && !isMacLayout

        readonly property real minPillWidth: Math.max(
            isMacLayout
                ? (macLeftGroup.implicitWidth + macRightGroup.implicitWidth + 32)
                : (Math.max(leftGroup.implicitWidth, rightGroup.implicitWidth) * 2 + centerGroup.implicitWidth + (Constants.sizeLg * 4)),
            480
        )
        readonly property real targetPillWidth: Math.round(root.width * (SettingsService.pillBarWidthPercent / 100))
        readonly property bool isFullWidth: SettingsService.pillBarWidthPercent >= 100
        readonly property bool isAttached: SettingsService.pillAttachedBar

        readonly property real bgAlpha: Theme.barBgAlpha
        readonly property color baseBgColor: Theme.barResolvedBg

        anchors.fill: isAttached ? parent : undefined
        anchors.horizontalCenter: isAttached ? undefined : parent.horizontalCenter
        anchors.verticalCenter: isAttached ? undefined : parent.verticalCenter
        height: root.baseBarHeight
        width: isAttached ? parent.width : Math.max(minPillWidth, Math.min(parent.width - 24, targetPillWidth))
        implicitWidth: width
        readonly property real pillRadius: isAttached ? 0 : (isFullWidth ? Constants.sizeSm : height / 2)
        radius: pillRadius
        topLeftRadius: pillRadius
        topRightRadius: pillRadius
        bottomLeftRadius: pillRadius
        bottomRightRadius: pillRadius
        color: baseBgColor
        border.color: Theme.barResolvedBorder
        border.width: isAttached ? 0 : 1

        gradient: SettingsService.barGlassMode === "gradient" ? gradientDef : null

        Gradient {
            id: gradientDef
            GradientStop { position: 0.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, ((pillContainer.bgAlpha !== undefined) ? pillContainer.bgAlpha : 1.0) * 0.95) }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.bgSecondary.r, Theme.bgSecondary.g, Theme.bgSecondary.b, ((pillContainer.bgAlpha !== undefined) ? pillContainer.bgAlpha : 1.0) * 0.7) }
        }

        // Top glossy specular highlight in Liquid Glass mode
        Rectangle {
            id: pillGlassGloss
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: pillContainer.isAttached ? 0 : 1
            height: Math.max(1.5, Math.min(12, pillContainer.height * 0.35))
            radius: Math.max(0, pillContainer.radius - 1)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.liquidGlassEffectiveGloss }
                GradientStop { position: 0.4; color: Qt.rgba(Theme.liquidGlassEffectiveGloss.r, Theme.liquidGlassEffectiveGloss.g, Theme.liquidGlassEffectiveGloss.b, Theme.liquidGlassEffectiveGloss.a * 0.35) }
                GradientStop { position: 1.0; color: "transparent" }
            }
            visible: Theme.isLiquidGlass
            clip: true
        }

        Behavior on width {
            enabled: !pillContainer.isAttached
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutQuad
            }
        }

        Behavior on height {
            enabled: !pillContainer.isAttached
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutQuad
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: Constants.animFast
            }
        }

        layer.enabled: !pillContainer.isAttached
        layer.effect: DropShadow {
            transparentBorder: true
            color: Theme.shadow
            radius: Constants.sizeSm
            samples: 12
            verticalOffset: 2
            horizontalOffset: 0
        }

        Rectangle {
            id: attachedBottomBorder
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: pillContainer.border.color
            visible: pillContainer.isAttached
        }

        // ══════════════════════════════════════════════════════════════
        // macOS CLONE MODE (Authentic Apple Menu Bar Layout)
        // ══════════════════════════════════════════════════════════════

        // Left macOS Section (Apple Logo, App Name, Menu Items)
        RowLayout {
            id: macLeftGroup
            visible: pillContainer.isMacLayout
            anchors.left: parent.left
            anchors.leftMargin: pillContainer.isAttached ? 14 : 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            // Apple Menu
            MacPillItem {
                id: macAppleBtn
                icon: "apple"
                iconSize: Math.round(18 * root.thicknessScale)
                isActive: AppState.isWidgetOpen("dashboard") || AppState.isWidgetOpen("launcher")
                onClicked: AppState.toggleWidget("dashboard")
                onRightClicked: AppState.toggleWidget("launcher")
                tooltip: "Apple Menu (Dashboard / Launcher)"
            }

            // Application Name (Bold)
            MacPillItem {
                id: macAppTitle
                text: {
                    if (AppState.activeWindowTitle !== "") {
                        if (AppState.activeWindowClass !== "") {
                            let c = AppState.activeWindowClass;
                            return c.charAt(0).toUpperCase() + c.slice(1);
                        }
                        return AppState.activeWindowTitle;
                    }
                    return "Finder";
                }
                isBold: true
                tooltip: AppState.activeWindowTitle !== "" ? AppState.activeWindowTitle : "Desktop"
                onClicked: {
                    if (AppState.isNiri) {
                        maximizeNiriProc.running = true;
                    } else {
                        Quickshell.exec(["hyprctl", "dispatch", "fullscreen", "1"]);
                    }
                }
            }

            // macOS Tabs / Menu Items with authentic Liquid Active capsule state
            MacPillItem {
                text: "File"
                isActive: AppState.isWidgetOpen("launcher")
                onClicked: AppState.toggleWidget("launcher")
                tooltip: "Launch & Find Applications"
            }

            MacPillItem {
                text: "Edit"
                isActive: AppState.isWidgetOpen("clipboard")
                onClicked: AppState.toggleWidget("clipboard")
                tooltip: "Clipboard History"
            }

            MacPillItem {
                text: "View"
                isActive: AppState.isWidgetOpen("wallpaper")
                onClicked: AppState.toggleWidget("wallpaper")
                tooltip: "Wallpapers & Visual Effects"
            }

            MacPillItem {
                text: "Window"
                isActive: false
                onClicked: {
                    if (AppState.isNiri) {
                        maximizeNiriProc.running = true;
                    } else {
                        Quickshell.exec(["hyprctl", "dispatch", "fullscreen", "1"]);
                    }
                }
                tooltip: "Maximize / Focus Window"
            }

            MacPillItem {
                text: "Help"
                isActive: AppState.isWidgetOpen("minflair_settings")
                onClicked: AppState.toggleWidget("minflair_settings")
                tooltip: "Agility System Settings"
            }
        }

        // Right macOS Section (Tray, Wifi, Spotlight, Control Center, Clock)
        RowLayout {
            id: macRightGroup
            visible: pillContainer.isMacLayout
            anchors.right: parent.right
            anchors.rightMargin: pillContainer.isAttached ? 14 : 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            // System Tray Group
            SystemTrayGroup {
                id: macSystemTray
                Layout.alignment: Qt.AlignVCenter
            }

            // Recording Indicator
            RecordingIndicator {
                id: macRecIndicator
                Layout.alignment: Qt.AlignVCenter
                visible: RecorderService.running
            }

            // Battery Pill
            BatteryPill {
                id: macBattery
                Layout.alignment: Qt.AlignVCenter
                visible: SystemInfoService.hasBattery && SettingsService.appletBattery
            }

            // Wifi / Network Item
            MacPillItem {
                id: macWifiItem
                icon: "mac-wifi"
                iconSize: Math.round(17 * root.thicknessScale)
                isActive: false
                onClicked: AppState.toggleWidget("controlCenter")
                tooltip: "Wi-Fi & Network"
            }

            // Spotlight Search
            MacPillItem {
                id: macSpotlightItem
                icon: "mac-spotlight"
                iconSize: Math.round(16 * root.thicknessScale)
                isActive: AppState.isWidgetOpen("launcher")
                onClicked: AppState.toggleWidget("launcher")
                tooltip: "Spotlight Search (Launcher)"
            }

            // Control Center (Authentic macOS double-switch icon)
            MacPillItem {
                id: macControlCenterItem
                icon: "mac-control-center"
                iconSize: Math.round(18 * root.thicknessScale)
                isActive: AppState.isWidgetOpen("controlCenter")
                onClicked: AppState.toggleWidget("controlCenter")
                tooltip: "Control Center"
            }

            // Date & Time (Authentic macOS format e.g. "Wed Apr 1  9:41 AM")
            MacPillItem {
                id: macClockItem
                text: {
                    const t = SystemInfoService.currentTime;
                    const dateStr = Qt.formatDateTime(t, "ddd MMM d  ");
                    const timeStr = SettingsService.clock24h
                        ? Qt.formatDateTime(t, "HH:mm")
                        : (t.getHours() % 12 || 12) + ":" + t.getMinutes().toString().padStart(2, "0") + (t.getHours() >= 12 ? " PM" : " AM");
                    return dateStr + timeStr;
                }
                isActive: AppState.isWidgetOpen("clock") || AppState.isWidgetOpen("notificationsCenter")
                onClicked: AppState.toggleWidget("notificationsCenter")
                tooltip: "Calendar & Notification Center"
            }
        }

        // ══════════════════════════════════════════════════════════════
        // STANDARD / DISTRIBUTED / CENTERED LAYOUT MODES
        // ══════════════════════════════════════════════════════════════

        // Center Group (Clock, Weather & Live Playing Media)
        RowLayout {
            id: centerGroup
            visible: !pillContainer.isMacLayout
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(Constants.sizeSm * root.thicknessScale)
            z: 10

            ClockButton {
                id: clockBtn
                Layout.alignment: Qt.AlignVCenter
            }

            WeatherPill {
                id: weatherPill
                Layout.alignment: Qt.AlignVCenter
            }

            MediaButton {
                id: mediaBtn
                Layout.alignment: Qt.AlignVCenter
            }
        }

        // Left Navigation (Material 3 Bar Icon, Workspaces, Active Window)
        RowLayout {
            id: leftGroup
            visible: !pillContainer.isMacLayout
            anchors.left: pillContainer.isDistributed ? parent.left : undefined
            anchors.right: pillContainer.isDistributed ? undefined : centerGroup.left
            anchors.leftMargin: pillContainer.isDistributed ? Math.round(Constants.sizeLg * root.thicknessScale) : 0
            anchors.rightMargin: pillContainer.isDistributed ? 0 : Math.round(Constants.sizeLg * root.thicknessScale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(Constants.sizeSm * root.thicknessScale)

            MinflairButton {
                id: minflairBtn
                Layout.alignment: Qt.AlignVCenter
                iconSize: Math.round((Constants.size2Xl + 4) * root.thicknessScale)
            }

            Workspaces {
                id: workspacesWidget
                Layout.alignment: Qt.AlignVCenter
                visible: true
            }

            // Subtle Visual Divider
            Rectangle {
                width: 1
                height: Math.round(16 * root.thicknessScale)
                color: Theme.barBorder
                Layout.alignment: Qt.AlignVCenter
                opacity: 0.6
            }

            ActiveWindowPill {
                id: activeWindowPill
                Layout.alignment: Qt.AlignVCenter
            }
        }

        // Right Quick Controls (Battery, Network, DND, Recording, Tray, ControlCenter, Notifications, Power)
        RowLayout {
            id: rightGroup
            visible: !pillContainer.isMacLayout
            anchors.right: pillContainer.isDistributed ? parent.right : undefined
            anchors.left: pillContainer.isDistributed ? undefined : centerGroup.right
            anchors.rightMargin: pillContainer.isDistributed ? Math.round(Constants.sizeLg * root.thicknessScale) : 0
            anchors.leftMargin: pillContainer.isDistributed ? 0 : Math.round(Constants.sizeLg * root.thicknessScale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(Constants.sizeSm * root.thicknessScale)

            // Subtle Visual Divider
            Rectangle {
                width: 1
                height: Math.round(16 * root.thicknessScale)
                color: Theme.barBorder
                Layout.alignment: Qt.AlignVCenter
                opacity: 0.6
            }

            NetworkPill {
                id: netPill
                Layout.alignment: Qt.AlignVCenter
            }

            DndPill {
                id: dndPill
                Layout.alignment: Qt.AlignVCenter
            }

            BatteryPill {
                id: batteryPill
                Layout.alignment: Qt.AlignVCenter
            }

            RecordingIndicator {
                id: recIndicator
                Layout.alignment: Qt.AlignVCenter
                visible: RecorderService.running
            }

            SystemTrayGroup {
                id: systemTray
                Layout.alignment: Qt.AlignVCenter
            }

            ControlCenterButton {
                id: ccBtn
                Layout.alignment: Qt.AlignVCenter
                controlCenterWidget: root.controlCenterWidget
            }

            NotificationsButton {
                id: notifBtn
                Layout.alignment: Qt.AlignVCenter
                notificationsCenterWidget: root.notificationsCenterWidget
                notificationService: root.notificationService
            }

            PowerButton {
                id: powerBtn
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }
}
