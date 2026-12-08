import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property bool enableShadow: true
    property color color: Theme.barResolvedBg
    property color borderColor: (SettingsService.barGlassMode === "solid" && SettingsService.barSolidTone !== "white") ? "transparent" : Theme.barResolvedBorder
    property real borderWidth: (SettingsService.barGlassMode === "solid" && SettingsService.barSolidTone !== "white") ? 0 : 1
    property real flareWidth: Constants.sizeLg + 2
    property real flareHeight: Constants.sizeLg
    property real bottomRadius: Constants.sizeLg
    property real centerBottomRadius: bottomRadius
    property real topBezel: Constants.sizeXs
    property real baseHeight: 44
    property real leftW: 0
    property real centerX: 0
    property real centerW: 0
    property real rightW: 0
    property real centerHeight: height

    function getPath(w, h, lW, cX, cW, rW, tb, fw, fh, br, cH, baseH, cbr) {
        if (w <= 0 || h <= 0)
            return "";

        let bh = baseH > 0 ? baseH : h;
        let centerR = (cbr !== undefined && cbr > 0) ? cbr : br;
        let p = `M 0 0 `;
        // 1. Left notch
        p += `L 0 ${bh} `;
        p += `L ${lW - fw - br} ${bh} `;
        p += `C ${lW - fw - br * 0.45} ${bh}, ${lW - fw} ${bh - br * 0.45}, ${lW - fw} ${bh - br} `;
        if (bh - br > fh + tb)
            p += `L ${lW - fw} ${fh + tb} `;

        p += `C ${lW - fw} ${fh * 0.45 + tb}, ${lW - fw * 0.55} ${tb}, ${lW} ${tb} `;
        // 2. Bridge 1
        p += `L ${cX} ${tb} `;
        // 3. Flare into center notch
        p += `C ${cX + fw * 0.55} ${tb}, ${cX + fw} ${fh * 0.45 + tb}, ${cX + fw} ${fh + tb} `;
        if (cH - centerR > fh + tb)
            p += `L ${cX + fw} ${cH - centerR} `;

        p += `C ${cX + fw} ${cH - centerR * 0.45}, ${cX + fw + centerR * 0.45} ${cH}, ${cX + fw + centerR} ${cH} `;
        // 4. Center notch bottom
        p += `L ${cX + cW - fw - centerR} ${cH} `;
        p += `C ${cX + cW - fw - centerR * 0.45} ${cH}, ${cX + cW - fw} ${cH - centerR * 0.45}, ${cX + cW - fw} ${cH - centerR} `;
        if (cH - centerR > fh + tb)
            p += `L ${cX + cW - fw} ${fh + tb} `;

        p += `C ${cX + cW - fw} ${fh * 0.45 + tb}, ${cX + cW - fw * 0.55} ${tb}, ${cX + cW} ${tb} `;
        // 5. Bridge 2
        let rX = w - rW;
        p += `L ${rX} ${tb} `;
        // 6. Flare into right notch
        p += `C ${rX + fw * 0.55} ${tb}, ${rX + fw} ${fh * 0.45 + tb}, ${rX + fw} ${fh + tb} `;
        if (bh - br > fh + tb)
            p += `L ${rX + fw} ${bh - br} `;

        p += `C ${rX + fw} ${bh - br * 0.45}, ${rX + fw + br * 0.45} ${bh}, ${rX + fw + br} ${bh} `;
        // 7. Right notch and close
        p += `L ${w} ${bh} `;
        p += `L ${w} 0 `;
        p += `Z`;
        return p;
    }

    LinearGradient {
        id: convexGradientDef
        x1: 0; y1: 0; x2: 0; y2: Math.max(1, root.height)
        GradientStop { position: 0.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Theme.barBgAlpha * 0.95) }
        GradientStop { position: 1.0; color: Qt.rgba(Theme.bgSecondary.r, Theme.bgSecondary.g, Theme.bgSecondary.b, Theme.barBgAlpha * 0.7) }
    }

    Shape {
        id: visibleShape

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: root.enableShadow && HyprlandService.hyprShadow && root.opacity > 0.001
        layer.smooth: root.enableShadow
        layer.samples: root.enableShadow ? 4 : 1

        ShapePath {
            strokeWidth: root.borderWidth
            strokeColor: root.borderColor
            fillColor: SettingsService.barGlassMode === "gradient" ? "transparent" : root.color
            fillGradient: SettingsService.barGlassMode === "gradient" ? convexGradientDef : null

            PathSvg {
                path: root.getPath(root.width, root.height, root.leftW, root.centerX, root.centerW, root.rightW, root.topBezel, root.flareWidth, root.flareHeight, root.bottomRadius, root.centerHeight, root.baseHeight, root.centerBottomRadius)
            }
        }

        // Specular highlight along top rim in Liquid Glass mode
        ShapePath {
            strokeWidth: Theme.isLiquidGlass ? 1.5 : 0
            strokeColor: Theme.isLiquidGlass ? Theme.liquidGlassEffectiveGloss : "transparent"
            fillColor: "transparent"

            PathSvg {
                path: Theme.isLiquidGlass ? (
                    `M 0 ${root.topBezel > 0 ? root.topBezel : 1} ` +
                    `L ${root.leftW} ${root.topBezel > 0 ? root.topBezel : 1} ` +
                    `L ${root.centerX} ${root.topBezel > 0 ? root.topBezel : 1} ` +
                    `L ${root.centerX + root.centerW} ${root.topBezel > 0 ? root.topBezel : 1} ` +
                    `L ${root.width} ${root.topBezel > 0 ? root.topBezel : 1}`
                ) : ""
            }
        }

        layer.effect: MultiEffect {
            shadowEnabled: root.enableShadow && HyprlandService.hyprShadow && !DisplayProfileService.gameModeActive && (SystemInfoService.powerProfile !== "power-saver") && root.opacity > 0.001
            shadowColor: Qt.rgba(Theme.shadow.r, Theme.shadow.g, Theme.shadow.b, Theme.isDark ? 1 : Math.min(1, Theme.shadow.a * 1.6))
            blurMax: HyprlandService.hyprShadowRange
            shadowBlur: 1
            shadowVerticalOffset: 0
            shadowHorizontalOffset: 0
        }

    }

    Behavior on color {
        ColorAnimation {
            duration: Constants.animNormal
        }

    }

}
