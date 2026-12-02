import QtQuick
import ".."

// Marco contenedor Liquid Glass con arrastre libre, imán de alineación y escala global
Item {
    id: frame

    required property var theme
    required property string widgetId
    required property string widgetTitle
    required property string widgetIcon
    required property int baseWidth
    required property int baseHeight
    required property real defaultX
    required property real defaultY
    required property real minX
    required property real minY
    required property real maxX
    required property real maxY
    required property real snapCenterX
    required property real snapCenterY
    property bool widgetActive: false

    default property alias contentData: innerContent.data

    readonly property real scaleFactor: Math.max(0.75, Math.min(1.35, (theme.widgetsScalePct || 100) / 100.0))
    readonly property int scaledW: Math.round(baseWidth * scaleFactor)
    readonly property int scaledH: Math.round(baseHeight * scaleFactor)
    readonly property int cardRadius: Math.round(Math.min(26, Math.max(16, theme.windowRadius * 0.85)))
    readonly property real surfaceAlpha: Math.max(0.35, Math.min(1.0, (theme.widgetsOpacityPct || 86) / 100.0))

    readonly property var savedEntry: (theme && theme.widgetPositionsMap && theme.widgetPositionsMap[widgetId])
        ? theme.widgetPositionsMap[widgetId]
        : null

    readonly property real clampedMaxX: Math.max(minX, maxX - scaledW)
    readonly property real clampedMaxY: Math.max(minY, maxY - scaledH)
    readonly property real targetX: Math.max(minX, Math.min(clampedMaxX, savedEntry ? savedEntry.x : defaultX))
    readonly property real targetY: Math.max(minY, Math.min(clampedMaxY, savedEntry ? savedEntry.y : defaultY))

    property real liveX: 0
    property real liveY: 0
    property bool dragging: false
    property bool snapAlignedX: false
    property bool snapAlignedY: false
    readonly property bool isHovered: frameHover.hovered

    function triggerImpulse(kind, power) {
        if (widgetWaveVessel) {
            widgetWaveVessel.triggerImpulse(kind || "tab", power !== undefined ? power : 0.6);
        }
    }

    visible: widgetActive
    enabled: widgetActive
    width: widgetActive ? scaledW : 0
    height: widgetActive ? scaledH : 0
    x: dragging ? Math.round(liveX) : Math.round(targetX)
    y: dragging ? Math.round(liveY) : Math.round(targetY)
    z: dragging ? 40 : 10

    HoverHandler {
        id: frameHover
    }

    Item {
        id: scaledSurface
        width: frame.baseWidth
        height: frame.baseHeight
        transform: Scale {
            origin.x: 0
            origin.y: 0
            xScale: frame.scaleFactor
            yScale: frame.scaleFactor
        }

        // Base Liquid Glass «Marea Viva» derivada exclusivamente de tokens del tema activo
        Item {
            id: glassCard
            anchors.fill: parent
            clip: false

            NimboWaveVessel {
                id: widgetWaveVessel
                anchors.fill: parent
                z: 0
                theme: frame.theme
                vesselActive: frame.widgetActive
                continuousBreathing: false
                autoTrackWindowFocusText: frame.widgetId === "notes"
                mode: "card"
                edgeOffset: 0.0
                cornerRadius: frame.cardRadius
                hasCrater: false
                sideBleed: 10.0
                fillColor: Qt.rgba(
                    frame.theme.surfaceCard.r,
                    frame.theme.surfaceCard.g,
                    frame.theme.surfaceCard.b,
                    frame.surfaceAlpha
                )
                strokeColor: frame.dragging
                    ? frame.theme.accent
                    : (frame.isHovered && !frame.theme.widgetsLocked
                        ? Qt.rgba(frame.theme.accent.r, frame.theme.accent.g, frame.theme.accent.b, 0.45)
                        : frame.theme.borderSubtle)
                strokeWidth: frame.dragging ? 1.5 : 1.0
                highlightEdge: frame.dragging
            }

            Connections {
                target: frame.theme
                function onAudioBeatEpochChanged() {
                    if (frame.widgetId === "media" && frame.widgetActive && widgetWaveVessel) {
                        const power = Math.max(0.28, Math.min(0.65, 0.28 + (frame.theme.audioBassLevel || 0) * 0.45));
                        widgetWaveVessel.triggerImpulse("char", power);
                    }
                }
            }

            // Sensor base de arrastre libre (debajo de los controles interactivos internos)
            MouseArea {
                id: dragArea
                anchors.fill: parent
                z: 1
                acceptedButtons: Qt.LeftButton
                cursorShape: frame.theme.widgetsLocked
                    ? Qt.ArrowCursor
                    : (frame.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor)

                property real startPtX: 0
                property real startPtY: 0
                property real startFrameX: 0
                property real startFrameY: 0

                onPressed: mouse => {
                    if (frame.theme.widgetsLocked || !frame.parent) {
                        mouse.accepted = false;
                        return;
                    }
                    const pt = mapToItem(frame.parent, mouse.x, mouse.y);
                    startPtX = pt.x;
                    startPtY = pt.y;
                    startFrameX = frame.targetX;
                    startFrameY = frame.targetY;
                    frame.liveX = startFrameX;
                    frame.liveY = startFrameY;
                    frame.snapAlignedX = false;
                    frame.snapAlignedY = false;
                    frame.dragging = true;
                    widgetWaveVessel.triggerImpulse("tab", 0.75);
                }

                onPositionChanged: mouse => {
                    if (!frame.dragging || !frame.parent) return;
                    const pt = mapToItem(frame.parent, mouse.x, mouse.y);
                    let nx = startFrameX + (pt.x - startPtX);
                    let ny = startFrameY + (pt.y - startPtY);
                    nx = Math.max(frame.minX, Math.min(frame.clampedMaxX, nx));
                    ny = Math.max(frame.minY, Math.min(frame.clampedMaxY, ny));

                    const snapDist = 10;
                    const cX = frame.snapCenterX - frame.scaledW * 0.5;
                    const cY = frame.snapCenterY - frame.scaledH * 0.5;
                    let ax = false;
                    let ay = false;

                    if (Math.abs(nx - frame.minX) <= snapDist) nx = frame.minX;
                    else if (Math.abs(nx - frame.clampedMaxX) <= snapDist) nx = frame.clampedMaxX;
                    else if (Math.abs(nx - cX) <= snapDist) { nx = cX; ax = true; }

                    if (Math.abs(ny - frame.minY) <= snapDist) ny = frame.minY;
                    else if (Math.abs(ny - frame.clampedMaxY) <= snapDist) ny = frame.clampedMaxY;
                    else if (Math.abs(ny - cY) <= snapDist) { ny = cY; ay = true; }

                    frame.liveX = nx;
                    frame.liveY = ny;
                    frame.snapAlignedX = ax;
                    frame.snapAlignedY = ay;
                }

                onReleased: {
                    if (!frame.dragging) return;
                    const finalX = Math.round(frame.liveX);
                    const finalY = Math.round(frame.liveY);
                    frame.dragging = false;
                    frame.snapAlignedX = false;
                    frame.snapAlignedY = false;
                    widgetWaveVessel.triggerImpulse("submit", 0.85);
                    frame.theme.setWidgetPosition(frame.widgetId, finalX, finalY);
                }

                onCanceled: {
                    frame.dragging = false;
                    frame.snapAlignedX = false;
                    frame.snapAlignedY = false;
                }
            }

            // Contenido del widget por encima del sensor de arrastre
            Item {
                id: innerContent
                anchors.fill: parent
                z: 2
                clip: true
            }

            // Píldora indicadora de arrastre/coordenadas visible al posar o mover
            Rectangle {
                id: dragHintBadge
                z: 8
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: 6
                visible: !frame.theme.widgetsLocked && (frame.dragging || frame.isHovered)
                opacity: (frame.dragging || frame.isHovered) ? 0.94 : 0.0
                height: 20
                width: Math.min(parent.width - 28, dragBadgeRow.implicitWidth + 16)
                radius: 10
                color: frame.dragging
                    ? frame.theme.accent
                    : Qt.rgba(frame.theme.surfaceElevated.r, frame.theme.surfaceElevated.g, frame.theme.surfaceElevated.b, 0.92)
                border.width: frame.dragging ? 0 : 1
                border.color: frame.theme.borderSubtle

                Row {
                    id: dragBadgeRow
                    anchors.centerIn: parent
                    spacing: 5

                    NimboIcon {
                        name: frame.widgetIcon
                        iconSize: 10
                        iconColor: frame.dragging ? frame.theme.pureWhite : frame.theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: frame.dragging
                            ? (frame.widgetTitle + " · " + Math.round(frame.x) + ", " + Math.round(frame.y))
                            : (frame.widgetTitle + " · Arrastra para mover")
                        color: frame.dragging ? frame.theme.pureWhite : frame.theme.textSecondary
                        font.family: frame.theme.fontMono
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
