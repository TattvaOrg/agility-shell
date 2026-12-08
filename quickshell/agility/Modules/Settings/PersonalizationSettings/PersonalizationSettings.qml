import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Utils
import qs.Modules.Settings.Components

AppContainer {
    id: appearanceRoot

    property bool showingDark: Theme.isDark
    property var availableFonts: ["Geist"]
    property string currentFontName: SettingsService.fontFamily || "Geist"
    property int currentFontSize: Math.round(11 * SettingsService.fontScale) || 11

    function applyFont() {
        SettingsService.fontFamily = appearanceRoot.currentFontName;
        SettingsService.applyFont(appearanceRoot.currentFontName, appearanceRoot.currentFontSize);
    }

    Component.onCompleted: {
        if (appearanceRoot.availableFonts.indexOf(appearanceRoot.currentFontName) === -1) {
            let arr = appearanceRoot.availableFonts.slice();
            arr.unshift(appearanceRoot.currentFontName);
            appearanceRoot.availableFonts = arr;
        }
    }

    Connections {
        function onFontFamilyChanged() {
            if (appearanceRoot.currentFontName !== SettingsService.fontFamily)
                appearanceRoot.currentFontName = SettingsService.fontFamily || "Geist";

        }

        function onFontScaleChanged() {
            appearanceRoot.currentFontSize = Math.round(11 * SettingsService.fontScale) || 11;
        }

        target: SettingsService
    }

    Process {
        id: imagePickerProc

        command: ["sh", "-c", "zenity --file-selection --file-filter='Images | *.png *.jpg *.jpeg *.webp *.gif' --title='Select Settings Window Background Image' 2>/dev/null || true"]
        stdout: SplitParser {
            onRead: (data) => {
                let path = ("" + data).trim();
                if (path && path !== "") {
                    SettingsService.settingsCustomBackgroundImage = path;
                    SettingsService.settingsCustomBackgroundSource = "custom";
                }
            }
        }
    }

    Process {
        id: fetchFontsProc

        command: ["sh", "-c", "fc-list : family | cut -d, -f1 | sort -u"]
        Component.onCompleted: running = true

        stdout: SplitParser {
            onRead: (data) => {
                if (data) {
                    let lines = data.split('\n').map((x) => {
                        return x.trim();
                    }).filter((x) => {
                        return x !== "";
                    });
                    let arr = appearanceRoot.availableFonts.slice();
                    let changed = false;
                    lines.forEach((l) => {
                        if (arr.indexOf(l) === -1) {
                            arr.push(l);
                            changed = true;
                        }
                    });
                    if (arr.indexOf(appearanceRoot.currentFontName) === -1) {
                        arr.unshift(appearanceRoot.currentFontName);
                        changed = true;
                    }
                    if (changed)
                        appearanceRoot.availableFonts = arr;

                }
            }
        }

    }

    AppGroup {
        title: "Color Theme"
        icon: "color-palette"

        SettingToggle {
            label: "Dynamic Colors"
            description: "Generate color scheme from current wallpaper"
            checked: Theme.generateFromWallpaper
            onCheckedChanged: {
                if (checked !== Theme.generateFromWallpaper) {
                    Theme.generateFromWallpaper = checked;
                    if (checked) {
                        if (WallpaperManager.currentWallpaperPath !== "")
                            Theme.generateTheme(WallpaperManager.currentWallpaperPath);

                    } else {
                        let t = Theme.themes[0];
                        let baseName = Theme.currentScheme.replace(" Light", "");
                        for (let i = 0; i < Theme.themes.length; i++) {
                            if (Theme.themes[i].name === baseName) {
                                t = Theme.themes[i];
                                break;
                            }
                        }
                        let scheme = appearanceRoot.showingDark ? t.dark : t.light;
                        Theme.applyScheme(scheme);
                    }
                }
            }
        }

        ThemedSelect {
            label: "Static Theme"
            description: "Color scheme when dynamic colors are off"
            enabled: !Theme.generateFromWallpaper
            opacity: enabled ? 1 : 0.5
            model: {
                let m = [];
                for (let i = 0; i < Theme.themes.length; i++) {
                    m.push(Theme.themes[i].name);
                }
                return m;
            }
            currentIndex: {
                let baseName = Theme.currentScheme.replace(" Light", "");
                let idx = -1;
                for (let i = 0; i < Theme.themes.length; i++) {
                    if (Theme.themes[i].name === baseName) {
                        idx = i;
                        break;
                    }
                }
                return idx !== -1 ? idx : 0;
            }
            onActivated: (index) => {
                let t = Theme.themes[index];
                let scheme = appearanceRoot.showingDark ? t.dark : t.light;
                Theme.applyScheme(scheme);
            }
        }

        SettingToggle {
            id: darkModeToggle

            label: "Dark Mode"
            description: "Use dark variant of the selected theme"
            checked: Theme.isDark
            onToggled: (val) => {
                if (val !== Theme.isDark) {
                    if (!Theme.generateFromWallpaper) {
                        let t = Theme.themes[0];
                        let scheme = val ? t.dark : t.light;
                        Theme.applyScheme(scheme);
                    } else {
                        Theme.applyWallpaperTheme(val);
                    }
                }
            }

            Connections {
                target: Theme
                function onIsDarkChanged() {
                    darkModeToggle.checked = Theme.isDark;
                }
            }
        }

        SettingToggle {
            id: liquidGlassToggle

            label: "Liquid Glass"
            description: "macOS Tahoe-inspired translucent glass theme with specular highlights"
            checked: SettingsService.liquidGlassEnabled
            onToggled: (val) => {
                SettingsService.toggleLiquidGlass(val);
            }

            Connections {
                target: SettingsService
                function onLiquidGlassEnabledChanged() {
                    liquidGlassToggle.checked = SettingsService.liquidGlassEnabled;
                }
            }
        }

    }

    AppGroup {
        title: "Settings Window Appearance"
        icon: "window"

        SettingToggle {
            label: "Borderless Window"
            description: "Remove window frame borders for a seamless edge-to-edge floating canvas"
            checked: SettingsService.settingsBorderlessMode
            onToggled: (val) => {
                SettingsService.settingsBorderlessMode = val;
            }
        }

        SettingToggle {
            label: "Custom Window Background"
            description: "Display an immersive wallpaper or custom image inside the Settings window"
            checked: SettingsService.settingsCustomBackgroundEnabled
            onToggled: (val) => {
                SettingsService.settingsCustomBackgroundEnabled = val;
            }
        }

        ThemedSelect {
            label: "Background Source"
            description: "Choose between your desktop wallpaper or a custom local image file"
            model: ["Desktop Wallpaper", "Custom Image File"]
            currentIndex: SettingsService.settingsCustomBackgroundSource === "custom" ? 1 : 0
            onActivated: (index) => {
                SettingsService.settingsCustomBackgroundSource = index === 1 ? "custom" : "wallpaper";
            }
        }

        SettingRowTemplate {
            label: "Custom Background Image"
            description: SettingsService.settingsCustomBackgroundSource === "custom" && SettingsService.settingsCustomBackgroundImage !== ""
                ? SettingsService.settingsCustomBackgroundImage
                : "Using current desktop wallpaper. Click Browse to pick any local image file."

            RowLayout {
                spacing: 8
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter

                Rectangle {
                    width: 36
                    height: 22
                    radius: 4
                    clip: true
                    color: "#2C2C2E"
                    border.width: 1
                    border.color: Theme.border

                    Image {
                        anchors.fill: parent
                        source: {
                            if (SettingsService.settingsCustomBackgroundSource === "custom" && SettingsService.settingsCustomBackgroundImage !== "")
                                return "file://" + SettingsService.settingsCustomBackgroundImage;
                            if (WallpaperManager.currentWallpaperPath && WallpaperManager.currentWallpaperPath !== "")
                                return "file://" + WallpaperManager.currentWallpaperPath;
                            return "file:///home/cachy/Pictures/Wallpapers/3.png";
                        }
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                Rectangle {
                    implicitWidth: 92
                    implicitHeight: 28
                    radius: 6
                    color: browseHover.hovered ? (Theme.isDark ? "#3A3A3C" : "#E5E5EA") : (Theme.isDark ? "#2C2C2E" : "#F2F2F7")
                    border.width: 1
                    border.color: Theme.border

                    HoverHandler {
                        id: browseHover
                    }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        SvgIcon {
                            icon: "picture"
                            iconSize: 14
                            flat: true
                            iconColor: Theme.fg
                        }

                        ThemedText {
                            text: "Browse..."
                            customSize: 12
                            font.weight: Font.Medium
                            color: Theme.fg
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            imagePickerProc.running = false;
                            imagePickerProc.running = true;
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 64
                    implicitHeight: 28
                    radius: 6
                    visible: SettingsService.settingsCustomBackgroundSource === "custom"
                    color: resetHover.hovered ? (Theme.isDark ? "#3A3A3C" : "#E5E5EA") : (Theme.isDark ? "#2C2C2E" : "#F2F2F7")
                    border.width: 1
                    border.color: Theme.border

                    HoverHandler {
                        id: resetHover
                    }

                    ThemedText {
                        anchors.centerIn: parent
                        text: "Reset"
                        customSize: 12
                        font.weight: Font.Medium
                        color: Theme.muted
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SettingsService.settingsCustomBackgroundSource = "wallpaper";
                            SettingsService.settingsCustomBackgroundImage = "";
                        }
                    }
                }
            }
        }

        ThemedSlider {
            label: "Background Dimming"
            suffix: "%"
            from: 10
            to: 95
            stepSize: 1
            value: Math.round(SettingsService.settingsCustomBackgroundDim * 100)
            onMoved: (val) => {
                SettingsService.settingsCustomBackgroundDim = Math.max(0.1, Math.min(0.95, val / 100));
            }
        }

        ThemedSlider {
            label: "Background Blur"
            suffix: "px"
            from: 0
            to: 60
            stepSize: 2
            value: SettingsService.settingsCustomBackgroundBlur
            onMoved: (val) => {
                SettingsService.settingsCustomBackgroundBlur = val;
            }
        }
    }

    AppGroup {
        title: "System Fonts"
        icon: "font"

        ThemedSelect {
            id: fontSelect

            function updateSelection() {
                for (let i = 0; i < appearanceRoot.availableFonts.length; i++) {
                    if (appearanceRoot.availableFonts[i] === appearanceRoot.currentFontName) {
                        fontSelect.currentIndex = i;
                        return ;
                    }
                }
                fontSelect.currentIndex = 0;
            }

            label: "System Font"
            description: "Global font for GTK, Qt and Shell"
            comboWidth: 260
            searchable: true
            model: appearanceRoot.availableFonts
            Component.onCompleted: updateSelection()
            onModelChanged: updateSelection()
            onActivated: (index) => {
                let newFont = model[index];
                if (appearanceRoot.currentFontName !== newFont) {
                    appearanceRoot.currentFontName = newFont;
                    appearanceRoot.applyFont();
                }
            }

            Connections {
                function onCurrentFontNameChanged() {
                    fontSelect.updateSelection();
                }

                target: appearanceRoot
            }

        }

        SettingSpinBox {
            label: "Global Font Scale"
            description: "Scales fonts across Quickshell, GTK and Qt"
            from: 0.7
            to: 2.5
            stepSize: 0.05
            value: SettingsService.fontScale
            suffix: "x"
            decimals: 2
            onMoved: (val) => {
                let newSize = Math.round(11 * val);
                if (appearanceRoot.currentFontSize !== newSize) {
                    appearanceRoot.currentFontSize = newSize;
                    SettingsService.fontScale = val;
                    appearanceRoot.applyFont();
                } else {
                    SettingsService.fontScale = val;
                }
            }
        }

    }

    AppGroup {
        title: "System Icons"
        icon: "color-palette"
        badge: SettingsService.systemIconTheme.charAt(0).toUpperCase() + SettingsService.systemIconTheme.slice(1)

        SettingSegmented {
            label: "Icon Theme"
            description: "Choose between Soft, Liquid, or Matt icon aesthetic"
            model: [
                { "text": "Soft", "value": "soft" },
                { "text": "Liquid", "value": "liquid" },
                { "text": "Matt", "value": "matt" }
            ]
            currentValue: SettingsService.systemIconTheme
            onActivated: (val) => {
                SettingsService.systemIconTheme = val;
            }
        }
    }
}
