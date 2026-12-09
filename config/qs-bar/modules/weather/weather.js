.pragma library

// The weather module's logic, as plain functions over MET Norway's
// Locationforecast 2.0 "compact" JSON (the data behind yr.no), so
// tests/weather.bats can drive them under node. Weather.qml does the
// fetching and timing.

// A day counts as windy when its strongest hourly mean wind reaches a
// strong breeze (Beaufort 6, 10.8 m/s, about 39 km/h).
var WINDY_MS = 10.8;

// m/s (what the API gives) -> whole km/h.
function kmh(ms) {
    return Math.round(ms * 3.6);
}

// "partlycloudy_day" -> { base: "partlycloudy", night: false }.
function splitSymbol(code) {
    const parts = (code || "").split("_");
    return { base: parts[0], night: parts[1] === "night" };
}

// Precipitation codes look like light|heavy + rain|sleet|snow + showers? +
// andthunder?, and Yr spells some "lights" (e.g. lightssleetshowersandthunder).
var PRECIP = /^(lights?|heavy)?(rain|sleet|snow)(showers)?(andthunder)?$/;

// Material Symbols glyph for a Yr symbol code.
function icon(code) {
    const s = splitSymbol(code);
    switch (s.base) {
    case "clearsky":
        return s.night ? "bedtime" : "clear_day";
    case "fair":
    case "partlycloudy":
        return s.night ? "partly_cloudy_night" : "partly_cloudy_day";
    case "cloudy":
        return "cloud";
    case "fog":
        return "foggy";
    }
    const m = PRECIP.exec(s.base);
    if (!m)
        return "cloud";
    if (m[4])
        return "thunderstorm";
    if (m[2] === "snow")
        return "weather_snowy";
    if (m[2] === "sleet")
        return "weather_mix";
    if (m[1] === "heavy")
        return "rainy_heavy";
    return m[1] ? "rainy_light" : "rainy";
}

// Human label for a Yr symbol code, e.g. "Light rain showers".
function label(code) {
    const s = splitSymbol(code);
    switch (s.base) {
    case "clearsky":
        return s.night ? "Clear" : "Sunny";
    case "fair":
        return "Fair";
    case "partlycloudy":
        return "Partly cloudy";
    case "cloudy":
        return "Cloudy";
    case "fog":
        return "Fog";
    }
    const m = PRECIP.exec(s.base);
    if (!m)
        return "";
    const words = [];
    if (m[1])
        words.push(m[1] === "heavy" ? "heavy" : "light");
    words.push(m[2]);
    if (m[3])
        words.push("showers");
    let out = words.join(" ");
    if (m[4])
        out += " and thunder";
    return out.charAt(0).toUpperCase() + out.slice(1);
}

// Compass point the wind blows FROM, e.g. 138 -> "SE".
function compass(deg) {
    const points = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
    return points[Math.round((((deg % 360) + 360) % 360) / 45) % 8];
}

// Local calendar date key, so days split at local midnight.
function dayKey(d) {
    return d.getFullYear() + "-" + (d.getMonth() + 1) + "-" + d.getDate();
}

function symbolOf(entry, period) {
    const p = entry.data[period];
    return p && p.summary ? p.summary.symbol_code : "";
}

