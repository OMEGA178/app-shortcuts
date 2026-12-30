import QtQuick
import qs.modules.common

// cell look and hover effect: springy zoom, soft highlight,
// neighbours give way; the mouse area stays put, so nothing flickers
Item {
    id: face
    required property var widget   // the widget: shared hover point and cell size
    property bool hovered: false
    property bool pressed: false
    property bool held: false
    property point spot   // cell centre in widget coordinates
    property color fill
    property color hoverFill
    property color line: "transparent"

    readonly property point push: {
        const dx = spot.x - face.widget.hot.x, dy = spot.y - face.widget.hot.y
        const len = Math.hypot(dx, dy)
        if (held || len < 1 || len > face.widget.cellW * 1.25) return Qt.point(0, 0)
        return Qt.point(dx / len * 6, dy / len * 6)
    }
    width: face.widget.cellW
    height: face.widget.cellH
    x: push.x
    y: push.y
    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    scale: pressed && !held ? 0.92 : hovered ? 1.16 : 1
    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.4 } }

    onHoveredChanged: {
        if (hovered) face.widget.hot = spot
        else if (face.widget.hot === spot) face.widget.hot = Qt.point(-10000, -10000)
    }

    Hex {
        anchors.centerIn: parent
        fill: face.fill
        line: face.line
    }
    Hex {
        anchors.centerIn: parent
        fill: face.hoverFill
        line: Appearance.colors.colPrimary
        opacity: face.hovered ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
    }
}
