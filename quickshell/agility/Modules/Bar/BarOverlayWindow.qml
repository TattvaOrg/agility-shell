import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Core
import qs.Core.Services
import qs.Modules.Bar
import qs.Modules.Bar.Components
import qs.Modules.Bar.Styles.Convex

PanelWindow {
    id: root

    required property var notificationService
    required property PanelWindow barSurface
    property bool isShellReady: false
    property string activeBarStyle: SettingsService.barStyle
    property real currentBarMarginTop: barSurface.barMarginTop
    property real currentBarMarginSide: barSurface.barMarginSide
    property real currentBarHeight: barSurface.barHeight
    readonly property var styleData: BarStyleConfig.styleOf(activeBarStyle)
    readonly property bool hasFrame: styleData.hasFrame
    readonly property bool hasExpandableHost: styleData.hasExpandableHost
    readonly property bool usesFloatingPopups: styleData.usesFloatingPopups
    readonly property bool isPill: styleData.isPill
    readonly property QtObject activeHost: SettingsService.barIslandMode ? barStrip : null
    readonly property bool isSidedPill: SettingsService.barPillMode && SettingsService.pillPopupStyle === "sided"
    readonly property bool sidedNeedsFocus: isSidedPill && AppState.isFocusWidgetOpen && (pillPanelsLoader.item && pillPanelsLoader.item.hasAnyDrawerOpen)
    readonly property bool needsFocus: (activeHost && activeHost.isOpen && activeHost.needsFocus) || sidedNeedsFocus

    // Auto-hide configuration & states
    readonly property real barHiddenY: -(barStrip.height + barStrip.y + 16)
    readonly property bool autoHideEnabled: SettingsService.barAutoHide && (root.isPill || SettingsService.barIslandMode)
    readonly property bool hasAnyOpenWidget: AppState.isFocusWidgetOpen
        || AppState.activeWidget !== ""
        || AppState.activeWidgetsList.length > 0
        || (root.activeHost && (root.activeHost.isOpen || root.activeHost.isOccupied))
        || (pillPanelsLoader.item && (pillPanelsLoader.item.hasAnyPanelOpen || pillPanelsLoader.item.isConvexCenterOpen))
        || AppState.activeTrayItem !== null
        || AppState.hasActiveNotification
    readonly property bool isHoveringBarOrEdge: (barHoverHandler.hovered || topEdgeHoverHandler.hovered)
    property bool isHoverRevealed: false

    onIsHoveringBarOrEdgeChanged: {
        if (isHoveringBarOrEdge) {
            unrevealDebounceTimer.stop();
            isHoverRevealed = true;
        } else {
            unrevealDebounceTimer.restart();
        }
    }

    Timer {
        id: unrevealDebounceTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (!root.isHoveringBarOrEdge) {
                root.isHoverRevealed = false;
            }
        }
    }

    readonly property bool shouldBarHide: autoHideEnabled && AppState.hasWindowOnScreen && !hasAnyOpenWidget && !isHoverRevealed
    readonly property bool isBarHidden: barTranslate.y <= (barHiddenY + 4)

    onAutoHideEnabledChanged: {
        if (!autoHideEnabled) {
            hideDebounceTimer.stop();
            unrevealDebounceTimer.stop();
            barSlideUpAnim.stop();
            barSlideDownAnim.restart();
        }
    }

    onShouldBarHideChanged: {
        if (shouldBarHide) {
            hideDebounceTimer.restart();
        } else {
            hideDebounceTimer.stop();
            barSlideUpAnim.stop();
            barSlideDownAnim.restart();
        }
    }

    Timer {
        id: hideDebounceTimer

        interval: 350
        repeat: false
        onTriggered: {
            if (root.shouldBarHide) {
                barSlideDownAnim.stop();
                barSlideUpAnim.restart();
            }
        }
    }

    ParallelAnimation {
        id: barSlideUpAnim

        NumberAnimation {
            target: barTranslate
            property: "y"
            to: root.barHiddenY
            duration: Constants.animNormal
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: barStrip
            property: "opacity"
            to: 0
            duration: Constants.animNormal
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: barSlideDownAnim

        NumberAnimation {
            target: barTranslate
            property: "y"
            to: 0
            duration: Constants.animNormal
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: barStrip
            property: "opacity"
            to: 1
            duration: Constants.animNormal
            easing.type: Easing.OutCubic
        }
    }

    function triggerStyleSwitch() {
        barSlideUpAnim.stop();
        barSlideDownAnim.stop();
        hideDebounceTimer.stop();
        if (!root.isShellReady || !SettingsService.settingsLoaded) {
            root.activeBarStyle = SettingsService.barStyle;
            return ;
        }
        let newStyle = SettingsService.barStyle;
        let oldStyle = root.activeBarStyle;
        if (oldStyle === newStyle) {
            let isConvexMode = newStyle === "convex";
            if (!isConvexMode && barStrip.opacity < 0.05) {
                barExitOnlyAnim.stop();
                barStyleSwitchAnim.stop();
                barEntranceAnim.stop();
                barStrip.opacity = 1;
                barTranslate.y = 0;
                barStrip.scale = 1;
            }
            return ;
        }
        let wasConvex = oldStyle === "convex";
        let isConvex = newStyle === "convex";
        if (isConvex) {
            barStyleSwitchAnim.stop();
            barEntranceAnim.stop();
            barExitOnlyAnim.stop();
            barStrip.opacity = 1;
            barTranslate.y = 0;
            barStrip.scale = 1;
            root.activeBarStyle = newStyle;
        } else if (wasConvex) {
            barExitOnlyAnim.stop();
            barStyleSwitchAnim.stop();
            barEntranceAnim.stop();
            root.activeBarStyle = newStyle;
            root.currentBarMarginTop = Qt.binding(() => {
                return root.barSurface.barMarginTop;
            });
            root.currentBarMarginSide = Qt.binding(() => {
                return root.barSurface.barMarginSide;
            });
            root.currentBarHeight = Qt.binding(() => {
                return root.barSurface.barHeight;
            });
            barStrip.opacity = 1;
            barTranslate.y = 0;
            barStrip.scale = 1;
        } else {
            barExitOnlyAnim.stop();
            barEntranceAnim.stop();
            barStyleSwitchAnim.restart();
        }
    }

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: needsFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onNeedsFocusChanged: {
        if (sidedNeedsFocus && pillPanelsLoader.item && pillPanelsLoader.item.bottomDrawer) {
            pillPanelsLoader.item.bottomDrawer.activateCurrentItem();
        }
    }
    color: "transparent"
    Component.onCompleted: {
        activeBarStyle = SettingsService.barStyle;
    }
    onVisibleChanged: {
        if (visible) {
            let isConvexMode = SettingsService.barStyle === "convex";
            if (!isConvexMode) {
                root.activeBarStyle = SettingsService.barStyle;
                root.currentBarMarginTop = Qt.binding(() => {
                    return root.barSurface.barMarginTop;
                });
                root.currentBarMarginSide = Qt.binding(() => {
                    return root.barSurface.barMarginSide;
                });
                root.currentBarHeight = Qt.binding(() => {
                    return root.barSurface.barHeight;
                });
                barExitOnlyAnim.stop();
                barStyleSwitchAnim.stop();
                barEntranceAnim.stop();
                barSlideUpAnim.stop();
                barSlideDownAnim.stop();
                hideDebounceTimer.stop();
                barStrip.opacity = 1;
                barTranslate.y = 0;
                barStrip.scale = 1;
            }
        }
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Process {
        id: slurpCheckProcess

        command: ["sh", "-c", "pidof slurp"]
        onExited: {
            if (exitCode !== 0) {
                if (activeHost && activeHost.isOpen)
                    activeHost.close();

                if (root.isSidedPill && AppState.activeWidget !== "")
                    AppState.activeWidget = "";
            }
        }
    }

    HyprlandFocusGrab {
        id: surfaceFocusGrab

        active: Boolean(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")) && root.needsFocus
        windows: [root]
        onCleared: {
            slurpCheckProcess.running = true;
        }
    }

    ParallelAnimation {
        id: barExitOnlyAnim

        onFinished: {
            root.activeBarStyle = SettingsService.barStyle;
        }

        NumberAnimation {
            target: barStrip
            property: "opacity"
            to: 0
            duration: Constants.animFast
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: barTranslate
            property: "y"
            to: -18
            duration: Constants.animFast
            easing.type: Easing.OutQuad
        }

        NumberAnimation {
            target: barStrip
            property: "scale"
            to: 0.94
            duration: Constants.animFast
            easing.type: Easing.OutQuad
        }

    }

    ParallelAnimation {
        id: barEntranceAnim

        NumberAnimation {
            target: barStrip
            property: "opacity"
            from: 0
            to: 1
            duration: Constants.animNormal
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: barTranslate
            property: "y"
            from: -18
            to: 0
            duration: Constants.animSlow
            easing.type: Easing.OutExpo
        }

        NumberAnimation {
            target: barStrip
            property: "scale"
            from: 0.94
            to: 1
            duration: Constants.animSlow
            easing.type: Easing.OutExpo
        }

    }

    SequentialAnimation {
        id: barStyleSwitchAnim

        ParallelAnimation {
            NumberAnimation {
                target: barStrip
                property: "opacity"
                to: 0
                duration: Constants.animFast
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                target: barTranslate
                property: "y"
                to: -18
                duration: Constants.animFast
                easing.type: Easing.OutQuad
            }

            NumberAnimation {
                target: barStrip
                property: "scale"
                to: 0.94
                duration: Constants.animFast
                easing.type: Easing.OutQuad
            }

        }

        ScriptAction {
            script: {
                root.activeBarStyle = SettingsService.barStyle;
                root.currentBarMarginTop = Qt.binding(() => {
                    return root.barSurface.barMarginTop;
                });
                root.currentBarMarginSide = Qt.binding(() => {
                    return root.barSurface.barMarginSide;
                });
                root.currentBarHeight = Qt.binding(() => {
                    return root.barSurface.barHeight;
                });
                barTranslate.y = -18;
                barStrip.scale = 0.94;
                barStrip.opacity = 0;
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: barStrip
                property: "opacity"
                from: 0
                to: 1
                duration: Constants.animNormal
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                target: barTranslate
                property: "y"
                from: -18
                to: 0
                duration: Constants.animSlow
                easing.type: Easing.OutExpo
            }

            NumberAnimation {
                target: barStrip
                property: "scale"
                from: 0.94
                to: 1
                duration: Constants.animSlow
                easing.type: Easing.OutExpo
            }

        }

    }

    Connections {
        function onSettingsLoadedChanged() {
            if (SettingsService.settingsLoaded) {
                root.activeBarStyle = SettingsService.barStyle;
                root.currentBarMarginTop = Qt.binding(() => {
                    return root.barSurface.barMarginTop;
                });
                root.currentBarMarginSide = Qt.binding(() => {
                    return root.barSurface.barMarginSide;
                });
                root.currentBarHeight = Qt.binding(() => {
                    return root.barSurface.barHeight;
                });
            }
        }

        function onBarStyleChanged() {
            root.triggerStyleSwitch();
        }

        target: SettingsService
    }

    Item {
        id: unifiedShadowGroup

        anchors.fill: parent
        layer.enabled: false

        Loader {
            id: pillPanelsLoader

            anchors.fill: parent
            active: root.isSidedPill
            visible: active
            z: 20
            sourceComponent: Component {
                ConvexPanels {
                    barHeight: root.currentBarHeight
                    bezelSize: 0
                    notificationService: root.notificationService
                }
            }
        }

        MouseArea {
            id: dismissArea

            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            enabled: (root.hasExpandableHost && root.activeHost && root.activeHost.isOpen) || AppState.isWidgetOpen("weather")
            onClicked: {
                if (root.activeHost && typeof root.activeHost.close === "function")
                    root.activeHost.close();

                AppState.closeAllWidgets();
            }
        }

        Bar {
            id: barStrip

            activeBarStyle: root.activeBarStyle
            z: (root.activeHost === barStrip && root.activeHost.isOpen) ? 30 : (root.activeHost === barStrip ? 5 : 1)
            notificationService: root.notificationService
            mainPanelWidget: null
            x: root.isPill ? 0 : root.currentBarMarginSide
            y: (root.isPill && SettingsService.pillAttachedBar) ? 0 : ((SettingsService.barIslandMode && SettingsService.islandNotchMode) ? 0 : root.currentBarMarginTop)
            width: root.isPill ? root.width : (root.width - root.currentBarMarginSide * 2)
            height: (SettingsService.barIslandMode && barStrip.currentHeight > 0) ? barStrip.currentHeight : root.currentBarHeight
            transformOrigin: Item.Top
            Component.onCompleted: {
                root.isShellReady = true;
            }
            transform: [
                Translate {
                    id: barTranslate

                    y: 0
                }
            ]
        }

        // Top edge reveal trigger (active across top when bar is hidden or retracting)
        Item {
            id: topEdgeTrigger

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 6
            visible: root.autoHideEnabled && (root.isBarHidden || barSlideUpAnim.running || (barTranslate.y < -4))
            z: 99

            HoverHandler {
                id: topEdgeHoverHandler
                enabled: parent.visible
            }
        }

        // Bar hover tracker (matches visible pill/island capsule bounds)
        Item {
            id: barHoverTracker

            x: root.isPill ? (barStrip.x + barStrip.centerX) : barStrip.x
            y: Math.max(0, barStrip.y + barTranslate.y)
            width: root.isPill ? barStrip.centerWidth : barStrip.width
            height: barStrip.height
            visible: !root.isBarHidden || barSlideDownAnim.running
            z: 40

            HoverHandler {
                id: barHoverHandler
                enabled: root.autoHideEnabled && parent.visible
                margin: 6
            }
        }

        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.shadow
            blurMax: HyprlandService.hyprShadowRange * 2
            shadowBlur: 1
            shadowVerticalOffset: 0
            shadowHorizontalOffset: 0
        }

    }

    mask: Region {
        // Center (Island or Pill)
        Region {
            x: root.isPill ? (barStrip.x + barStrip.centerX) : barStrip.x
            y: Math.max(0, barStrip.y + barTranslate.y)
            width: root.isPill ? barStrip.centerWidth : barStrip.width
            height: Math.max(0, barStrip.height + Math.min(0, barStrip.y + barTranslate.y))
        }

        // Top edge trigger when bar is hidden under auto-hide
        Region {
            x: 0
            y: 0
            width: (root.autoHideEnabled && (root.isBarHidden || barSlideUpAnim.running || (barTranslate.y < -4))) ? root.width : 0
            height: (root.autoHideEnabled && (root.isBarHidden || barSlideUpAnim.running || (barTranslate.y < -4))) ? 6 : 0
        }

        // Expandable Host Overlay
        Region {
            property bool isActive: root.hasExpandableHost && root.activeHost && root.activeHost.isOverlayActive

            x: isActive ? (root.activeHost.isOpen ? 0 : root.activeHost.blockX) : 0
            y: isActive ? (root.activeHost.isOpen ? 0 : root.activeHost.blockY) : 0
            width: isActive ? (root.activeHost.isOpen ? root.width : root.activeHost.blockWidth) : 0
            height: isActive ? (root.activeHost.isOpen ? root.height : root.activeHost.blockHeight) : 0
        }

        // Sided Pill Panels Overlay (Full Screen for Clicks/Focus when Sided Pill has open panel)
        Region {
            property bool isActive: root.isSidedPill && pillPanelsLoader.item && (pillPanelsLoader.item.hasAnyPanelOpen || pillPanelsLoader.item.isConvexCenterOpen)

            x: 0
            y: 0
            width: isActive ? root.width : 0
            height: isActive ? root.height : 0
        }

        // Weather Card Popout Overlay
        Region {
            property bool isActive: AppState.isWidgetOpen("weather")

            x: 0
            y: 0
            width: isActive ? root.width : 0
            height: isActive ? root.height : 0
        }

    }

}
