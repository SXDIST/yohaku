pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The weather, from Open-Meteo (no account, no key). The place is Settings → Bar → Weather's city, looked up
// by Open-Meteo's own geocoder; left empty, it is guessed from this computer's public address (GeoJS) when
// that is in the system's time zone, else it is the time zone's city (a guess is redone after 6 hours).
// Fetched while the bar shows it or the calendar is open, at most every 30 minutes; the last answer is
// kept in the cache, so a restart shows it at once.
Singleton {
    id: root
    property int watchers: 0            // the calendar while open
    function watch() { watchers++; if (stale(15)) refresh(); }
    function unwatch() { watchers = Math.max(0, watchers - 1); }
    readonly property bool want: watchers > 0 || Prefs.barWeather

    property string status: "idle"      // idle · loading · ok · error
    property string error: ""
    property var place: null            // {name, country, lat, lon, query}
    property var data: null             // Open-Meteo's answer (unix times)
    property real at: 0                 // when it was fetched (ms)
    readonly property bool has: data !== null && !!data.current
    readonly property bool fahrenheit: Prefs.weatherUnits === "f"

    // the current conditions
    readonly property var now: {
        if (!has) return null;
        const c = data.current;
        return { temp: c.temperature_2m, feels: c.apparent_temperature, code: c.weather_code, day: c.is_day === 1,
                 wind: c.wind_speed_10m, windDir: c.wind_direction_10m, humidity: c.relative_humidity_2m };
    }
    // the next 24 hours from this one (re-read every minute, so an old answer stays in step with the clock)
    readonly property var hours: {
        if (!has || !data.hourly) return [];
        const h = data.hourly, from = Math.floor(Time.now.getTime() / 3600000) * 3600, out = [];
        for (let i = 0; i < h.time.length && out.length < 24; i++)
            if (h.time[i] >= from) out.push({ t: h.time[i] * 1000, temp: h.temperature_2m[i], code: h.weather_code[i],
                                               day: h.is_day[i] === 1, pop: h.precipitation_probability[i] || 0 });
        return out;
    }
    // seven days from today
    readonly property var days: {
        if (!has || !data.daily) return [];
        const d = data.daily, today = new Date(Time.now); today.setHours(0, 0, 0, 0);
        const out = [];
        for (let i = 0; i < d.time.length && out.length < 7; i++) {
            const t = new Date(d.time[i] * 1000); t.setHours(0, 0, 0, 0);
            if (t < today) continue;
            out.push({ t: t.getTime(), code: d.weather_code[i], hi: d.temperature_2m_max[i], lo: d.temperature_2m_min[i],
                       pop: d.precipitation_probability_max[i] || 0, rise: d.sunrise[i] * 1000, set: d.sunset[i] * 1000 });
        }
        return out;
    }

    // −3°, with a real minus
    function deg(v) { if (v === undefined || v === null || isNaN(v)) return "–"; const r = Math.round(v); return (r < 0 ? "−" : "") + Math.abs(r) + "°"; }
    readonly property string windUnit: fahrenheit ? "mph" : "m/s"
    function compass(d) { return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Math.round(((d % 360) + 360) % 360 / 45) % 8]; }
    // WMO weather codes: words and a Lucide icon
    function text(code) {
        return ({ 0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Overcast", 45: "Fog", 48: "Freezing fog",
                  51: "Light drizzle", 53: "Drizzle", 55: "Heavy drizzle", 56: "Freezing drizzle", 57: "Freezing drizzle",
                  61: "Light rain", 63: "Rain", 65: "Heavy rain", 66: "Freezing rain", 67: "Freezing rain",
                  71: "Light snow", 73: "Snow", 75: "Heavy snow", 77: "Snow grains",
                  80: "Showers", 81: "Showers", 82: "Heavy showers", 85: "Snow showers", 86: "Snow showers",
                  95: "Thunderstorm", 96: "Thunderstorm, hail", 99: "Thunderstorm, hail" })[code] || "—";
    }
    function icon(code, day) {
        if (code <= 1) return day ? "sun" : "moon";
        if (code === 2) return day ? "cloud-sun" : "cloud-moon";
        if (code === 3) return "cloud";
        if (code === 45 || code === 48) return "cloud-fog";
        if (code >= 51 && code <= 57) return "cloud-drizzle";
        if (code >= 61 && code <= 67) return "cloud-rain";
        if (code >= 71 && code <= 77 || code === 85 || code === 86) return "cloud-snow";
        if (code >= 80 && code <= 82) return day ? "cloud-sun-rain" : "cloud-moon-rain";
        if (code >= 95) return "cloud-lightning";
        return "cloud";
    }

    function stale(minutes) { return Date.now() - at > minutes * 60000 || !_fits(); }
    // the cached answer is for this place and these units
    function _fits() { return !!place && place.query === Prefs.weatherPlace.trim() && !!data && data.fahrenheit === fahrenheit; }

    onWantChanged: if (want && stale(15)) refresh()
    Connections {
        target: Prefs
        function onWeatherPlaceChanged() { again.restart(); }      // typed: wait for the last key
        function onWeatherUnitsChanged() { if (root.want) root.refresh(); }
    }
    Timer { id: again; interval: 1200; onTriggered: if (root.want) root.refresh() }
    Timer { interval: 30 * 60000; repeat: true; running: root.want; onTriggered: root.refresh() }
    // after sleep the 30-minute timer may be far behind: a minute's tick catches up
    Connections { target: Time; function onNowChanged() { if (root.want && root.status !== "loading" && root.at > 0 && root.stale(35)) root.refresh(); } }

    property int _run: 0
    function refresh() {
        if (status === "loading") return;
        const run = ++_run, q = Prefs.weatherPlace.trim();
        status = "loading"; error = "";
        const fail = msg => { if (run !== _run) return; status = "error"; error = msg; };
        const go = p => {
            if (run !== _run) return;
            if (!p.at) p.at = Date.now();
            place = p;
            _get(_url(p), (code, body) => {
                if (run !== _run) return;
                let d = null;
                try { d = code === 200 ? JSON.parse(body) : null; } catch (e) {}
                if (!d || !d.current) { fail(code ? "Open-Meteo answered " + code : "Couldn't reach Open-Meteo"); return; }
                d.fahrenheit = fahrenheit;
                data = d; at = Date.now(); status = "ok";
                cache.setText(JSON.stringify({ place: place, data: data, at: at }));
            });
        };
        if (place && place.query === q && (q || Date.now() - (place.at || 0) < 6 * 3600000)) { go(place); return; }
        if (q) _geocode(q, q, go, () => fail("No place called “" + q + "”"));
        else _guess(go, () => fail("Couldn't tell where this is: set a city"));
    }
    function _url(p) {
        return "https://api.open-meteo.com/v1/forecast?latitude=" + p.lat.toFixed(3) + "&longitude=" + p.lon.toFixed(3)
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,wind_direction_10m,is_day"
            + "&hourly=temperature_2m,weather_code,precipitation_probability,is_day"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset"
            + "&timezone=auto&timeformat=unixtime&forecast_days=8&forecast_hours=30"
            + (fahrenheit ? "&temperature_unit=fahrenheit&wind_speed_unit=mph" : "&wind_speed_unit=ms");
    }
    function _geocode(name, query, ok, no) {
        _get("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&format=json&name=" + encodeURIComponent(name), (code, body) => {
            let r = null;
            try { r = JSON.parse(body).results[0]; } catch (e) {}
            if (r) ok({ name: r.name, country: r.country_code || "", lat: r.latitude, lon: r.longitude, query: query });
            else no();
        });
    }
    // no city set: GeoJS by the public address, kept only when it is in this computer's time zone (a VPN's
    // exit elsewhere is not where you are); else the time zone's city (Europe/Moscow → Moscow)
    function _guess(ok, no) {
        tz.next = zone => {
            const byZone = () => {
                const city = zone.split("/").pop().replace(/_/g, " ");
                if (city && zone.indexOf("/") > 0) _geocode(city, "", ok, no); else no();
            };
            _get("https://get.geojs.io/v1/ip/geo.json", (code, body) => {
                let g = null;
                try { g = JSON.parse(body); } catch (e) {}
                if (g && g.latitude && (!zone || g.timezone === zone))
                    ok({ name: g.city || g.region || g.country || "Here", country: g.country_code || "", lat: +g.latitude, lon: +g.longitude, query: "" });
                else byZone();
            });
        };
        tz.running = true;
    }
    Process {
        id: tz
        property var next: null
        command: ["timedatectl", "show", "-p", "Timezone", "--value"]
        stdout: StdioCollector { onStreamFinished: tz.next(text.trim()) }
    }

    // one request at a time, with a watchdog; the client header names the shell, nothing about you
    property var _xhr: null
    function _get(url, done) {
        if (_xhr) _xhr.abort();
        const x = new XMLHttpRequest();
        _xhr = x;
        x.open("GET", url);
        x.setRequestHeader("User-Agent", "Yohaku shell");
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || x !== root._xhr) return;
            watchdog.stop(); root._xhr = null;
            done(x.status, x.responseText);
        };
        watchdog.cb = done;
        watchdog.restart();
        x.send();
    }
    Timer {
        id: watchdog; interval: 10000
        property var cb: null
        onTriggered: { const x = root._xhr; root._xhr = null; if (x) x.abort(); if (cb) cb(0, ""); }
    }

    FileView {
        id: cache
        path: Quickshell.cachePath("weather.json")
        printErrors: false
        watchChanges: false
        onLoaded: {
            try {
                const c = JSON.parse(text());
                if (root.data === null && c.data) { root.place = c.place; root.data = c.data; root.at = c.at; root.status = "ok"; }
            } catch (e) {}
            if (root.want && root.stale(15)) root.refresh();
        }
        onLoadFailed: if (root.want) root.refresh()
    }
}
