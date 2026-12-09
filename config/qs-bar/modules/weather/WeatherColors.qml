pragma Singleton

import QtQuick
import Quickshell
import qs.config

// Tint for each weather glyph, shared by the bar item and the panel.
Singleton {
    function of(icon: string): color {
        switch (icon) {
        // Blue like the rest of the bar's icons.
        case "clear_day":
        case "partly_cloudy_day":
            return Theme.c.blue;
        case "bedtime":
        case "partly_cloudy_night":
            return Theme.c.magenta;
        case "thunderstorm":
            return Theme.c.orange;
        case "rainy":
        case "rainy_light":
        case "rainy_heavy":
            return Theme.c.blue;
        case "weather_snowy":
        case "weather_mix":
            return Theme.c.cyan;
        default:
            return Theme.c.fgDark;
        }
    }
}
