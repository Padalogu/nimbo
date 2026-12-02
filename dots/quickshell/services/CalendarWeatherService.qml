import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: svc

    required property var theme
    default property list<QtObject> data

    // =========================================================================
    // 2. RELOJ Y FECHA REALES (SystemClock adaptativo: minutos en reposo, segundos bajo demanda)
    // =========================================================================
    property var clock: SystemClock {
        id: sysClock
        precision: (svc.theme && (svc.theme.clockShowSeconds || svc.theme.sessionLocked || svc.theme.activeOverlay === "sub_clock"))
            ? SystemClock.Seconds
            : SystemClock.Minutes
    }

    readonly property string clockTimeText: {
        const d = clock.date;
        if (!d) return "09:41";
        return Qt.formatDateTime(d, (theme ? theme.clock24h : true) ? "HH:mm" : "h:mm AP");
    }

    readonly property string clockVerticalText: {
        const d = clock.date;
        if (!d) return "09\n41";
        return Qt.formatDateTime(d, "HH\nmm");
    }

    readonly property string dateShortText: {
        const d = clock.date;
        if (!d) return "Mié, 21 oct";
        const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
        const months = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"];
        return days[d.getDay()] + ", " + d.getDate() + " " + months[d.getMonth()];
    }

    readonly property var liveNow: clock.date || new Date()

    readonly property string clockHeroTime: {
        const d = clock.date || liveNow || new Date();
        if (theme && theme.clock24h) return Qt.formatDateTime(d, "HH:mm");
        let h = d.getHours() % 12;
        if (h === 0) h = 12;
        return String(h).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0");
    }

    readonly property string clockHeroSeconds: {
        const d = clock.date || liveNow || new Date();
        return ":" + String(d.getSeconds()).padStart(2, "0");
    }

    readonly property string clockHeroAmPm: {
        const d = clock.date || liveNow || new Date();
        return d.getHours() >= 12 ? "PM" : "AM";
    }

    readonly property string dateFullLongText: {
        const d = clock.date || liveNow || new Date();
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];
        return days[d.getDay()] + ", " + d.getDate() + " de " + months[d.getMonth()] + " de " + d.getFullYear();
    }

    // =========================================================================
    // 2A. CLIMA EN VIVO A ESTA HORA Y PRONÓSTICO HORARIO (Open-Meteo + IP Geo)
    // =========================================================================
    property string weatherConfiguredCity: "Auto"
    property string weatherConfiguredTimezone: "UTC"
    property string weatherCity: "Auto"
    property string weatherTimezone: "UTC"
    property int weatherTempC: 23
    property int weatherFeelsLikeC: 21
    property int weatherMaxC: 29
    property int weatherMinC: 16
    property int weatherHumidity: 39
    property real weatherWindKmh: 9.8
    property int weatherRainProb: 0
    property string weatherCondition: "Despejado"
    property string weatherIcon: "moon"
    property bool weatherIsDay: false
    property bool weatherLoading: false
    property string weatherUpdatedTime: "Ahora"
    property var weatherHourly: []

    onWeatherConfiguredCityChanged: { if (theme) theme.scheduleSaveConfig(); }
    onWeatherConfiguredTimezoneChanged: { if (theme) theme.scheduleSaveConfig(); }

    function refreshWeather() {
        weatherLoading = true;
        weatherFetchProc.running = false;
        weatherFetchProc.running = true;
    }

    property var weatherFetchProc: Process {
        command: [
            "python3", "-c",
            "import json, urllib.request, datetime\n" +
            "def wmo_info(code, is_day):\n" +
            "    if code == 0: return ('Despejado', 'sun' if is_day else 'moon')\n" +
            "    if code in (1, 2): return ('Parcialmente nublado', 'sun-moon' if is_day else 'cloud')\n" +
            "    if code == 3: return ('Nublado', 'cloud')\n" +
            "    if code in (45, 48): return ('Neblina', 'cloud')\n" +
            "    if code in (51, 53, 55, 61, 63, 65, 80, 81, 82): return ('Lluvia', 'cloud-rain')\n" +
            "    if code in (95, 96, 99): return ('Tormenta eléctrica', 'cloud-lightning')\n" +
            "    return ('Despejado', 'sun' if is_day else 'moon')\n" +
            "try:\n" +
            "    geo = json.loads(urllib.request.urlopen('https://ipinfo.io/json', timeout=3).read())\n" +
            "    lat, lon = geo.get('loc', '0.0,0.0').split(',')\n" +
            "    c_name, r_name = geo.get('city', ''), geo.get('region', '')\n" +
            "    city = f'{c_name}, {r_name}'.strip(', ') if (c_name or r_name) else 'Local'\n" +
            "    tz = geo.get('timezone', 'UTC')\n" +
            "except Exception:\n" +
            "    lat, lon, city, tz = '0.0', '0.0', 'Local', 'UTC'\n" +
            "url = f'https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,wind_speed_10m&hourly=temperature_2m,weather_code,precipitation_probability,is_day&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=2'\n" +
            "w = json.loads(urllib.request.urlopen(url, timeout=4).read())\n" +
            "cur = w.get('current', {})\n" +
            "daily = w.get('daily', {})\n" +
            "hourly = w.get('hourly', {})\n" +
            "is_day = int(cur.get('is_day', 0)) == 1\n" +
            "desc, icon = wmo_info(int(cur.get('weather_code', 0)), is_day)\n" +
            "now_str = datetime.datetime.now().strftime('%Y-%m-%dT%H:00')\n" +
            "times = hourly.get('time', [])\n" +
            "start_idx = times.index(now_str) if now_str in times else 0\n" +
            "h_list = []\n" +
            "for idx in range(start_idx, min(start_idx + 6, len(times))):\n" +
            "    t_iso = times[idx]\n" +
            "    hh = 'Ahora' if idx == start_idx else t_iso.split('T')[1][:5]\n" +
            "    h_code = int(hourly.get('weather_code', [0]*len(times))[idx])\n" +
            "    h_day = int(hourly.get('is_day', [0]*len(times))[idx]) == 1\n" +
            "    _, h_icon = wmo_info(h_code, h_day)\n" +
            "    h_temp = round(float(hourly.get('temperature_2m', [20]*len(times))[idx]))\n" +
            "    h_rain = int(hourly.get('precipitation_probability', [0]*len(times))[idx] or 0)\n" +
            "    h_list.append({'hour': hh, 'temp': h_temp, 'icon': h_icon, 'rain': h_rain})\n" +
            "out = {\n" +
            "    'city': city, 'tz': tz,\n" +
            "    'temp': round(float(cur.get('temperature_2m', 23))),\n" +
            "    'feels': round(float(cur.get('apparent_temperature', 21))),\n" +
            "    'hum': int(cur.get('relative_humidity_2m', 40)),\n" +
            "    'wind': round(float(cur.get('wind_speed_10m', 8.0)), 1),\n" +
            "    'max': round(float((daily.get('temperature_2m_max') or [29])[0])),\n" +
            "    'min': round(float((daily.get('temperature_2m_min') or [16])[0])),\n" +
            "    'desc': desc, 'icon': icon, 'is_day': is_day,\n" +
            "    'rain_prob': h_list[0]['rain'] if h_list else 0,\n" +
            "    'updated': datetime.datetime.now().strftime('%H:%M'),\n" +
            "    'hourly': h_list\n" +
            "}\n" +
            "print(json.dumps(out, ensure_ascii=False))\n"
        ]
        running: false

        stdout: SplitParser {
            onRead: data => {
                const raw = data.trim();
                if (!raw) return;
                try {
                    const obj = JSON.parse(raw);
                    if (obj.city) svc.weatherCity = obj.city;
                    if (obj.tz) svc.weatherTimezone = obj.tz;
                    if (obj.temp !== undefined) svc.weatherTempC = obj.temp;
                    if (obj.feels !== undefined) svc.weatherFeelsLikeC = obj.feels;
                    if (obj.hum !== undefined) svc.weatherHumidity = obj.hum;
                    if (obj.wind !== undefined) svc.weatherWindKmh = obj.wind;
                    if (obj.max !== undefined) svc.weatherMaxC = obj.max;
                    if (obj.min !== undefined) svc.weatherMinC = obj.min;
                    if (obj.desc) svc.weatherCondition = obj.desc;
                    if (obj.icon) svc.weatherIcon = obj.icon;
                    if (obj.is_day !== undefined) svc.weatherIsDay = obj.is_day;
                    if (obj.rain_prob !== undefined) svc.weatherRainProb = obj.rain_prob;
                    if (obj.updated) svc.weatherUpdatedTime = obj.updated;
                    if (obj.hourly && Array.isArray(obj.hourly) && obj.hourly.length > 0) {
                        svc.weatherHourly = obj.hourly;
                    }
                } catch (e) {}
            }
        }

        onExited: {
            svc.weatherLoading = false;
        }
    }

    // =========================================================================
    // 2B. CALENDARIO MENSUAL Y RECORDATORIOS PERSISTENTES (~/.config/nimbo/calendar.json)
    // =========================================================================
    property int calViewYear: (new Date()).getFullYear()
    property int calViewMonth: (new Date()).getMonth()
    property string calSelectedDateIso: formatDateIso(new Date())
    property bool calAllDay: false
    property int calHour: (new Date()).getHours()
    property int calMinute: Math.floor((new Date()).getMinutes() / 5) * 5
    readonly property string calNewTime: calAllDay
        ? "Todo el día"
        : (String(calHour).padStart(2, "0") + ":" + String(calMinute).padStart(2, "0"))
    property string calNewColor: "coral" // "coral" | "green" | "blue"
    property var calendarReminders: []

    function stepCalHour(delta) {
        calAllDay = false;
        calHour = (calHour + delta + 24) % 24;
    }

    function stepCalMinute(delta) {
        calAllDay = false;
        let total = calHour * 60 + calMinute + delta;
        while (total < 0) total += 1440;
        total = total % 1440;
        calHour = Math.floor(total / 60);
        calMinute = total % 60;
    }

    function setCalHourFromText(txt) {
        const n = parseInt(String(txt || "").trim(), 10);
        if (!isNaN(n)) {
            calAllDay = false;
            calHour = Math.max(0, Math.min(23, n));
        }
    }

    function setCalMinuteFromText(txt) {
        const n = parseInt(String(txt || "").trim(), 10);
        if (!isNaN(n)) {
            calAllDay = false;
            calMinute = Math.max(0, Math.min(59, n));
        }
    }

    function setCalTimeNow() {
        const now = clock.date || new Date();
        calAllDay = false;
        calHour = now.getHours();
        calMinute = now.getMinutes();
    }

    function formatDateIso(d) {
        if (!d) d = new Date();
        const y = d.getFullYear();
        const m = String(d.getMonth() + 1).padStart(2, "0");
        const day = String(d.getDate()).padStart(2, "0");
        return y + "-" + m + "-" + day;
    }

    readonly property string todayIso: {
        const d = clock.date || new Date();
        return formatDateIso(d);
    }

    readonly property string calMonthTitle: {
        const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
        const mName = months[Math.max(0, Math.min(11, calViewMonth))] || "Octubre";
        return mName + " " + calViewYear;
    }

    readonly property string calSelectedDateHuman: {
        const parts = (calSelectedDateIso || "").split("-");
        if (parts.length !== 3) return "Hoy";
        const y = parseInt(parts[0], 10);
        const m = parseInt(parts[1], 10) - 1;
        const day = parseInt(parts[2], 10);
        const dt = new Date(y, m, day);
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const months = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];
        const label = days[dt.getDay()] + ", " + day + " de " + months[m];
        return calSelectedDateIso === todayIso ? ("Hoy · " + label) : label;
    }

    readonly property var selectedDayReminders: {
        const list = calendarReminders || [];
        const sel = calSelectedDateIso;
        const filtered = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].date === sel) filtered.push(list[i]);
        }
        filtered.sort(function(a, b) {
            if (a.done !== b.done) return a.done ? 1 : -1;
            return String(a.time || "").localeCompare(String(b.time || ""));
        });
        return filtered;
    }

    readonly property int todayPendingCount: {
        const list = calendarReminders || [];
        const tIso = todayIso;
        let count = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].date === tIso && !list[i].done) count++;
        }
        return count;
    }

    readonly property var calDaysGrid: {
        const y = calViewYear;
        const m = calViewMonth;
        const firstDay = new Date(y, m, 1);
        // Lunes = 0 ... Domingo = 6
        const startWeekday = (firstDay.getDay() + 6) % 7;
        const daysInMonth = new Date(y, m + 1, 0).getDate();
        const daysInPrevMonth = new Date(y, m, 0).getDate();

        const rems = calendarReminders || [];
        const selIso = calSelectedDateIso;
        const tIso = todayIso;
        const cells = [];

        for (let i = 0; i < 42; i++) {
            let cellYear = y;
            let cellMonth = m;
            let cellDay = 1;
            let monthOffset = 0;

            if (i < startWeekday) {
                monthOffset = -1;
                cellDay = daysInPrevMonth - startWeekday + 1 + i;
                if (m === 0) {
                    cellMonth = 11;
                    cellYear = y - 1;
                } else {
                    cellMonth = m - 1;
                }
            } else if (i >= startWeekday + daysInMonth) {
                monthOffset = 1;
                cellDay = i - (startWeekday + daysInMonth) + 1;
                if (m === 11) {
                    cellMonth = 0;
                    cellYear = y + 1;
                } else {
                    cellMonth = m + 1;
                }
            } else {
                monthOffset = 0;
                cellDay = i - startWeekday + 1;
            }

            const iso = cellYear + "-" + String(cellMonth + 1).padStart(2, "0") + "-" + String(cellDay).padStart(2, "0");
            let count = 0;
            let hasPending = false;
            let dotColor = "coral";
            for (let r = 0; r < rems.length; r++) {
                if (rems[r].date === iso) {
                    count++;
                    if (!rems[r].done) {
                        hasPending = true;
                        dotColor = rems[r].color || "coral";
                    }
                }
            }

            cells.push({
                day: cellDay,
                year: cellYear,
                month: cellMonth,
                monthOffset: monthOffset,
                iso: iso,
                isCurrentMonth: monthOffset === 0,
                isToday: iso === tIso,
                isSelected: iso === selIso,
                count: count,
                hasPending: hasPending,
                dotColor: dotColor
            });
        }
        return cells;
    }

    function jumpCalendarToToday() {
        const now = clock.date || new Date();
        calViewYear = now.getFullYear();
        calViewMonth = now.getMonth();
        calSelectedDateIso = formatDateIso(now);
    }

    function prevCalendarMonth() {
        if (calViewMonth === 0) {
            calViewMonth = 11;
            calViewYear = calViewYear - 1;
        } else {
            calViewMonth = calViewMonth - 1;
        }
    }

    function nextCalendarMonth() {
        if (calViewMonth === 11) {
            calViewMonth = 0;
            calViewYear = calViewYear + 1;
        } else {
            calViewMonth = calViewMonth + 1;
        }
    }

    function selectCalendarCell(cell) {
        if (!cell) return;
        calSelectedDateIso = cell.iso;
        if (cell.monthOffset !== 0) {
            calViewYear = cell.year;
            calViewMonth = cell.month;
        }
    }

    function saveCalendarReminders() {
        const payload = JSON.stringify(calendarReminders || []);
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$HOME/.config/nimbo\" && printf '%s\\n' \"$1\" > \"$HOME/.config/nimbo/calendar.json\"",
            "--",
            payload
        ]);
    }

    function addCalendarReminder(titleText) {
        const clean = String(titleText || "").trim();
        if (clean.length === 0) return;
        const next = (calendarReminders || []).slice();
        next.push({
            id: String(Date.now()) + "_" + Math.floor(Math.random() * 1000),
            date: calSelectedDateIso,
            time: calNewTime,
            title: clean,
            color: calNewColor,
            done: false
        });
        calendarReminders = next;
        saveCalendarReminders();
    }

    function toggleCalendarReminderDone(remId) {
        const next = [];
        const list = calendarReminders || [];
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            if (item.id === remId) {
                next.push({
                    id: item.id,
                    date: item.date,
                    time: item.time,
                    title: item.title,
                    color: item.color || "coral",
                    done: !item.done
                });
            } else {
                next.push(item);
            }
        }
        calendarReminders = next;
        saveCalendarReminders();
    }

    function deleteCalendarReminder(remId) {
        const next = [];
        const list = calendarReminders || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].id !== remId) next.push(list[i]);
        }
        calendarReminders = next;
        saveCalendarReminders();
    }

    property var calendarLoadProc: Process {
        command: [
            "sh", "-c",
            "if [ -s \"$HOME/.config/nimbo/calendar.json\" ]; then cat \"$HOME/.config/nimbo/calendar.json\"; else echo '__EMPTY__'; fi"
        ]
        running: false

        stdout: SplitParser {
            onRead: data => {
                const raw = data.trim();
                if (!raw) return;
                if (raw === "__EMPTY__") {
                    const tIso = svc.formatDateIso(new Date());
                    svc.calendarReminders = [
                        { id: "seed_1", date: tIso, time: "10:00", title: "Revisar pendientes del día en Nimbo", color: "coral", done: false },
                        { id: "seed_2", date: tIso, time: "18:00", title: "Organizar agenda de la semana", color: "green", done: false }
                    ];
                    svc.saveCalendarReminders();
                    return;
                }
                try {
                    const parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        svc.calendarReminders = parsed;
                    }
                } catch (e) {}
            }
        }
    }

}