// Everything the bar and panel show, from the API's JSON and the current
// time, or null if the data has nothing from the current hour on.
//
// {
//   now:   { temp, symbol, icon, label, wind, windDir },
//   today: { high, low },
//   hours: [{ time, temp, symbol, icon, wind, windDeg, windDir, precip }]  (next `hourCount`)
//   days:  [{ date, high, low, symbol, icon, label, windy }]               (next `dayCount`, from tomorrow)
// }
//
// Temperatures are °C, wind km/h, precipitation mm in that hour.
function summarise(json, now, hourCount, dayCount) {
    hourCount = hourCount || 12;
    dayCount = dayCount || 5;
    const series = ((json && json.properties && json.properties.timeseries) || []).map(function (e) {
        return { time: new Date(e.time), data: e.data };
    });

    // The hour we're in: the last entry at or before now, else the first one.
    const hourStart = new Date(now.getTime());
    hourStart.setMinutes(0, 0, 0);
    const upcoming = series.filter(function (e) {
        return e.time >= hourStart;
    });
    if (!upcoming.length)
        return null;

    const cur = upcoming[0];
    const d = cur.data.instant.details;
    const curSymbol = symbolOf(cur, "next_1_hours") || symbolOf(cur, "next_6_hours");

    const hours = upcoming.filter(function (e) {
        return !!e.data.next_1_hours;
    }).slice(0, hourCount).map(function (e) {
        const i = e.data.instant.details;
        const sym = symbolOf(e, "next_1_hours");
        return {
            time: e.time,
            temp: Math.round(i.air_temperature),
            symbol: sym,
            icon: icon(sym),
            wind: kmh(i.wind_speed),
            windDeg: i.wind_from_direction,
            windDir: compass(i.wind_from_direction),
            precip: e.data.next_1_hours.details.precipitation_amount || 0
        };
    });

    // Group every entry by local date for highs, lows and wind.
    const byDay = {};
    series.forEach(function (e) {
        const k = dayKey(e.time);
        (byDay[k] = byDay[k] || []).push(e);
    });
    function range(entries) {
        const temps = entries.map(function (e) {
            return e.data.instant.details.air_temperature;
        });
        return { high: Math.round(Math.max.apply(null, temps)), low: Math.round(Math.min.apply(null, temps)) };
    }

    const todayEntries = (byDay[dayKey(now)] || []).filter(function (e) {
        return e.time >= hourStart;
    });
    const today = range(todayEntries.length ? todayEntries : [cur]);
    // Rain still to come today, in mm.
    today.precip = Math.round(todayEntries.reduce(function (sum, e) {
        const p = e.data.next_1_hours;
        return sum + (p ? p.details.precipitation_amount || 0 : 0);
    }, 0) * 10) / 10;

    // A day's condition is the 6-hour symbol of the period starting nearest
    // local noon, i.e. the daytime weather.
    const days = [];
    for (let i = 1; i <= dayCount; i++) {
        const date = new Date(now.getFullYear(), now.getMonth(), now.getDate() + i);
        const entries = byDay[dayKey(date)];
        if (!entries)
            break;
        const sixes = entries.filter(function (e) {
            return !!e.data.next_6_hours;
        });
        let best = null;
        sixes.forEach(function (e) {
            if (!best || Math.abs(e.time.getHours() - 12) < Math.abs(best.time.getHours() - 12))
                best = e;
        });
        const sym = best ? symbolOf(best, "next_6_hours") : "";
        const maxWind = Math.max.apply(null, entries.map(function (e) {
            return e.data.instant.details.wind_speed || 0;
        }));
        const r = range(entries);
        days.push({
            date: date,
            high: r.high,
            low: r.low,
            symbol: sym,
            icon: icon(sym),
            label: label(sym),
            windy: maxWind >= WINDY_MS
        });
    }

    return {
        now: {
            temp: Math.round(d.air_temperature),
            symbol: curSymbol,
            icon: icon(curSymbol),
            label: label(curSymbol),
            wind: kmh(d.wind_speed),
            windDeg: d.wind_from_direction,
            windDir: compass(d.wind_from_direction)
        },
        today: today,
        hours: hours,
        days: days
    };
}

// When to fetch next, in ms from now, given the response's Expires header:
// never sooner than an hour, later if the data won't change before then.
var MIN_INTERVAL = 60 * 60 * 1000;

function nextDelay(expires, now) {
    const t = Date.parse(expires || "");
    if (isNaN(t))
        return MIN_INTERVAL;
    return Math.max(MIN_INTERVAL, t - now.getTime());
}

// location.json's text -> { lat, lon } rounded to 4 decimals (MET rejects
// more), or null unless both are numbers in range.
function parseLocation(text) {
    let v;
    try {
        v = JSON.parse(text);
    } catch (e) {
        return null;
    }
    if (!v || typeof v.lat !== "number" || typeof v.lon !== "number")
        return null;
    if (Math.abs(v.lat) > 90 || Math.abs(v.lon) > 180)
        return null;
    return { lat: Math.round(v.lat * 1e4) / 1e4, lon: Math.round(v.lon * 1e4) / 1e4 };
}

// Whether a saved forecast can be shown for `loc`: it has data and was
// fetched for the same place.
function cacheUsable(saved, loc) {
    return !!saved && !!loc && saved.lat === loc.lat && saved.lon === loc.lon
        && !!(saved.raw && saved.raw.properties && saved.raw.properties.timeseries && saved.raw.properties.timeseries.length);
}
