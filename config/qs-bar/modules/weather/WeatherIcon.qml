import QtQuick
import qs.config
import qs.components

// Bar item: current condition glyph and temperature. Hidden while there's no
// forecast (offline, API down, or data over 3 hours old). Left click opens
// the weather panel.
Item {
    id: root

    property bool active
    signal clicked

    visible: Weather.shown
    implicitWidth: row.implicitWidth + 28
    implicitHeight: Theme.bar.height - Theme.bar.padding * 2

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.active ? Theme.c.blue7 : Theme.c.bgHighlight

        Behavior on color {
            CAnim {}
        }

        StateLayer {
            radius: parent.radius
            onClicked: root.clicked()
        }
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 6

        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: 20
            fill: 1
            text: Weather.data?.now.icon ?? ""
            color: WeatherColors.of(text)
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: `${Weather.data?.now.temp ?? ""}°`
            font.pixelSize: Theme.font.bar
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
            color: Theme.c.fg
        }
    }
}
