pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.background.widgets
import "Lang.js" as Lang

/*
 * App shortcuts in a honeycomb. Five stay visible, the rest unfold on hover.
 * Left click: launch. Double right click: remove. Hold left: rearrange.
 */
AbstractBackgroundWidget {
    id: root
    configEntryName: "appShortcuts"
    hoverEnabled: true
    visibleWhenLocked: false
    enabled: !GlobalStates.screenLocked

    // dragging an icon moves the whole widget, except while rearranging or picking
    draggable: placementStrategy === "free" && !Config.options.background.widgetsLocked && !editing && !picking
    drag.filterChildren: true
    onDraggingChanged: if (!dragging) Qt.callLater(root.commitPosition)

    readonly property int baseCount: 5
    readonly property real cellW: 78
    readonly property real cellH: cellW * 2 / Math.sqrt(3)
    readonly property real rowH: cellH * 0.75
    readonly property real pad: 14

    implicitWidth: cellW * 3 + pad * 2
    implicitHeight: rowH * 2 + cellH + pad * 2

    readonly property var apps: Array.from(root.configEntry.apps)
    property bool picking: false
    property bool editing: false
    property bool expanded: false
    property int hoverCount: 0
    property int dragIndex: -1
    readonly property bool hovering: containsMouse || hoverCount > 0

    onHoveringChanged: {
        if (hovering) { collapseTimer.stop(); expanded = true }
        else collapseTimer.restart()
    }
    Timer {
        id: collapseTimer
        interval: 450
        onTriggered: {
            if (root.hovering || root.dragIndex >= 0) return
            root.expanded = false
            root.editing = false
        }
    }

    Binding {
        target: root
        property: "z"
        value: 10000
        when: root.picking || root.expanded
        restoreMode: Binding.RestoreBindingOrValue
    }

    // one shared unfold animation: icons start in turn and can reverse halfway
    property real progress: expanded ? 1 : 0
    Behavior on progress { NumberAnimation { duration: 380 } }
    readonly property point center: Qt.point(pad + cellW, pad + rowH * 0.5)

    function spring(u) {
        const v = u - 1
        return 1 + 2.2 * v * v * v + 1.2 * v * v
    }

    // hex grid: q = column, r = row
    function cellPos(q, r) {
        return Qt.point(pad + cellW * (q + r / 2), pad + rowH * r)
    }
    readonly property var baseCells: [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1]]
    readonly property point plusPos: cellPos(0, 2)

    // free cells around the base, nearest ring first, only those on screen
    readonly property var outerPos: {
        const taken = baseCells.concat([[0, 2]]).map(c => c[0] + "," + c[1])
        const cx = pad + cellW * 1.5, cy = pad + rowH + cellH / 2
        const found = []
        for (let r = -6; r <= 8; r++) {
            for (let q = -10; q <= 10; q++) {
                if (taken.includes(q + "," + r)) continue
                const p = cellPos(q, r)
                const sx = root.targetX + p.x, sy = root.targetY + p.y
                if (sx < 0 || sy < 0 || sx + cellW > root.screenWidth || sy + cellH > root.screenHeight) continue
                const dx = p.x + cellW / 2 - cx, dy = p.y + cellH / 2 - cy
                found.push({ x: p.x, y: p.y, ring: Math.round(Math.hypot(dx, dy) / cellW), angle: Math.atan2(dy, dx) })
            }
        }
        found.sort((a, b) => a.ring - b.ring || a.angle - b.angle)
        return found
    }

    function slotPos(i) {
        if (i < 0) return plusPos
        if (i < baseCount) return cellPos(baseCells[i][0], baseCells[i][1])
        const p = outerPos[i - baseCount]
        return p ? Qt.point(p.x, p.y) : plusPos
    }

    function addApp(id) {
        if (!root.apps.includes(id)) root.configEntry.apps = root.apps.concat([id])
    }
    function removeApp(id) {
        root.configEntry.apps = root.apps.filter(a => a !== id)
    }
    function moveApp(from, x, y) {
        let best = from, bestDist = cellW
        for (let i = 0; i < root.apps.length; i++) {
            const p = slotPos(i)
            const d = Math.hypot(p.x - x, p.y - y)
            if (d < bestDist) { best = i; bestDist = d }
        }
        if (best === from) return
        const next = root.apps.slice()
        next.splice(best, 0, next.splice(from, 1)[0])
        root.configEntry.apps = next
    }

    function openPicker() {
        root.editing = false
        root.picking = true
        GlobalStates.desktopWidgetKeyboardFocus = true
    }
    function closePicker() {
        root.picking = false
        GlobalStates.desktopWidgetKeyboardFocus = false
    }
    Component.onDestruction: if (root.picking) GlobalStates.desktopWidgetKeyboardFocus = false

    // a hexagon as an image: one cached texture per colour, no per-frame geometry
    component Hex: Image {
        id: hex
        property color fill
        property color line: "transparent"
        function paint(name, c) {
            return name + "='rgb(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255)
                + ")' " + name + "-opacity='" + c.a + "'"
        }
        width: root.cellW - 6
        height: root.cellH - 6
        sourceSize: Qt.size(Math.round(width * 2), Math.round(height * 2))
        smooth: true
        mipmap: true
        source: "data:image/svg+xml;utf8," + encodeURIComponent(
            "<svg xmlns='http://www.w3.org/2000/svg' width='144' height='168' viewBox='0 0 72 84'>"
            + "<path d='M36 1 71 21.5V62.5L36 83 1 62.5V21.5Z' stroke-width='2' stroke-linejoin='round' "
            + paint("fill", fill) + " " + paint("stroke", line) + "/></svg>")
    }

    component HoverArea: MouseArea {
        id: area
        property bool counted: false
        hoverEnabled: true
        onContainsMouseChanged: {
            if (containsMouse === counted) return
            counted = containsMouse
            root.hoverCount += counted ? 1 : -1
        }
        Component.onDestruction: if (counted) root.hoverCount -= 1
    }

    // placeholders until there are five apps
    Repeater {
        model: Math.max(0, root.baseCount - root.apps.length)
        delegate: Hex {
            required property int index
            readonly property point pos: root.slotPos(root.apps.length + index)
            x: pos.x + 3
            y: pos.y + 3
            fill: "transparent"
            line: Appearance.colors.colOutlineVariant
        }
    }

    Repeater {
        model: ScriptModel { values: root.apps }
        delegate: Item {
            id: slot
            required property string modelData
            required property int index

            // reactive, so icons appear even if apps load later
            readonly property var entry: AppSearch.list.find(a => a.id === modelData) ?? null
            readonly property bool extra: index >= root.baseCount
            readonly property bool shown: !extra
                || (root.expanded && index - root.baseCount < root.outerPos.length)
            readonly property point home: shown || extra && index - root.baseCount < root.outerPos.length
                ? root.slotPos(index) : root.center
            property bool held: false

            // hx/hy: grid position (animated while rearranging), t: how far unfolded
            property real hx: home.x
            property real hy: home.y
            Behavior on hx { enabled: !slot.held; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on hy { enabled: !slot.held; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            readonly property real start: extra
                ? 0.4 * (index - root.baseCount) / Math.max(1, root.apps.length - root.baseCount - 1) : 0
            readonly property real u: extra ? Math.max(0, Math.min(1, (root.progress - start) / 0.6)) : 1
            readonly property real t: extra ? root.spring(u) : 1

            width: root.cellW
            height: root.cellH
            x: root.center.x + (hx - root.center.x) * t
            y: root.center.y + (hy - root.center.y) * t
            z: held ? 10 : extra ? 0 : 1
            opacity: Math.min(1, u * 2.5)
            scale: held ? 1.15 : 0.5 + 0.5 * t
            visible: opacity > 0
            enabled: shown

            Item {
                id: body
                anchors.fill: parent
                scale: mouse.pressed && !slot.held ? 0.94 : mouse.containsMouse ? 1.1 : 1
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                SequentialAnimation on rotation {
                    running: root.editing && !slot.held
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) body.rotation = 0
                    NumberAnimation { to: 3; duration: 110 }
                    NumberAnimation { to: -3; duration: 110 }
                }

                Hex {
                    anchors.centerIn: parent
                    fill: mouse.containsMouse ? Appearance.colors.colSecondaryContainerHover
                        : Appearance.colors.colSecondaryContainer
                    line: root.editing ? Appearance.colors.colPrimary : "transparent"
                }
                Image {
                    anchors.centerIn: parent
                    width: root.cellW * 0.54
                    height: width
                    sourceSize: Qt.size(96, 96)
                    smooth: true
                    mipmap: true
                    asynchronous: true
                    source: Quickshell.iconPath(slot.entry?.icon ?? "", "image-missing")
                }
            }

            HoverArea {
                id: mouse
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: slot.held ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                preventStealing: slot.held || root.editing
                pressAndHoldInterval: 400
                property point grab
                property bool wasHeld: false

                function startHold() {
                    root.editing = true
                    root.dragIndex = slot.index
                    slot.held = true
                    wasHeld = true
                }
                function endHold() {
                    if (!slot.held) return
                    const from = slot.index, x = slot.hx, y = slot.hy
                    slot.held = false
                    root.dragIndex = -1
                    root.moveApp(from, x, y)
                    slot.hx = Qt.binding(() => slot.home.x)
                    slot.hy = Qt.binding(() => slot.home.y)
                    if (!root.hovering) collapseTimer.restart()
                }

                onPressed: event => {
                    wasHeld = false
                    grab = Qt.point(event.x, event.y)
                    if (event.button === Qt.LeftButton && root.editing) startHold()
                }
                onPressAndHold: event => {
                    if (event.button === Qt.LeftButton && !slot.held) startHold()
                }
                onPositionChanged: event => {
                    if (!slot.held) return
                    slot.hx += event.x - grab.x
                    slot.hy += event.y - grab.y
                }
                onReleased: endHold()
                onCanceled: endHold()
                onClicked: event => {
                    if (event.button !== Qt.LeftButton || wasHeld || root.editing) return
                    slot.entry?.execute()
                }
                onDoubleClicked: event => {
                    if (event.button === Qt.RightButton) root.removeApp(slot.modelData)
                }

                // tooltip is created on hover only
                Loader {
                    anchors.fill: parent
                    active: mouse.containsMouse && !slot.held
                    sourceComponent: Item {
                        StyledToolTip {
                            extraVisibleCondition: true
                            alternativeVisibleCondition: true
                            text: slot.entry?.name ?? slot.modelData
                        }
                    }
                }
            }
        }
    }

    // add button; "done" while rearranging
    Item {
        x: root.plusPos.x
        y: root.plusPos.y
        width: root.cellW
        height: root.cellH

        Hex {
            anchors.centerIn: parent
            fill: plusArea.containsMouse ? Appearance.colors.colPrimaryHover : Appearance.colors.colPrimary
        }
        MaterialSymbol {
            anchors.centerIn: parent
            text: root.editing ? "check" : "add"
            iconSize: 30
            color: Appearance.colors.colOnPrimary
        }
        HoverArea {
            id: plusArea
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.editing) root.editing = false
                else if (root.picking) root.closePicker()
                else root.openPicker()
            }
        }
    }

    // list of all applications
    Loader {
        active: root.picking
        z: 20
        x: root.targetX + root.width + 328 <= root.screenWidth ? root.width + 8 : -328
        y: Math.max(-root.targetY, Math.min(0, root.screenHeight - root.targetY - 420))

        sourceComponent: Rectangle {
            id: picker
            width: 320
            height: 420
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer0
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            // keys typed here must not reach the widget canvas
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) root.closePicker()
                event.accepted = true
            }

            readonly property var results: search.text.trim() === ""
                ? Array.from(AppSearch.list).sort((a, b) => a.name.localeCompare(b.name))
                : AppSearch.fuzzyQuery(search.text.trim())

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                preventStealing: true
            }

            Rectangle {
                id: searchBox
                anchors { top: parent.top; left: parent.left; right: closeButton.left; margins: 10 }
                height: 38
                radius: height / 2
                color: Appearance.colors.colLayer1

                TextInput {
                    id: search
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: Appearance.colors.colOnLayer1
                    font.pixelSize: Appearance.font.pixelSize.normal
                    onActiveFocusChanged: if (activeFocus) GlobalStates.desktopWidgetKeyboardFocus = true
                    Component.onCompleted: Qt.callLater(() => search.forceActiveFocus())

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        text: Lang.t.search
                        color: Appearance.colors.colSubtext
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onPressed: {
                        GlobalStates.desktopWidgetKeyboardFocus = true
                        search.forceActiveFocus()
                    }
                }
            }

            MouseArea {
                id: closeButton
                anchors { right: parent.right; rightMargin: 10; verticalCenter: searchBox.verticalCenter }
                width: 30
                height: 30
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closePicker()
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "close"
                    iconSize: 22
                    color: Appearance.colors.colOnLayer0
                }
            }

            StyledListView {
                anchors { top: searchBox.bottom; bottom: parent.bottom; left: parent.left; right: parent.right; margins: 8 }
                clip: true
                spacing: 2
                model: ScriptModel { values: picker.results }

                delegate: MouseArea {
                    id: row
                    required property var modelData
                    readonly property bool added: root.apps.includes(modelData.id)
                    width: ListView.view.width
                    height: 44
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.addApp(modelData.id)

                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.rounding.small
                        color: row.containsMouse ? Appearance.colors.colLayer1Hover : "transparent"
                    }
                    Image {
                        id: rowIcon
                        anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                        width: 30
                        height: 30
                        sourceSize: Qt.size(64, 64)
                        source: Quickshell.iconPath(row.modelData.icon, "image-missing")
                    }
                    StyledText {
                        anchors { left: rowIcon.right; right: mark.left; margins: 10; verticalCenter: parent.verticalCenter }
                        text: row.modelData.name
                        elide: Text.ElideRight
                        color: Appearance.colors.colOnLayer0
                    }
                    MaterialSymbol {
                        id: mark
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: row.added ? "check" : "add"
                        iconSize: 20
                        color: row.added ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                    }
                }
            }
        }
    }
}
