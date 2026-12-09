pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components

// Weather panel: current conditions, then the next 5 days. "View today"
// swaps the days for the next 12 hours with temperature, wind (km/h, with an
// arrow pointing where it blows) and rain (mm in that hour).
Item {
    id: root

    signal closeRequested

    property bool showDays: true
    readonly property var wx: Weather.data

    implicitWidth: 420
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column

        width: parent.width
        spacing: Theme.spacing.normal

        // ── Header: now ───────────────────────────────────────────
        // The day at a glance, so it gets the most room: condition tile,
        // big temperature over the condition, today's high and low on the
        // right.
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            Layout.bottomMargin: Theme.spacing.small
            spacing: Theme.spacing.large

            Rectangle {
                implicitWidth: 76
                implicitHeight: 76
                radius: Theme.rounding.large
                color: Qt.alpha(WeatherColors.of(nowIcon.text), 0.15)

                MaterialIcon {
                    id: nowIcon

                    anchors.centerIn: parent
                    size: 46
                    fill: 1
                    text: root.wx?.now.icon ?? ""
                    color: WeatherColors.of(text)
                }
            }

            ColumnLayout {
                spacing: 0

                StyledText {
                    text: `${root.wx?.now.temp ?? ""}°`
                    font.pixelSize: 44
                    font.weight: Font.DemiBold
                    font.features: ({ tnum: 1 })
                }
                StyledText {
                    text: root.wx?.now.label ?? ""
                    font.pixelSize: Theme.font.large
                    color: Theme.c.fgDark
                }
            }

            // A layout of plain text won't stretch, so this pushes the
            // high and low to the right edge.
            Item {
                Layout.fillWidth: true
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                Layout.rightMargin: 4
                spacing: Theme.spacing.small

                HighLow {
                    icon: "arrow_upward"
                    value: root.wx?.today.high ?? ""
                }
                HighLow {
                    icon: "arrow_downward"
                    value: root.wx?.today.low ?? ""
                }
            }
        }

        // Wind right now, and rain still to come today: read-only rows in
        // a card, like the system panel's.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: stats.implicitHeight + 28
            radius: Theme.rounding.normal
            color: Theme.c.bgHighlight

            ColumnLayout {
                id: stats

                anchors.fill: parent
                anchors.margins: 14
                spacing: 14

                Stat {
                    icon: "air"
                    label: "Wind"
                    value: root.wx ? `${root.wx.now.wind} km/h ${root.wx.now.windDir}` : ""
                }
                Stat {
                    icon: "water_medium"
                    label: "Rain today"
                    value: root.wx ? `${root.wx.today.precip.toFixed(1)} mm` : ""
                }
            }
        }

        SectionLabel {
            text: root.showDays ? "Next 5 days" : "Next 12 hours"
        }

        // ── Hourly ────────────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            visible: !root.showDays
            spacing: 0

            Repeater {
                model: root.wx?.hours ?? []

                HourRow {}
            }
        }

        // ── Daily ─────────────────────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showDays
            spacing: 0

            Repeater {
                model: root.wx?.days ?? []

                DayRow {}
            }
        }

        // ── Footer ────────────────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Theme.spacing.small
            implicitHeight: 40
            radius: Theme.rounding.full
            color: Theme.c.bgHighlight

            StateLayer {
                onClicked: root.showDays = !root.showDays
            }

            RowLayout {
                anchors.centerIn: parent
                spacing: Theme.spacing.small

                MaterialIcon {
                    size: 18
                    text: root.showDays ? "schedule" : "calendar_month"
                    color: Theme.c.fgDark
                }
                StyledText {
                    text: root.showDays ? "View today" : "View forecast"
                    color: Theme.c.fgDark
                }
            }
        }

        // CC BY 4.0 asks for credit.
        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: "Data: MET Norway (yr.no)"
            font.pixelSize: Theme.font.small - 2
            color: Theme.c.fgGutter
        }
    }

    // ── Pieces ────────────────────────────────────────────────────

    component SectionLabel: StyledText {
        Layout.fillWidth: true
        Layout.topMargin: Theme.spacing.small
        Layout.leftMargin: 4
        font.pixelSize: Theme.font.small - 1
        font.letterSpacing: 1.2
        font.weight: Font.DemiBold
        font.capitalization: Font.AllUppercase
        color: Theme.c.comment
    }

    // Today's high or low: arrow and temperature.
    component HighLow: Row {
        id: hl

        property string icon
        property var value

        Layout.alignment: Qt.AlignRight
        spacing: 4

        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: 18
            text: hl.icon
            color: Theme.c.comment
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: `${hl.value}°`
            font.pixelSize: Theme.font.large
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
        }
    }

    // Icon, label and value: the system panel's UsageRow without the bar.
    component Stat: RowLayout {
        id: stat

        property string icon
        property string label
        property string value

        Layout.fillWidth: true
        spacing: Theme.spacing.normal

        MaterialIcon {
            size: 20
            fill: 1
            text: stat.icon
            color: Theme.c.blue
        }
        StyledText {
            Layout.fillWidth: true
            text: stat.label
            font.weight: Font.DemiBold
        }
        StyledText {
            text: stat.value
            font.pixelSize: Theme.font.small
            font.features: ({ tnum: 1 })
            color: Theme.c.fgDark
        }
    }

    component HourRow: RowLayout {
        id: hour

        required property var modelData
        readonly property bool wet: modelData.precip > 0

        Layout.fillWidth: true
        Layout.leftMargin: 4
        Layout.rightMargin: 4
        implicitHeight: 32
        spacing: Theme.spacing.normal

        StyledText {
            Layout.preferredWidth: 52
            text: Qt.formatTime(hour.modelData.time, "h AP")
            color: Theme.c.fgDark
            font.features: ({ tnum: 1 })
        }
        MaterialIcon {
            Layout.preferredWidth: 22
            size: 20
            fill: 1
            text: hour.modelData.icon
            color: WeatherColors.of(text)
        }
        StyledText {
            Layout.preferredWidth: 40
            horizontalAlignment: Text.AlignRight
            text: `${hour.modelData.temp}°`
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
        }

        Item {
            Layout.fillWidth: true
        }

        // Wind: arrow points where it blows to (from + 180°).
        MaterialIcon {
            size: 15
            fill: 1
            text: "navigation"
            rotation: hour.modelData.windDeg + 180
            color: Theme.c.dark5
        }
        StyledText {
            Layout.preferredWidth: 64
            text: `${hour.modelData.wind} km/h`
            color: Theme.c.fgDark
            font.features: ({ tnum: 1 })
        }

        // Rain in that hour; dimmed when dry.
        MaterialIcon {
            size: 15
            fill: hour.wet ? 1 : 0
            text: "water_medium"
            color: hour.wet ? Theme.c.blue : Theme.c.fgGutter
        }
        StyledText {
            Layout.preferredWidth: 52
            text: `${hour.modelData.precip.toFixed(1)} mm`
            color: hour.wet ? Theme.c.blue : Theme.c.comment
            font.features: ({ tnum: 1 })
        }
    }

    component DayRow: RowLayout {
        id: day

        required property var modelData

        Layout.fillWidth: true
        Layout.leftMargin: 4
        Layout.rightMargin: 4
        implicitHeight: 40
        spacing: Theme.spacing.normal

        StyledText {
            Layout.preferredWidth: 44
            text: Qt.formatDate(day.modelData.date, "ddd")
            font.weight: Font.DemiBold
            color: Theme.c.fgDark
        }
        MaterialIcon {
            Layout.preferredWidth: 24
            size: 22
            fill: 1
            text: day.modelData.icon
            color: WeatherColors.of(text)
        }
        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: day.modelData.label
        }
        MaterialIcon {
            visible: day.modelData.windy
            size: 16
            text: "air"
            color: Theme.c.cyan
        }
        StyledText {
            visible: day.modelData.windy
            text: "Windy"
            font.pixelSize: Theme.font.small
            color: Theme.c.cyan
        }
        StyledText {
            Layout.preferredWidth: 72
            horizontalAlignment: Text.AlignRight
            text: `${day.modelData.high}° / ${day.modelData.low}°`
            font.features: ({ tnum: 1 })
            color: Theme.c.fg
        }
    }
}
