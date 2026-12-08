import QtQuick
import qs.Core.Services
pragma Singleton

QtObject {
    id: root

    property var _styles: ({
        "convex": {
            "hasFrame": true,
            "hasExpandableHost": false,
            "usesFloatingPopups": true,
            "isPill": false
        },
        "island": {
            "hasFrame": false,
            "hasExpandableHost": true,
            "usesFloatingPopups": false,
            "isPill": true
        },
        "pill": {
            "hasFrame": false,
            "hasExpandableHost": false,
            "usesFloatingPopups": true,
            "isPill": true
        },
        "gaming": {
            "hasFrame": false,
            "hasExpandableHost": false,
            "usesFloatingPopups": true,
            "isPill": false
        }
    })

    function styleOf(style) {
        return _styles[style] || _styles["convex"];
    }

    function barHeight(style) {
        if (style === "gaming")
            return 36;

        if (style === "island")
            return 32;

        if (style === "pill")
            return Math.max(38, (SettingsService.pillBarThickness && SettingsService.pillBarThickness >= 32) ? SettingsService.pillBarThickness : 38);

        return 40; // convex
    }

    readonly property int currentBarMarginTop: {
        if (SettingsService.barStyle === "gaming" || SettingsService.barStyle === "convex")
            return 0;

        if (SettingsService.barStyle === "pill")
            return SettingsService.pillAttachedBar ? 0 : 8;

        if (SettingsService.barStyle === "island")
            return SettingsService.islandNotchMode ? 0 : 8;

        return 8;
    }

    function barMarginTop(style) {
        if (style === "gaming")
            return 0;

        if (style === "convex")
            return 0;

        if (style === "pill")
            return SettingsService.pillAttachedBar ? 0 : 8;

        if (style === "island")
            return SettingsService.islandNotchMode ? 0 : 8;

        return 8; // island
    }

    function barMarginSide(style) {
        return 0;
    }

    function isPill(style) {
        return style === "island" || style === "pill";
    }

    function isExpandable(style) {
        return style === "island";
    }

}
