# legion-keyboard-autodim

**MacBook-style keyboard backlight timeout for Windows laptops with a Dynamic Lighting (RGB) keyboard.**

The keyboard backlight smoothly fades out after a few seconds without keyboard / touchpad / mouse input and fades back in the moment you touch anything again – just like on a MacBook.

Made for the **Lenovo Legion 7 (15ASH11)**, where neither Lenovo Legion Space nor Lenovo Legion Toolkit offer a backlight timeout for the RGB keyboard. Because it only uses Windows' built-in *Dynamic Lighting*, it should also work on other laptops whose keyboard shows up under *Settings → Personalization → Dynamic Lighting*.

🇩🇪 [Deutsche Anleitung weiter unten](#deutsch)

---

## Features

- Fades out after **6 s** of inactivity (configurable)
- Soft, perceptually even fade-out (3 s) and quick fade-in (0.5 s)
- Starts automatically at logon, runs invisibly in the background
- Tray icon to pause or exit
- Picks up brightness changes you make yourself in Windows Settings
- No admin rights, no drivers, no third-party software – plain PowerShell
- Optional extra for Legion laptops: **power button LED auto-off** – see [Power button LED](#power-button-led-optional)

## Requirements

- Windows 11 with **Dynamic Lighting**
- A keyboard listed under *Settings → Personalization → Dynamic Lighting*

## Setup

### 1. Let Windows control the keyboard lighting

*Settings → Personalization → Dynamic Lighting → (your keyboard, e.g. "LEGION")*

1. Turn on **"Use Dynamic Lighting on this device"**.
2. Open **"Background light control"** and drag **"Dynamic Lighting background controller"** (the Windows one) to the **top** – above *Legion Lighting Controller* and similar vendor apps.
3. Set **Effects** to **Solid color**, pick your color (e.g. white) and set the brightness you want while typing.

### 2. Install

1. Download this repository (*Code → Download ZIP*) and extract it to a permanent folder, e.g. `Documents\KeyboardAutoDim`.
2. Double-click **`install.bat`**.

That's it. The script now runs in the background and starts automatically at every logon.

| File | Purpose |
|---|---|
| `install.bat` | Adds the autostart entry and starts the script |
| `restart.bat` | Restarts the script (e.g. after editing `settings.json`) |
| `uninstall.bat` | Stops the script, restores brightness, removes autostart |

## Configuration

Edit `settings.json` and run `restart.bat`:

```json
{
  "TimeoutSeconds": 6,
  "FadeOutMs": 3000,
  "FadeInMs": 500,
  "DeviceFilter": ""
}
```

`DeviceFilter` is an optional regular expression to limit the script to one device (matched against the registry key name, e.g. `"VID_048D&PID_C115"`). By default all devices with Dynamic Lighting enabled are used.

Log file: `%LOCALAPPDATA%\KeyboardAutoDim\log.txt`

## How it works

Windows stores the Dynamic Lighting brightness in the registry:

- `HKCU\Software\Microsoft\Lighting\Brightness` (global)
- `HKCU\Software\Microsoft\Lighting\Devices\<device>\Brightness` (per device)

The script watches the idle time (`GetLastInputInfo`) and animates the brightness value from your target brightness down to 0 and back.

**The important detail:** writing only the per-device value is *not* applied live – Windows only picks it up while the Dynamic Lighting settings page is open. Writing the **global value as well** makes Windows apply the change immediately. As far as we know this is not documented anywhere.

## Power button LED (optional)

On Legion laptops the power button LED shows the power mode (blue = Quiet, white = Balance, red = Performance, purple = Custom) and is always on. The extra script in [`power-led/`](power-led) switches it **off 3 s after logon**. After every **Fn + Q** mode change it lights up briefly in the new mode's color and goes off again after 3 s.

- Run **`power-led\install.bat`** and confirm the admin prompt (UAC). The LED is controlled through Lenovo's WMI interface, which needs admin rights. The script starts at every logon via the scheduled task **"PowerLedAutoOff"** (highest privileges, no window).
- `power-led\settings.json`: `OffDelaySeconds` (default 3), `OnLevel` (brightness of the flash, 2–4), `OffLevel` (1 = off).
- `power-led\uninstall.bat` removes the task and turns the LED back on.
- Log file: `%LOCALAPPDATA%\PowerLedAutoOff\log.txt`

How it works: `LENOVO_GAMEZONE_DATA.GetSmartFanMode` is polled every 250 ms to detect the mode change. The LED is `LENOVO_LIGHTING_METHOD.Set_Lighting_Current_Status` with `Lighting_ID = 4`; brightness level **1 turns it off**, 4 is full brightness (level 0 is ignored by the firmware). Every 2 s the script checks whether the firmware switched the LED back on (e.g. after sleep).

> Lenovo Legion Toolkit and Legion Space also control the LED and override the script. On our machine it only works with both uninstalled.

## Limitations / known issues

- **Workaround, not an official API.** It relies on undocumented Windows behaviour and may break with a future Windows update.
- **Tested only on a Lenovo Legion 7 15ASH11** (RGB keyboard, HID LampArray `048D:C115`). Reports from other laptops are very welcome.
- **Quiet mode (blue) on battery:** the Legion firmware switches the keyboard backlight off when you change to Quiet mode while running on battery. With the charger connected it stays on. Press **Fn + Space** once to switch it back on – after that the auto-dim works normally until the next mode change. Fn + Space is handled inside the firmware; we found no way to do the same from software (tried: Lenovo lighting ID 0, toggling Dynamic Lighting, `SetLightControlOwner`).
- **Lock screen:** When the PC is locked, Windows seems to hand the keyboard back to the device's own (firmware) lighting, so the script cannot switch it off there.
- **Effects saved by vendor tools persist:** a lighting effect set in Legion Toolkit / Legion Space (e.g. "pulse") can stay stored in the keyboard firmware after uninstalling the app and make the backlight drop out every few seconds. Fix: reinstall the app, set the lighting to a static / always-on effect, uninstall it again.
- Direct LampArray HID commands were tried as an alternative and were ignored by the firmware on this model.

## Troubleshooting

- **Nothing happens:** check `%LOCALAPPDATA%\KeyboardAutoDim\log.txt`. Make sure Dynamic Lighting is enabled for the keyboard and the Windows controller is at the top of *Background light control*.
- **Light goes off but vendor colors appear / flicker:** another app (Legion Space, Armoury Crate, OpenRGB, …) is taking over the lighting. Move the Windows controller to the top.
- **Backlight drops out every few seconds, even with the script paused:** an effect stored in the firmware – see *Effects saved by vendor tools persist* above.
- **Keyboard stays dark in Quiet mode:** you are on battery – press Fn + Space (see above).
- **Remove everything:** run `uninstall.bat` (and `power-led\uninstall.bat` if installed), then delete the folder.

## License

[MIT](LICENSE)

---

<a name="deutsch"></a>
## 🇩🇪 Deutsch

**Tastaturbeleuchtung wie beim MacBook:** Nach 6 Sekunden ohne Eingabe über Tastatur oder Touchpad blendet die Beleuchtung weich aus, bei der nächsten Eingabe sofort wieder ein. Entwickelt für das **Lenovo Legion 7 (15ASH11)** – Legion Space und Legion Toolkit bieten dafür keine Einstellung.

### Einrichtung

1. **Windows steuern lassen:** *Einstellungen → Personalisierung → Dynamische Beleuchtung → LEGION*
   - „Dynamische Beleuchtung auf diesem Gerät verwenden“ **ein**
   - Unter „Hintergrundlicht-Steuerelement“ **„Steuerung für dynamische Hintergrundbeleuchtung“** ganz nach oben ziehen
   - Effekt **„Einfarbig“**, Farbe (z. B. Weiß) und gewünschte Helligkeit einstellen
2. Repository als ZIP herunterladen, in einen festen Ordner entpacken (z. B. `Dokumente\KeyboardAutoDim`) und **`install.bat`** doppelklicken.

Fertig – das Skript läuft unsichtbar im Hintergrund und startet bei jeder Anmeldung automatisch. Über das Info-Symbol im Infobereich der Taskleiste kannst du es pausieren oder beenden.

### Anpassen

`settings.json` bearbeiten (Wartezeit, Ausblenddauer …) und `restart.bat` starten. Entfernen mit `uninstall.bat`.

### Power-Knopf-LED (optional)

Im Ordner [`power-led/`](power-led) liegt ein Zusatz für Legion-Laptops: Die Power-LED geht **3 s nach der Anmeldung aus**. Bei jedem Moduswechsel mit **Fn + Q** leuchtet sie kurz in der Farbe des neuen Modus auf und geht nach 3 s wieder aus.

- **`power-led\install.bat`** starten und die Admin-Abfrage bestätigen (die LED lässt sich nur mit Admin-Rechten über Lenovos WMI ansprechen). Gestartet wird über die geplante Aufgabe **„PowerLedAutoOff“** bei jeder Anmeldung.
- Einstellungen in `power-led\settings.json`, Entfernen mit `power-led\uninstall.bat`.
- Legion Toolkit und Legion Space steuern die LED ebenfalls und überschreiben den Zusatz – bei uns funktioniert es nur, wenn beide deinstalliert sind.

### Bekannte Einschränkungen

- Workaround über undokumentiertes Windows-Verhalten – kann durch Windows-Updates kaputtgehen.
- **Leiser Modus (blau) im Akkubetrieb:** Die Firmware schaltet die Tastaturbeleuchtung beim Wechsel in den leisen Modus ab, wenn kein Netzteil angeschlossen ist. Einmal **Fn + Leertaste** drücken, dann läuft das Auto-Aus wieder bis zum nächsten Moduswechsel. Per Software ließ sich das nicht nachbilden.
- **Gesperrter PC:** Beim Sperren gibt Windows die Beleuchtung an die Tastatur-Firmware zurück, dort bleibt sie an.
- **Gespeicherte Effekte:** Ein Effekt aus Legion Toolkit / Legion Space (z. B. „Pulsieren“) kann nach dem Deinstallieren in der Firmware bleiben und die Beleuchtung alle paar Sekunden kurz aussetzen lassen. Abhilfe: App neu installieren, Beleuchtung auf statisch / dauerhaft stellen, App wieder deinstallieren.
