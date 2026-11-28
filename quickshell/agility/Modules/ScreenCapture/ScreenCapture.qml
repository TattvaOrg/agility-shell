import QtQuick
import qs.Core
import qs.Core.Windows

OverlayWindow {
    id: root

    widgetId: "screenshot"
    enableShadow: true
    preferredWidth: content.implicitWidth + (contentPadding * 2)
    preferredHeight: content.implicitHeight + (contentPadding * 2)
    initialFocusItem: content.initialFocusItem

    onWidgetOpened: {
        content.resetScreenCapture();
    }

    ScreenCaptureContent {
        id: content

        widget: root
        anchors.fill: parent
    }
}
