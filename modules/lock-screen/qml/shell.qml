import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// mitch lock screen. Started by DMS (customPowerActionLock) through the `mitch-lock` wrapper.
// Locks first with a black surface and only then loads the wallpaper and the scene.
// Set MITCH_LOCK_WINDOW=1 to show the same content in a normal window for visual checks (it does not lock).
ShellRoot {
    id: root

    readonly property bool windowed: Quickshell.env("MITCH_LOCK_WINDOW") === "1"
    readonly property string home: Quickshell.env("HOME")
    readonly property double startedAt: Date.now()

    // Scene time. It stops while the monitors are off (screenOff, below): nothing is drawn or computed then, and
    // the scene carries on from the same moment when they come back.
    property real time: 0
    NumberAnimation on time { from: 0; to: 100000; duration: 100000000; loops: Animation.Infinite; paused: root.screenOff }

    // minute ticks are enough unless the clock shows seconds
    SystemClock { id: clock; precision: root.opt("showSeconds", false) ? SystemClock.Seconds : SystemClock.Minutes }

    // DMS's own settings (the ones on its Lock Screen tab), so changing them there changes this lock screen too
    property var settings: ({})
    function opt(key, fallback) {
        const v = settings[key];
        return v === undefined || v === null ? fallback : v;
    }
    // DMS 2.0 moved the lock clock's style into its lock-screen widgets: its migration turned the old
    // "vertical" lockScreenClockStyle into the clock widget's "overlap" style
    function clockStyle() {
        const old = opt("lockScreenClockStyle", null);
        if (old !== null)
            return old;
        const w = (opt("lockScreenWidgetInstances", [])).find(i => i.id === "lock_clock");
        return w && w.config && w.config.style === "overlap" ? "vertical" : "horizontal";
    }
    FileView {
        path: root.home + "/.config/dms/settings.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.settings = JSON.parse(text());
            } catch (e) {
                root.settings = {};
            }
        }
    }

    // the desktop wallpaper, read from DMS's own state when the lock starts
    property var wallpaperInfo: ({})
    property string weatherCoordinates: ""
    // DMS can keep one wallpaper per monitor, and separate dark and light ones; follow whichever it is using
    function wallpaperFor(screenName) {
        const d = wallpaperInfo;
        if (d.perMonitorWallpaper && screenName && d.monitorWallpapers && d.monitorWallpapers[screenName])
            return d.monitorWallpapers[screenName];
        return d.wallpaperPath || d.wallpaperPathDark || d.wallpaperPathLight || "";
    }
    FileView {
        path: root.home + "/.local/state/dms/session.json"
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.wallpaperInfo = d;
                root.weatherCoordinates = d.weatherCoordinates || "";
            } catch (e) {
                root.wallpaperInfo = ({});
            }
        }
    }

    // notifications that arrived since the lock started, counted from DMS's notification history
    property var newNotifications: []
    FileView {
        id: history
        path: root.home + "/.cache/dms/notification_history.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const list = JSON.parse(text()).notifications || [];
                root.newNotifications = list.filter(n => Number(n.timestamp) > root.startedAt);
            } catch (e) {
                root.newNotifications = [];
            }
        }
    }


    // ---- profile picture, status line, weather and power actions ----
    property string profileImage: ""
    property string weatherText: ""

    Process {
        command: ["mitch-lock-info", "profile"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.profileImage = text.trim() }
    }

    // Network, bluetooth, volume and battery. Each comes straight from its service (NetworkManager, BlueZ, PipeWire,
    // UPower), which tells the lock when it changes, so the line updates at once and nothing is polled.
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    readonly property string statusText: [networkStatus(), bluetoothStatus(), volumeStatus(), batteryStatus()]
        .filter(t => t !== "").join("   ")

    // the first connected wired or wifi device, like NetworkManager lists them
    function networkStatus() {
        const devices = Networking.devices.values;
        for (let i = 0; i < devices.length; i++) {
            const d = devices[i];
            if (!d.connected)
                continue;
            if (d.type === DeviceType.Wired)
                return "wired";
            if (d.type === DeviceType.Wifi) {
                const n = d.networks.values.find(n => n.connected);
                return n ? "wifi " + n.name : "wifi";
            }
        }
        return "";
    }
    function bluetoothStatus() {
        const adapter = Bluetooth.defaultAdapter;
        if (!adapter || !adapter.enabled)
            return "";
        const n = adapter.devices.values.filter(d => d.connected).length;
        return n > 0 ? "bluetooth " + n : "bluetooth";
    }
    function volumeStatus() {
        const sink = Pipewire.defaultAudioSink;
        if (!sink || !sink.ready || !sink.audio)
            return "";
        return sink.audio.muted ? "muted" : "vol " + Math.round(sink.audio.volume * 100) + "%";
    }
    function batteryStatus() {
        const b = UPower.displayDevice;
        if (!b || !b.ready || !b.isPresent || b.type !== UPowerDeviceType.Battery)
            return "";
        return "battery " + Math.round(b.percentage * 100) + "%" + (b.state === UPowerDeviceState.Charging ? " charging" : "");
    }

    // weather from Open-Meteo, like DMS: location from DMS (detected or the fixed one in its session state)
    function weatherCondition(code) {
        if (code === 0) return "clear";
        if (code <= 2) return "partly cloudy";
        if (code === 3) return "overcast";
        if (code === 45 || code === 48) return "fog";
        if (code >= 51 && code <= 57) return "drizzle";
        if (code >= 61 && code <= 67) return "rain";
        if (code >= 71 && code <= 77) return "snow";
        if (code >= 80 && code <= 82) return "showers";
        if (code === 85 || code === 86) return "snow showers";
        if (code >= 95) return "thunderstorm";
        return "";
    }
    function fetchWeather(lat, lon) {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200)
                return;
            try {
                const cur = JSON.parse(xhr.responseText).current;
                const fahrenheit = opt("useFahrenheit", false);
                const t = Math.round(fahrenheit ? cur.temperature_2m * 9 / 5 + 32 : cur.temperature_2m);
                weatherText = t + "°" + (fahrenheit ? "F" : "") + " " + weatherCondition(cur.weather_code);
            } catch (e) {
                // keep whatever was shown before
            }
        };
        xhr.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon + "&current=temperature_2m,weather_code&timezone=auto");
        xhr.send();
    }
    Process {
        id: locationProc
        command: ["mitch-lock-info", "location"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text.trim()).result;
                    if (r && (r.latitude || r.longitude))
                        root.fetchWeather(r.latitude, r.longitude);
                } catch (e) {
                    // no location: no weather line
                }
            }
        }
    }
    function refreshWeather() {
        if (!opt("lockScreenShowWeather", true) || !opt("weatherEnabled", true))
            return;
        if (opt("useAutoLocation", false)) {
            locationProc.running = true;
        } else {
            const c = weatherCoordinates.split(",");
            if (c.length === 2)
                fetchWeather(parseFloat(c[0]), parseFloat(c[1]));
        }
    }
    // settings and session state load a moment after start; refresh when they do, then every 15 minutes
    Timer { id: weatherSoon; interval: 600; onTriggered: root.refreshWeather() }
    onSettingsChanged: weatherSoon.restart()
    onWeatherCoordinatesChanged: weatherSoon.restart()
    Timer { interval: 900000; running: true; repeat: true; onTriggered: root.refreshWeather() }

    // power actions use DMS's custom commands when it has them, otherwise systemctl
    Process { id: powerProc }
    function power(kind) {
        const defaults = {
            suspend: ["customPowerActionSuspend", "systemctl suspend"],
            hibernate: ["customPowerActionHibernate", "systemctl hibernate"],
            reboot: ["customPowerActionReboot", "systemctl reboot"],
            poweroff: ["customPowerActionPowerOff", "systemctl poweroff"]
        };
        const d = defaults[kind];
        if (!d)
            return;
        const custom = opt(d[0], "");
        powerProc.command = ["sh", "-c", custom !== "" ? custom : d[1]];
        powerProc.running = true;
    }

    // the player that is playing, else the first one
    readonly property var player: {
        const list = Mpris.players.values;
        for (let i = 0; i < list.length; i++)
            if (list[i].isPlaying)
                return list[i];
        return list.length > 0 ? list[0] : null;
    }

    Auth {
        id: authCtl
        fprintEnabled: root.opt("enableFprint", false)
        onSucceeded: {
            // a fingerprint is not input to niri, so an unlock while the screen is dark has to wake it; detached,
            // because the lock quits a moment later
            if (root.screenOff)
                Quickshell.execDetached(["niri", "msg", "action", "power-on-monitors"]);
            // logind has to hear about it, or DMS keeps thinking the session is locked
            unlockCall.running = true;
            quitTimer.start();
        }
    }
    Process { id: unlockCall; command: ["loginctl", "unlock-session"] }
    Timer {
        id: quitTimer
        interval: 250
        onTriggered: {
            lock.locked = false;
            Qt.quit();
        }
    }

    // Monitors off while locked, niri only here. DMS's "monitor timeout after lock" (its Power & Sleep settings,
    // separate for battery and AC) only works for DMS's own lock screen: with a custom lock command DMS never
    // counts itself locked and skips it, so the screen used to stay on, animating at full refresh, until suspend.
    // Goes dark after that long without input. Unlike DMS, apps that block idle are ignored: nothing behind the
    // lock can be watched, and niri keeps a D-Bus idle block (org.freedesktop.ScreenSaver) even with no window
    // shown, which would keep the lock lit for as long as that app runs.
    // "Turn monitors off on lock" goes dark 5 seconds after locking instead, the first time.
    // niri wakes the monitors again on any input; the scene is paused in between (screenOff).
    property bool screenOff: false
    property bool wokenOnce: false
    readonly property int postLockMonitorTimeout: opt(UPower.onBattery ? "batteryPostLockMonitorTimeout" : "acPostLockMonitorTimeout", 0)
    Process { id: monitorsOff; command: ["niri", "msg", "action", "power-off-monitors"] }
    Process { id: monitorsOn; command: ["niri", "msg", "action", "power-on-monitors"] }
    IdleMonitor {
        enabled: !root.windowed && Quickshell.env("NIRI_SOCKET") !== "" && timeout > 0
        timeout: root.opt("lockScreenPowerOffMonitorsOnLock", false) && !root.wokenOnce ? 5 : root.postLockMonitorTimeout
        respectInhibitors: false
        onIsIdleChanged: {
            if (isIdle) {
                root.screenOff = true;
                monitorsOff.running = true;
            } else if (root.screenOff) {
                root.screenOff = false;
                root.wokenOnce = true;
                monitorsOn.running = true;
            }
        }
    }

    Component {
        id: viewComponent
        LockView {
            auth: authCtl
            time: root.time
            now: clock.date
            wallpaper: root.wallpaperFor(screenName)
            player: root.player
            newNotifications: root.newNotifications
            showTime: root.opt("lockScreenShowTime", true)
            showDate: root.opt("lockScreenShowDate", true)
            showMedia: root.opt("lockScreenShowMediaPlayer", true)
            notificationMode: root.opt("lockScreenNotificationMode", 1)
            clockStyle: root.clockStyle()
            clockFormat: root.opt("clockFormat", "")
            showSeconds: root.opt("showSeconds", false)
            dateFormat: root.opt("lockDateFormat", "")
            localeName: (Quickshell.env("LC_ALL") || Quickshell.env("LC_TIME") || Quickshell.env("LANG") || "").split(".")[0]
            showPower: root.opt("lockScreenShowPowerActions", true)
            showProfile: root.opt("lockScreenShowProfileImage", true)
            showSystemIcons: root.opt("lockScreenShowSystemIcons", true)
            showWeather: root.opt("lockScreenShowWeather", true)
            statusText: root.statusText
            weatherText: root.weatherText
            profileImage: root.profileImage
            userName: Quickshell.env("USER")
            onPowerRequested: kind => root.power(kind)
            secure: lock.secure
        }
    }

    WlSessionLock {
        id: lock
        locked: !root.windowed
        WlSessionLockSurface {
            color: "#000000"
            id: surface
            Loader {
                anchors.fill: parent
                focus: true
                sourceComponent: viewComponent
                onLoaded: item.screenName = Qt.binding(() => surface.screen ? surface.screen.name : "")
            }
        }
    }

    Loader {
        active: root.windowed
        sourceComponent: FloatingWindow {
            implicitWidth: 1280
            implicitHeight: 800
            color: "#000000"
            Loader { anchors.fill: parent; focus: true; sourceComponent: viewComponent }
        }
    }
}
