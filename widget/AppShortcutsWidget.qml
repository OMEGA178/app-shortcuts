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
 * App launchers in a honeycomb: favourites in the top row, coloured groups below.
 * Left click: launch. Right click: menu (move, new group, remove). Hold left: rearrange.
 * Groups: drag an icon onto a group, next to one of its apps, or onto "+" for a new group.
 * Hover a group to see its apps below; drag one back to the main rows to take it out.
 */
AbstractBackgroundWidget {
    id: root
    configEntryName: "appShortcuts"
    hoverEnabled: true
    visibleWhenLocked: false
    enabled: !GlobalStates.screenLocked

    // no selection frame; an unselected widget also survives the Delete key
    onSelectedChanged: if (selected) selected = false
    // dragging an icon moves the whole widget, except while rearranging or picking
    draggable: placementStrategy === "free" && !Config.options.background.widgetsLocked && !editing && !picking
    drag.filterChildren: true
    onDraggingChanged: if (!dragging) Qt.callLater(root.commitPosition)

    readonly property int baseCount: 5
    readonly property real cellW: 78
    readonly property real cellH: cellW * 2 / Math.sqrt(3)
    readonly property real rowH: cellH * 0.75
    readonly property real pad: 14

    // fixed rows: favourites, groups, then ungrouped apps and the open group
    readonly property int groupsPerRow: 7
    readonly property int extrasPerRow: 6
    implicitWidth: cellW * 6 + pad * 2
    implicitHeight: cellH + pad * 2

    readonly property var apps: Array.from(root.configEntry.apps)
    readonly property var groups: Array.from(root.configEntry.groups)
    property bool picking: false
    property bool editing: false
    property bool expanded: false
    property int hoverCount: 0
    property string dragId: ""
    property int openGroup: -1
    property int wantedGroup: -1
    property int namingGroup: -1
    property bool adding: false
    // icon menu: which app moves, from where (-1: main rows) and where to show it
    property string menuId: ""
    property int menuFrom: -1
    property point menuAt: Qt.point(0, 0)
    // centre of the hovered cell: its neighbours move slightly away
    property point hot: Qt.point(-10000, -10000)
    readonly property bool hovering: containsMouse || hoverCount > 0

    // while expanded the whole box counts as hovered, including the gaps
    readonly property rect reach: {
        const points = [plusPos, slotPos(0)].concat(Array.from(islandPos))
        for (let g = 0; g < groups.length; g++) points.push(groupPos(g))
        for (let i = baseCount; i < apps.length; i++) points.push(slotPos(i))
        const xs = points.map(p => p.x), ys = points.map(p => p.y)
        const left = Math.min(0, ...xs) - 20, top = Math.min(0, ...ys) - 36
        return Qt.rect(left, top, Math.max(width, Math.max(...xs) + cellW + 20) - left,
                       Math.max(height, Math.max(...ys) + cellH + 20) - top)
    }
    containmentMask: QtObject {
        function contains(point: point): bool {
            const r = root.expanded ? root.reach : Qt.rect(0, 0, root.width, root.height)
            return point.x >= r.x && point.y >= r.y && point.x <= r.x + r.width && point.y <= r.y + r.height
        }
    }

    readonly property var palette: ["#ef6c6c", "#f0a04b", "#e5d05a", "#6cc070", "#4fb8c9", "#6c8cef", "#b07ce8", "#e87cb4"]
    function groupColor(g) { return groups[g]?.color ?? palette[Math.max(0, g) % palette.length] }
    onNamingGroupChanged: if (!picking) GlobalStates.desktopWidgetKeyboardFocus = namingGroup >= 0

    readonly property var presets: [
        { name: Lang.t.games, icon: "sports_esports" },
        { name: Lang.t.internet, icon: "public" },
        { name: Lang.t.tools, icon: "build" },
        { name: Lang.t.system, icon: "settings" },
        { name: Lang.t.media, icon: "movie" },
        { name: Lang.t.work, icon: "code" },
        { name: Lang.t.other, icon: "folder" }
    ]

    onHoveringChanged: {
        if (hovering) { collapseTimer.stop(); expanded = true }
        else collapseTimer.restart()
    }
    Timer {
        id: collapseTimer
        interval: 900
        onTriggered: {
            if (root.hovering || root.dragId !== "" || root.namingGroup >= 0) return
            root.expanded = false
            root.editing = false
            root.namingGroup = -1
            root.adding = false
            root.menuId = ""
        }
    }
    // short delay so that crossing another group does not switch the open one
    Timer {
        id: groupTimer
        interval: root.openGroup < 0 ? 60 : 220
        onTriggered: root.openGroup = root.wantedGroup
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
    onProgressChanged: if (progress === 0) openGroup = -1
    property real islandProgress: 0
    NumberAnimation {
        id: islandAnim
        target: root; property: "islandProgress"
        from: 0; to: 1; duration: 340
    }
    onOpenGroupChanged: if (openGroup >= 0) islandAnim.restart()
    readonly property point center: Qt.point(width / 2 - cellW / 2, pad)

    function spring(u) {
        const v = u - 1
        return 1 + 2.2 * v * v * v + 1.2 * v * v
    }

    // cell i of "count" in a centred row; rows interlock like a honeycomb
    function rowPos(row, count, i) {
        const shift = (count + row) % 2 === 0 ? cellW / 2 : 0
        return Qt.point(width / 2 - count * cellW / 2 + i * cellW + shift, pad + rowH * row)
    }
    readonly property int groupRows: Math.ceil(groups.length / groupsPerRow)
    readonly property int extraApps: Math.max(0, apps.length - baseCount)
    readonly property int lastRow: groupRows + Math.ceil(extraApps / extrasPerRow)
    readonly property int extraCount: groups.length + extraApps

    function slotPos(i) {
        if (i < baseCount) return rowPos(0, baseCount, i)
        const k = i - baseCount, row = Math.floor(k / extrasPerRow)
        return rowPos(1 + groupRows + row, Math.min(extrasPerRow, extraApps - row * extrasPerRow), k % extrasPerRow)
    }
    function groupPos(g) {
        const row = Math.floor(g / groupsPerRow)
        return rowPos(1 + row, Math.min(groupsPerRow, groups.length - row * groupsPerRow), g % groupsPerRow)
    }
    // the "+" button at the end of the favourites row
    readonly property point plusPos: Qt.point(width / 2 + baseCount * cellW / 2 - 8, pad)

    // open group: under the widget, below its cell (above it near the bottom of the screen)
    readonly property var islandPos: {
        const group = groups[openGroup]
        if (!group || group.apps.length === 0) return []
        const n = group.apps.length, perRow = Math.min(4, n), rows = Math.ceil(n / perRow)
        const blockWidth = cellW * (perRow + (rows > 1 ? 0.5 : 0))
        let top = pad + rowH * (lastRow + 1) + 48
        if (targetY + top + rowH * (rows - 1) + cellH > screenHeight) top = pad - rowH * rows - 48
        const wanted = groupPos(openGroup).x + cellW / 2 - blockWidth / 2
        const left = Math.max(-targetX, Math.min(wanted, screenWidth - targetX - blockWidth))
        return group.apps.map((a, i) => {
            const row = Math.floor(i / perRow)
            return Qt.point(left + cellW * (i % perRow + (row % 2) / 2), top + rowH * row)
        })
    }

    function copyGroups() { return JSON.parse(JSON.stringify(groups)) }
    function save(nextApps, nextGroups) {
        if (nextGroups.length !== groups.length) {
            root.openGroup = -1
            root.namingGroup = -1
            groupTimer.stop()
        }
        root.configEntry.apps = nextApps
        root.configEntry.groups = nextGroups
    }

    function hasApp(id) {
        return root.apps.includes(id) || root.groups.some(g => g.apps.includes(id))
    }
    function addApp(id) {
        if (!hasApp(id)) root.configEntry.apps = root.apps.concat([id])
    }
    function removeApp(id) {
        save(root.apps.filter(a => a !== id),
             copyGroups().map(g => Object.assign(g, { apps: g.apps.filter(a => a !== id) })))
    }
    function dissolveGroup(g) {
        const next = copyGroups()
        const gone = next.splice(g, 1)[0]
        if (gone) save(root.apps.concat(gone.apps), next)
    }
    function addGroup(ids) {
        const next = copyGroups()
        next.push({ name: Lang.t.group + " " + (next.length + 1), icon: "folder", color: palette[next.length % palette.length], apps: ids })
        save(root.apps.filter(a => !ids.includes(a)), next)
        root.adding = false
        root.namingGroup = next.length - 1
    }
    function editGroup(g, changes) {
        const next = copyGroups()
        if (!next[g]) return
        Object.assign(next[g], changes)
        root.configEntry.groups = next
    }

    // move from the menu: to >= 0 group, -1 main rows, -2 new group
    function moveTo(id, to) {
        const nextApps = root.apps.filter(a => a !== id)
        const nextGroups = copyGroups().map(g => Object.assign(g, { apps: g.apps.filter(a => a !== id) }))
        root.menuId = ""
        if (to === -1) nextApps.push(id)
        else if (to >= 0) nextGroups[to].apps.push(id)
        else nextGroups.push({ name: Lang.t.group + " " + (nextGroups.length + 1), icon: "folder",
                               color: palette[nextGroups.length % palette.length], apps: [id] })
        save(nextApps, nextGroups)
        if (to >= 0) { root.openGroup = to; root.wantedGroup = to }
        if (to === -2) root.namingGroup = nextGroups.length - 1
    }
    function openMenu(id, from, x, y) {
        if (root.menuId === id) { root.menuId = ""; return }
        root.adding = false
        root.namingGroup = -1
        groupTimer.stop()
        root.menuFrom = from
        root.menuAt = Qt.point(x, y)
        root.menuId = id
    }

    // group that an icon from the main rows joins when dropped here (-1: none):
    // on a group cell, or right next to an app of the open group
    function joinTarget(x, y) {
        const dist = p => Math.hypot(p.x - x, p.y - y)
        for (let g = 0; g < groups.length; g++)
            if (dist(groupPos(g)) < cellW * 0.7) return g
        if (openGroup < 0 || islandPos.length === 0) return -1
        const near = Math.min(...Array.from(islandPos).map(dist))
        const main = [plusPos]
        for (let i = 0; i < apps.length; i++) main.push(slotPos(i))
        return near < cellW * 1.6 && near < Math.min(...main.map(dist)) ? openGroup : -1
    }

    // dropping an icon: into a group, into a new one, out of a group, or reorder
    function drop(id, fromGroup, x, y) {
        const dist = p => Math.hypot(p.x - x, p.y - y)
        const nextApps = root.apps.slice()
        const nextGroups = copyGroups()
        const join = fromGroup < 0 ? joinTarget(x, y) : -1
        const take = () => {
            if (fromGroup < 0) nextApps.splice(nextApps.indexOf(id), 1)
            else nextGroups[fromGroup].apps.splice(nextGroups[fromGroup].apps.indexOf(id), 1)
        }

        if (join >= 0) {
            take()
            nextGroups[join].apps.push(id)
            save(nextApps, nextGroups)
            return
        }
        for (let g = 0; g < nextGroups.length; g++) {
            if (g === fromGroup || dist(groupPos(g)) >= cellW * 0.7) continue
            take()
            nextGroups[g].apps.push(id)
            save(nextApps, nextGroups)
            return
        }
        if (fromGroup < 0 && dist(plusPos) < cellW * 0.7) {
            addGroup([id])
            return
        }

        // nearest place in the list the icon came from
        const list = fromGroup < 0 ? nextApps : nextGroups[fromGroup].apps
        const places = fromGroup < 0 ? list.map((a, i) => slotPos(i)) : root.islandPos
        const from = list.indexOf(id)
        let best = -1, bestDist = cellW * 0.8
        places.forEach((p, i) => { if (dist(p) < bestDist) { best = i; bestDist = dist(p) } })
        if (best >= 0) {
            list.splice(best, 0, list.splice(from, 1)[0])
        } else if (fromGroup >= 0) {
            const main = [plusPos]
            for (let i = 0; i < Math.max(baseCount, apps.length + 1); i++) main.push(slotPos(i))
            if (!main.some(p => dist(p) < cellW)) return
            take()
            nextApps.push(id)
        } else return
        save(nextApps, nextGroups)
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

    // one launcher: the main rows first, then the open group
    Repeater {
        model: ScriptModel { values: root.apps.concat(root.groups[root.openGroup]?.apps ?? []) }
        delegate: Item {
            id: slot
            required property string modelData
            required property int index
            readonly property int group: index < root.apps.length ? -1 : root.openGroup
            readonly property int place: island ? index - root.apps.length : index

            // reactive, so icons appear even if apps load later
            readonly property var entry: AppSearch.list.find(a => a.id === modelData) ?? null
            readonly property bool island: group >= 0
            readonly property bool extra: island || place >= root.baseCount
            readonly property int order: island ? place : root.groups.length + place - root.baseCount
            readonly property int count: island ? (root.groups[group]?.apps.length ?? 1) : root.extraCount
            readonly property bool shown: !extra || root.expanded
            readonly property point origin: island ? root.groupPos(group) : root.center
            readonly property point home: island ? (root.islandPos[place] ?? origin) : root.slotPos(place)
            property bool held: false
            readonly property int target: held && !island ? root.joinTarget(hx, hy) : -1
            readonly property int tone: island ? group : target

            // hx/hy: grid position (animated while rearranging), t: how far unfolded
            property real hx: home.x
            property real hy: home.y
            Behavior on hx { enabled: !slot.held; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on hy { enabled: !slot.held; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            readonly property real start: extra ? 0.4 * order / Math.max(1, count - 1) : 0
            readonly property real u: !extra ? 1 : Math.max(0, Math.min(1,
                ((island ? Math.min(root.islandProgress, root.progress) : root.progress) - start) / 0.6))
            readonly property real t: extra ? root.spring(u) : 1

            width: root.cellW
            height: root.cellH
            x: origin.x + (hx - origin.x) * t
            y: origin.y + (hy - origin.y) * t
            z: held ? 10 : mouse.containsMouse ? 5 : island ? 3 : extra ? 0 : 1
            opacity: Math.min(1, u * 2.5) * (root.openGroup >= 0 && !island && extra && !held ? 0.55 : 1)
            scale: held ? 1.15 : 0.5 + 0.5 * t
            visible: opacity > 0
            enabled: shown

            HexBody {
                widget: root
                id: body
                spot: Qt.point(slot.hx + root.cellW / 2, slot.hy + root.cellH / 2)
                hovered: mouse.containsMouse
                pressed: mouse.pressed
                held: slot.held
                fill: slot.tone >= 0 ? Qt.tint(Appearance.colors.colSecondaryContainer, Qt.alpha(root.groupColor(slot.tone), 0.45))
                    : Appearance.colors.colSecondaryContainer
                hoverFill: Appearance.colors.colSecondaryContainerHover
                line: slot.tone >= 0 ? root.groupColor(slot.tone) : root.editing ? Appearance.colors.colPrimary : "transparent"

                SequentialAnimation on rotation {
                    running: root.editing && !slot.held
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) body.rotation = 0
                    NumberAnimation { to: 3; duration: 110 }
                    NumberAnimation { to: -3; duration: 110 }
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
                    scale: mouse.containsMouse ? 1.08 : 1
                    Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 3 } }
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
                    root.dragId = slot.modelData
                    slot.held = true
                    wasHeld = true
                }
                function endHold() {
                    if (!slot.held) return
                    const id = slot.modelData, from = slot.group, x = slot.hx, y = slot.hy
                    slot.held = false
                    root.dragId = ""
                    slot.hx = Qt.binding(() => slot.home.x)
                    slot.hy = Qt.binding(() => slot.home.y)
                    // save after the event ends: it may destroy this item
                    Qt.callLater(root.drop, id, from, x, y)
                    if (!root.hovering) collapseTimer.restart()
                }

                onPressed: event => {
                    wasHeld = false
                    if (event.button === Qt.LeftButton) root.menuId = ""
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
                    if (!slot.island && slot.target >= 0) root.openGroup = slot.target
                }
                onReleased: endHold()
                onCanceled: endHold()
                onClicked: event => {
                    if (event.button === Qt.RightButton) {
                        if (!slot.held) root.openMenu(slot.modelData, slot.group, slot.hx, slot.hy)
                        return
                    }
                    if (wasHeld || root.editing) return
                    slot.entry?.execute()
                }

                // tooltip is created on hover only
                Loader {
                    anchors.fill: parent
                    active: mouse.containsMouse && !slot.held && root.menuId === ""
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

    // name of the open group
    Rectangle {
        readonly property var spots: Array.from(root.islandPos)
        visible: root.openGroup >= 0 && spots.length > 0
        opacity: Math.min(root.islandProgress, root.progress)
        x: spots.length ? (Math.min(...spots.map(p => p.x)) + Math.max(...spots.map(p => p.x)) + root.cellW - width) / 2 : 0
        y: spots.length ? Math.min(...spots.map(p => p.y)) - height - 2 : 0
        z: 6
        width: title.implicitWidth + 24
        height: 26
        radius: 13
        color: root.groupColor(root.openGroup)
        StyledText {
            id: title
            anchors.centerIn: parent
            text: root.groups[root.openGroup]?.name ?? ""
            font.weight: Font.Bold
            color: "#16181e"
        }
    }

    // group cells
    Repeater {
        model: root.groups.length
        delegate: Item {
            id: folder
            required property int index
            readonly property var info: root.groups[index]
            readonly property point home: root.groupPos(index)
            readonly property real start: 0.4 * index / Math.max(1, root.extraCount - 1)
            readonly property real u: Math.max(0, Math.min(1, (root.progress - start) / 0.6))
            readonly property real t: root.spring(u)

            width: root.cellW
            height: root.cellH
            x: root.center.x + (home.x - root.center.x) * t
            y: root.center.y + (home.y - root.center.y) * t
            z: folderArea.containsMouse ? 5 : 2
            opacity: Math.min(1, u * 2.5)
            scale: 0.5 + 0.5 * t
            visible: opacity > 0
            enabled: root.expanded

            HexBody {
                widget: root
                spot: Qt.point(folder.home.x + root.cellW / 2, folder.home.y + root.cellH / 2)
                hovered: folderArea.containsMouse
                pressed: folderArea.pressed
                fill: root.groupColor(folder.index)
                hoverFill: Qt.lighter(root.groupColor(folder.index), 1.15)
                line: root.openGroup === folder.index || root.editing ? "white" : "transparent"

                Column {
                    anchors.centerIn: parent
                    MaterialSymbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: folder.info?.icon ?? "folder"
                        iconSize: 26
                        color: "#16181e"
                    }
                    StyledText {
                        width: root.cellW - 16
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: folder.info?.name ?? ""
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: "#16181e"
                    }
                }
            }

            HoverArea {
                id: folderArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: {
                    if (containsMouse && root.dragId === "") {
                        root.wantedGroup = folder.index
                        groupTimer.restart()
                    } else if (root.wantedGroup === folder.index) groupTimer.stop()
                }
                onClicked: event => {
                    root.openGroup = folder.index
                    if (event.button === Qt.RightButton || root.editing) root.namingGroup = folder.index
                }

                Loader {
                    anchors.fill: parent
                    active: folderArea.containsMouse && root.namingGroup < 0 && root.openGroup !== folder.index
                    sourceComponent: Item {
                        StyledToolTip {
                            extraVisibleCondition: true
                            alternativeVisibleCondition: true
                            text: (folder.info?.name ?? "") + " · " + Lang.t.settingsHint
                        }
                    }
                }
            }
        }
    }

    // group settings: name, colour, icon, delete
    Loader {
        active: root.namingGroup >= 0 && root.expanded
        z: 30
        readonly property point at: root.groupPos(Math.max(0, root.namingGroup))
        x: root.targetX + at.x + root.cellW + 248 <= root.screenWidth ? at.x + root.cellW + 8 : at.x - 248
        y: Math.max(-root.targetY, Math.min(at.y - 60, root.screenHeight - root.targetY - 240))

        sourceComponent: Rectangle {
            width: 240
            height: column.implicitHeight + 20
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer0
            border.width: 2
            border.color: root.groupColor(root.namingGroup)

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) root.namingGroup = -1
                event.accepted = true
            }
            HoverArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                preventStealing: true
            }
            Column {
                id: column
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 10 }
                spacing: 10

                Rectangle {
                    width: parent.width
                    height: 34
                    radius: 17
                    color: Appearance.colors.colLayer1

                    HoverArea {
                        anchors.fill: parent
                        cursorShape: Qt.IBeamCursor
                        onPressed: {
                            GlobalStates.desktopWidgetKeyboardFocus = true
                            name.forceActiveFocus()
                        }
                    }
                    TextInput {
                        id: name
                        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        maximumLength: 24
                        color: Appearance.colors.colOnLayer1
                        font.pixelSize: Appearance.font.pixelSize.normal
                        Component.onCompleted: {
                            text = root.groups[root.namingGroup]?.name ?? ""
                            Qt.callLater(() => { name.forceActiveFocus(); name.selectAll() })
                        }
                        onTextEdited: root.editGroup(root.namingGroup, { name: text })
                        onAccepted: root.namingGroup = -1
                    }
                }
                Grid {
                    columns: 8
                    spacing: 4
                    Repeater {
                        model: root.palette
                        delegate: HoverArea {
                            id: swatch
                            required property string modelData
                            width: 24
                            height: 24
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.editGroup(root.namingGroup, { color: swatch.modelData })
                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                color: swatch.modelData
                                border.width: root.groupColor(root.namingGroup) == swatch.modelData ? 3 : 0
                                border.color: "white"
                            }
                        }
                    }
                }
                Row {
                    spacing: 4
                    Repeater {
                        model: root.presets
                        delegate: HoverArea {
                            id: choice
                            required property var modelData
                            width: 28
                            height: 28
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.editGroup(root.namingGroup, { icon: choice.modelData.icon })
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: choice.modelData.icon
                                iconSize: 22
                                color: root.groups[root.namingGroup]?.icon === choice.modelData.icon
                                    ? root.groupColor(root.namingGroup) : Appearance.colors.colSubtext
                            }
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: 30
                    HoverArea {
                        anchors.left: parent.left
                        width: 110
                        height: parent.height
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.dissolveGroup(root.namingGroup)
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Lang.t.deleteGroup
                            color: Appearance.colors.colSubtext
                        }
                    }
                    HoverArea {
                        anchors.right: parent.right
                        width: 80
                        height: parent.height
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.namingGroup = -1
                        Rectangle {
                            anchors.fill: parent
                            radius: 15
                            color: Appearance.colors.colPrimary
                        }
                        StyledText {
                            anchors.centerIn: parent
                            text: Lang.t.done
                            color: Appearance.colors.colOnPrimary
                        }
                    }
                }
            }
        }
    }

    // "+" button: add an app or a group; finishes rearranging,
    // and an icon dropped on it starts a new group
    Item {
        x: root.plusPos.x
        y: root.plusPos.y
        width: root.cellW
        height: root.cellH
        scale: 0.65
        opacity: root.progress
        visible: opacity > 0

        HexBody {
            widget: root
            spot: Qt.point(root.plusPos.x + root.cellW / 2, root.plusPos.y + root.cellH / 2)
            hovered: plusArea.containsMouse
            pressed: plusArea.pressed
            fill: Appearance.colors.colPrimary
            hoverFill: Appearance.colors.colPrimaryHover

            MaterialSymbol {
                anchors.centerIn: parent
                text: root.dragId !== "" ? "create_new_folder" : root.editing ? "check" : "add"
                iconSize: 36
                color: Appearance.colors.colOnPrimary
            }
        }
        HoverArea {
            id: plusArea
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.editing) { root.editing = false; root.namingGroup = -1 }
                else if (root.picking) root.closePicker()
                else root.adding = !root.adding
            }
        }
    }

    Loader {
        active: root.adding && root.expanded
        z: 30
        x: root.targetX + root.plusPos.x + root.cellW + 176 <= root.screenWidth
            ? root.plusPos.x + root.cellW - 6 : root.plusPos.x - 170
        y: root.plusPos.y + 8

        sourceComponent: Rectangle {
            width: 176
            height: menu.implicitHeight + 12
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer0
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            HoverArea { anchors.fill: parent }
            Column {
                id: menu
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 6 }
                Repeater {
                    model: [{ text: Lang.t.addApp, icon: "apps" }, { text: Lang.t.newGroup, icon: "create_new_folder" }]
                    delegate: HoverArea {
                        id: option
                        required property var modelData
                        required property int index
                        width: menu.width
                        height: 36
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (index === 0) { root.adding = false; root.openPicker() }
                            else root.addGroup([])
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: Appearance.rounding.small
                            color: option.containsMouse ? Appearance.colors.colLayer1Hover : "transparent"
                        }
                        MaterialSymbol {
                            id: optionIcon
                            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                            text: option.modelData.icon
                            iconSize: 20
                            color: Appearance.colors.colPrimary
                        }
                        StyledText {
                            anchors { left: optionIcon.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                            text: option.modelData.text
                            color: Appearance.colors.colOnLayer0
                        }
                    }
                }
            }
        }
    }

    // icon menu: pick where the app goes
    Loader {
        active: root.menuId !== "" && root.expanded
        z: 40
        readonly property real boxWidth: 210
        x: root.targetX + root.menuAt.x + root.cellW + boxWidth <= root.screenWidth
            ? root.menuAt.x + root.cellW - 6 : root.menuAt.x - boxWidth + 6
        y: Math.max(-root.targetY, Math.min(root.menuAt.y, root.screenHeight - root.targetY - (item?.height ?? 0)))

        sourceComponent: Rectangle {
            width: 210
            height: moves.implicitHeight + 12
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer0
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            HoverArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; preventStealing: true }
            Column {
                id: moves
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 6 }
                StyledText {
                    width: parent.width
                    height: 26
                    leftPadding: 8
                    elide: Text.ElideRight
                    text: Lang.t.move + " " + (AppSearch.list.find(a => a.id === root.menuId)?.name ?? root.menuId)
                    color: Appearance.colors.colSubtext
                }
                Repeater {
                    model: {
                        const list = root.groups.map((g, i) => ({ text: g.name, icon: g.icon ?? "folder", to: i, tint: root.groupColor(i) }))
                            .filter(o => o.to !== root.menuFrom)
                        const tint = Appearance.colors.colPrimary
                        if (root.menuFrom >= 0) list.unshift({ text: Lang.t.mainRows, icon: "home", to: -1, tint: tint })
                        list.push({ text: Lang.t.newGroup, icon: "create_new_folder", to: -2, tint: tint })
                        list.push({ text: Lang.t.remove, icon: "delete", to: -3, tint: Appearance.colors.colSubtext })
                        return list
                    }
                    delegate: HoverArea {
                        id: move
                        required property var modelData
                        width: moves.width
                        height: 32
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const id = root.menuId, to = move.modelData.to
                            // after the event ends: saving removes this row
                            Qt.callLater(() => {
                                if (to === -3) { root.menuId = ""; root.removeApp(id) }
                                else root.moveTo(id, to)
                            })
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: Appearance.rounding.small
                            color: move.containsMouse ? Appearance.colors.colLayer1Hover : "transparent"
                        }
                        MaterialSymbol {
                            id: moveIcon
                            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                            text: move.modelData.icon
                            iconSize: 20
                            color: move.modelData.tint
                        }
                        StyledText {
                            anchors { left: moveIcon.right; right: parent.right; leftMargin: 10; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            elide: Text.ElideRight
                            text: move.modelData.text
                            color: Appearance.colors.colOnLayer0
                        }
                    }
                }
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
                    readonly property bool added: root.hasApp(modelData.id)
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

