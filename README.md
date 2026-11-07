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

## Limitations / known issues

- **Workaround, not an official API.** It relies on undocumented Windows behaviour and may break with a future Windows update.
- **Tested only on a Lenovo Legion 7 15ASH11** (RGB keyboard, HID LampArray `048D:C115`). Reports from other laptops are very welcome.
- **Lock screen:** When the PC is locked, Windows seems to hand the keyboard back to the device's own (firmware) lighting, so the script cannot switch it off there. Possible workaround on Legion laptops: set the lighting design in Legion Space to **"Off"** – Windows still controls the keyboard while you are logged in. *(Not yet confirmed.)*
- **Power button LED** (Legion): it is not part of Dynamic Lighting and can't be controlled by this script. If it stays on, check whether **Lenovo Legion Toolkit** is installed – on our machine the LED only went off after uninstalling Legion Toolkit.
- Direct LampArray HID commands and Lenovo WMI lighting calls were tried as alternatives and were ignored by the firmware on this model.

## Troubleshooting

- **Nothing happens:** check `%LOCALAPPDATA%\KeyboardAutoDim\log.txt`. Make sure Dynamic Lighting is enabled for the keyboard and the Windows controller is at the top of *Background light control*.
- **Light goes off but vendor colors appear / flicker:** another app (Legion Space, Armoury Crate, OpenRGB, …) is taking over the lighting. Move the Windows controller to the top.
- **Remove everything:** run `uninstall.bat`, then delete the folder.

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

### Bekannte Einschränkungen

- Workaround über undokumentiertes Windows-Verhalten – kann durch Windows-Updates kaputtgehen.
- **Gesperrter PC:** Beim Sperren gibt Windows die Beleuchtung an die Tastatur-Firmware zurück. Mögliche Abhilfe: in Legion Space das Beleuchtungsdesign **„Aus“** wählen (noch nicht bestätigt).
- **Power-Knopf-LED:** wird nicht gesteuert. Bei uns ging sie erst aus, nachdem **Lenovo Legion Toolkit deinstalliert** wurde.
