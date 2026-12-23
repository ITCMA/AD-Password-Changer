# AD-Password-Changer

**Deutsch** | [English](#english)

Schlankes PowerShell-GUI-Tool, mit dem Benutzer ihr eigenes Active-Directory-Kennwort selbst ändern können (Self-Service). Läuft im Benutzerkontext, ohne Admin-Rechte.

<img width="682" alt="Dialog zum Ändern des Kennworts mit Live-Prüfung der Anforderungen" src="docs/dialog.png" />

<img width="682" alt="Erfolgsmeldung nach der Änderung des Kennworts" src="docs/success.png" />

*Screenshots im Demo-Modus mit englischer Oberfläche.*

## Funktionen

- 🔐 Ändert das eigene Kennwort über `UserPrincipal.ChangePassword()`. Das alte Kennwort ist immer nötig (kein administratives Zurücksetzen).
- ✅ Prüft die Anforderungen live beim Tippen. Mindestlänge und Kennworthistorie kommen aus dem AD, auch aus Fine-Grained Policies, soweit lesbar.
- ⏳ Zeigt Alter und Ablaufdatum des Kennworts und warnt vor dem Ablauf.
- 💬 Verständliche Erfolgs- und Fehlermeldungen, bei Fehlern mit Code für den Support.
- 🌍 Deutsch, Englisch, Französisch, Italienisch und Spanisch: automatisch erkannt und im Fenster umschaltbar.
- 🖥️ Reine Windows-Forms-Oberfläche, als EXE ohne Konsolenfenster und als Citrix Published App nutzbar.

## Download

**[Password-Changer.exe herunterladen](https://github.com/ITCMA/AD-Password-Changer/releases/latest)** (aktuelles Release, nicht signiert)

Alternativ das Skript `Password-Changer.ps1` direkt verwenden oder die [EXE selbst bauen](#exe-erstellen).

## Voraussetzungen

- Domänengebundener Windows-Rechner, Anmeldung mit einem Domänenkonto
- Windows PowerShell 5.1 (in Windows enthalten) oder PowerShell 7+

## Verwendung

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Password-Changer.ps1
```

| Parameter | Wirkung |
|---|---|
| `-Language en` | Sprache erzwingen: `de`, `en`, `fr`, `it`, `es` |
| `-Demo` | Oberfläche ohne Domäne ansehen. Es wird **kein** Kennwort geändert; das alte Kennwort `wrong` simuliert einen Fehler. |

## EXE erstellen

Mit dem Open-Source-Modul [ps2exe](https://github.com/MScholtes/PS2EXE):

```powershell
Install-Module -Name ps2exe -Scope CurrentUser
powershell.exe -ExecutionPolicy Bypass -File .\build.ps1
```

> ⚠️ Die frühere `Password-Changer.exe` (Version 1.0) bitte nicht mehr verwenden: Ihr Feld „Kennwort bestätigen“ übersieht Unterschiede in der Groß-/Kleinschreibung.

- **� statt Umlauten in der EXE?** Dann war das Skript als ANSI gespeichert. `build.ps1` erkennt das und wandelt es um, deshalb `Invoke-ps2exe` nicht direkt aufrufen.
- **Virenscanner-Alarm?** Frisch erzeugte ps2exe-Dateien gelten manchen Scannern als verdächtig. Die EXE signieren oder beim Hersteller freigeben lassen.

## Anpassen

Am Anfang von `Password-Changer.ps1`:

| Einstellung | Standard | Bedeutung |
|---|---|---|
| `$MinimumLength` | 10 | Mindestlänge; verlangt das AD mehr, gilt der höhere Wert |
| `$ExpiryWarningDays` | 14 | Warnung ab so vielen Tagen vor Ablauf |
| `$Strings` | | Alle Texte. Für eine neue Sprache einen Block kopieren, übersetzen und in `$LanguageNames` und `$LanguageCultures` eintragen. |

Die Datei als **UTF-8 mit BOM** speichern, sonst zeigt Windows PowerShell 5.1 Umlaute falsch an.

Tests mit [Pester](https://pester.dev) 5 oder neuer: `Invoke-Pester ./tests`

## Neues Release

GitHub testet und baut die EXE bei jeder Änderung automatisch. Für ein neues Release:

1. [Actions > Build](https://github.com/ITCMA/AD-Password-Changer/actions/workflows/build.yml) öffnen, **Run workflow** wählen und die Version eingeben, z. B. `2.1.0`.
2. Den Entwurf unter [Releases](https://github.com/ITCMA/AD-Password-Changer/releases) öffnen, die EXE testen und mit **Publish release** veröffentlichen.

## Verteilung

- Verknüpfung auf dem Desktop oder im Startmenü per GPO oder Softwareverteilung
- Citrix Published App
- Signiert über SCCM, Intune (Win32-App) oder ein internes Repository

## Sicherheit

- Das Tool ersetzt **nicht** die Kennwortrichtlinie des AD. Die Prüfungen im Fenster geben nur schnelles Feedback, verbindlich entscheidet der Domänencontroller.
- Das Tool protokolliert oder speichert keine Kennwörter.
- Mehrere Versuche mit falschem altem Kennwort können das Konto sperren, je nach Richtlinie der Domäne.
- Skript und EXE vor der Verteilung signieren.

---

## English

A lightweight PowerShell GUI tool that lets users change their own Active Directory password (self-service). Runs in the user context, no admin rights required.

<img width="682" alt="Password change dialog with live requirement checks" src="docs/dialog.png" />

<img width="682" alt="Success message after changing the password" src="docs/success.png" />

*Screenshots taken in demo mode.*

### Features

- 🔐 Changes the user's own password via `UserPrincipal.ChangePassword()`. The old password is always required (not an administrative reset).
- ✅ Checks the requirements live while typing. Minimum length and password history are read from AD, including fine-grained policies where readable.
- ⏳ Shows password age and expiry date and warns before expiry.
- 💬 Clear success and failure messages; failures include a code for IT support.
- 🌍 German, English, French, Italian and Spanish: detected automatically and switchable in the window.
- 🖥️ Pure Windows Forms UI, no console window when built as an EXE, usable as a Citrix published app.

### Download

**[Download Password-Changer.exe](https://github.com/ITCMA/AD-Password-Changer/releases/latest)** (latest release, not signed)

Alternatively, run the script `Password-Changer.ps1` directly or [build the EXE yourself](#build-as-exe).

### Requirements

- Domain-joined Windows computer, logged on with a domain account
- Windows PowerShell 5.1 (included in Windows) or PowerShell 7+

### Usage

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Password-Changer.ps1
```

| Parameter | Effect |
|---|---|
| `-Language en` | Force a language: `de`, `en`, `fr`, `it`, `es` |
| `-Demo` | Preview the UI without a domain. **No** password is changed; the old password `wrong` simulates a failure. |

### Build as EXE

Using the open-source module [ps2exe](https://github.com/MScholtes/PS2EXE):

```powershell
Install-Module -Name ps2exe -Scope CurrentUser
powershell.exe -ExecutionPolicy Bypass -File .\build.ps1
```

> ⚠️ Please stop using the earlier `Password-Changer.exe` (version 1.0): its "Confirm password" field misses differences in upper/lower case.

- **� instead of special characters in the EXE?** The script was saved as ANSI. `build.ps1` detects and converts this, so do not call `Invoke-ps2exe` directly.
- **Antivirus warning?** Some scanners flag freshly built ps2exe files. Sign the EXE or submit it to the vendor.

### Customize

At the top of `Password-Changer.ps1`:

| Setting | Default | Meaning |
|---|---|---|
| `$MinimumLength` | 10 | Minimum length; if AD demands more, the higher value applies |
| `$ExpiryWarningDays` | 14 | Warn this many days before expiry |
| `$Strings` | | All texts. To add a language, copy a block, translate it and add it to `$LanguageNames` and `$LanguageCultures`. |

Save the file as **UTF-8 with BOM**, otherwise Windows PowerShell 5.1 garbles special characters.

Tests with [Pester](https://pester.dev) 5 or later: `Invoke-Pester ./tests`

### New release

GitHub tests and builds the EXE automatically on every change. To create a release:

1. Open [Actions > Build](https://github.com/ITCMA/AD-Password-Changer/actions/workflows/build.yml), choose **Run workflow** and enter the version, e.g. `2.1.0`.
2. Open the draft under [Releases](https://github.com/ITCMA/AD-Password-Changer/releases), test the EXE and choose **Publish release**.

### Security

- The tool does **not** replace the AD password policy. The checks in the window are for quick feedback only; the domain controller has the final say.
- The tool does not log or store passwords.
- Repeated attempts with a wrong old password may lock the account, depending on the domain policy.
- Sign the script and EXE before deploying them.
