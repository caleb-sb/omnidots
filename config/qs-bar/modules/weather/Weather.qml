pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.clock
import "weather.js" as Logic

// Forecast from MET Norway's Locationforecast API (the data behind yr.no).
// Fetches at most once an hour, or later if the response's Expires says the
// data won't change before then. If a fetch fails, it tries again in 10
// minutes. The bar hides the weather while there's no data, or when the
// last successful fetch is over 3 hours old.
//
// The last forecast is saved to weather.json in the Quickshell state dir,
// so a restart or config reload shows it straight away and waits out the
// rest of its hour instead of fetching again.
//
// The location comes from location.json next to shell.qml, which is
// gitignored (copy location.example.json). Without it nothing is fetched
// and the bar shows no weather. Editing it fetches for the new place.
Singleton {
    id: root

    // { lat, lon } from location.json, or null without a valid one.
    property var loc: null
    // Whether the saved forecast has been read (it's read once, after the
    // location is known).
    property bool cacheRead
    // MET blocks generic user agents; it asks for one naming the app.
    readonly property string userAgent: "omnidots-qs-bar/0.1 (personal desktop weather widget)"

    readonly property int retryMs: 10 * 60 * 1000
    readonly property int staleMs: 3 * 60 * 60 * 1000

    property var raw: null
    property real fetchedAt: 0
    // When the next fetch is due (ms since epoch); saved with the forecast.
    property real nextAt: 0

    // Re-summarised every minute so "now" and the hourly list move on
    // between fetches.
    readonly property real minute: Math.floor(Time.now.getTime() / 60000) * 60000
    readonly property var data: raw ? Logic.summarise(raw, new Date(minute)) : null
    readonly property bool shown: !!loc && !!data && minute - fetchedAt < staleMs

    function fetch(): void {
        if (root.loc && !fetcher.running)
            fetcher.running = true;
    }

    // A new or edited location throws away the forecast for the old one.
    onLocChanged: {
        if (!loc) {
            next.stop();
            raw = null;
        } else if (cacheRead) {
            raw = null;
            schedule(0);
        }
    }

    // Fetch at `at` (ms since epoch), or now if that's already past.
    function schedule(at: real): void {
        next.interval = Math.max(1000, at - Date.now());
        next.restart();
    }

    Timer {
        id: next

        onTriggered: root.fetch()
    }

    FileView {
        id: location

        path: Quickshell.shellPath("location.json")
        printErrors: false
        watchChanges: true

        onFileChanged: reload()
        onLoaded: {
            root.loc = Logic.parseLocation(text());
            if (!root.loc)
                console.warn("weather: location.json needs numeric lat and lon");
        }
        onLoadFailed: root.loc = null
    }

    // The saved forecast, read once the location is known. No file, a bad
    // one, or one for another place means fetching now.
    FileView {
        id: storage

        path: root.loc ? Quickshell.statePath("weather.json") : ""
        printErrors: false

        onLoaded: {
            root.cacheRead = true;
            try {
                const saved = JSON.parse(text());
                if (Logic.cacheUsable(saved, root.loc)) {
                    root.raw = saved.raw;
                    root.fetchedAt = saved.fetchedAt;
                    root.nextAt = saved.nextAt;
                }
            } catch (e) {
                console.warn("weather: bad state file,", e);
            }
            root.schedule(root.raw ? root.nextAt : 0);
        }
        onLoadFailed: {
            root.cacheRead = true;
            root.schedule(0);
        }
    }

    // curl prints the body, then the Expires header on its own last line.
    Process {
        id: fetcher

        command: ["curl", "-fsS", "--max-time", "20", "-A", root.userAgent, "-w", "\n%header{expires}", `https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=${root.loc?.lat}&lon=${root.loc?.lon}`]
        stdout: StdioCollector {
            id: out
        }
        onExited: code => {
            let ok = false;
            if (code === 0) {
                const text = out.text;
                const cut = text.lastIndexOf("\n");
                try {
                    const json = JSON.parse(text.slice(0, cut));
                    if (json?.properties?.timeseries?.length) {
                        const now = new Date();
                        root.raw = json;
                        root.fetchedAt = now.getTime();
                        root.nextAt = now.getTime() + Logic.nextDelay(text.slice(cut + 1).trim(), now);
                        storage.setText(JSON.stringify({
                            lat: root.loc.lat,
                            lon: root.loc.lon,
                            fetchedAt: root.fetchedAt,
                            nextAt: root.nextAt,
                            raw: json
                        }));
                        ok = true;
                    }
                } catch (e) {}
            }
            // A failed attempt isn't saved, so a restart after one tries
            // again straight away.
            if (root.loc)
                root.schedule(ok ? root.nextAt : Date.now() + root.retryMs);
        }
    }
}
