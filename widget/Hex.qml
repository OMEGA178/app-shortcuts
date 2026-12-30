import QtQuick

// a hexagon as an image: one cached texture per colour, no per-frame geometry
Image {
    id: hex
    property color fill
    property color line: "transparent"
    function paint(name, c) {
        return name + "='rgb(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255)
            + ")' " + name + "-opacity='" + c.a + "'"
    }
    width: 72
    height: 84
    sourceSize: Qt.size(Math.round(width * 2), Math.round(height * 2))
    smooth: true
    mipmap: true
    source: "data:image/svg+xml;utf8," + encodeURIComponent(
        "<svg xmlns='http://www.w3.org/2000/svg' width='144' height='168' viewBox='0 0 72 84'>"
        + "<path d='M36 1 71 21.5V62.5L36 83 1 62.5V21.5Z' stroke-width='2' stroke-linejoin='round' "
        + paint("fill", fill) + " " + paint("stroke", line) + "/></svg>")
}
