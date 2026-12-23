<#
.SYNOPSIS
    GUI-Tool zum Ändern des eigenen Active-Directory-Kennworts (Self-Service).
    GUI tool for changing your own Active Directory password (self-service).

.DESCRIPTION
    DE: Läuft im Kontext des angemeldeten Benutzers, ohne Admin-Rechte. Zeigt Alter
        und Ablauf des Kennworts, prüft die Eingabe live und ändert das Kennwort über
        UserPrincipal.ChangePassword(alt, neu). Das alte Kennwort ist zwingend nötig
        (kein administratives Zurücksetzen).
    EN: Runs as the logged-on user, no admin rights. Shows password age and expiry,
        validates input live and changes the password via
        UserPrincipal.ChangePassword(old, new). The old password is always required
        (not an administrative reset).

    Die Prüfungen im Skript dienen nur dem schnellen Feedback; verbindlich ist immer
    die Richtlinie auf dem Domänencontroller.
    The checks in this script are for early feedback only; the domain controller
    always enforces the actual policy.

.PARAMETER Language
    Sprache erzwingen / force a language: de, en, fr, it, es.
    Ohne Angabe wird sie automatisch erkannt. / Detected automatically if omitted.

.PARAMETER Demo
    Oberfläche ohne Domäne ansehen; es wird KEIN Kennwort geändert. Das alte Kennwort
    "wrong" simuliert einen Fehlschlag.
    Preview the UI without a domain; NO password is changed. The old password "wrong"
    simulates a failure.

.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -File .\Password-Changer.ps1

.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -File .\Password-Changer.ps1 -Demo -Language en

.NOTES
    Datei als UTF-8 MIT BOM speichern, sonst zeigt Windows PowerShell 5.1 Umlaute falsch an.
    Save as UTF-8 WITH BOM, otherwise Windows PowerShell 5.1 garbles non-ASCII characters.
    EXE erstellen / building an EXE: siehe / see README.md
#>
param(
    [string]$Language,
    [switch]$Demo
)

# ============================================================================
# EINSTELLUNGEN / SETTINGS
# ============================================================================
# Mindestlänge des Tools. Verlangt die AD-Richtlinie mehr, gilt der höhere Wert.
# Minimum length used by this tool. If the AD policy demands more, the higher value applies.
$MinimumLength = 10
# Ab so vielen Tagen vor Ablauf wird gewarnt. / Warn this many days before expiry.
$ExpiryWarningDays = 14

# ============================================================================
# TEXTBAUSTEINE / STRING TABLES
# ============================================================================
# Neue Sprache: Block kopieren, übersetzen, in $LanguageNames und $LanguageCultures ergänzen.
# New language: copy a block, translate it, add it to $LanguageNames and $LanguageCultures.
$LanguageNames    = [ordered]@{ de = 'Deutsch'; en = 'English'; fr = 'Français'; it = 'Italiano'; es = 'Español' }
$LanguageCultures = @{ de = 'de-DE'; en = 'en-GB'; fr = 'fr-FR'; it = 'it-IT'; es = 'es-ES' }

$Strings = @{
    de = @{
        FormTitle      = 'Kennwort ändern'
        LanguageLabel  = 'Sprache'
        AgeKnown       = 'Kennwort zuletzt geändert am {0} (vor {1} Tagen)'
        AgeToday       = 'Kennwort zuletzt geändert: heute'
        AgeUnknown     = 'Kennwortalter konnte nicht ermittelt werden.'
        ExpiresOn      = 'Läuft ab am {0} (noch {1} Tage)'
        ExpiresToday   = 'Läuft in weniger als 24 Stunden ab!'
        Expired        = 'Das Kennwort ist abgelaufen.'
        ExpiresNever   = 'Das Kennwort läuft nicht ab.'
        OldPwLabel     = 'Aktuelles Kennwort'
        NewPwLabel     = 'Neues Kennwort'
        ConfirmPwLabel = 'Neues Kennwort wiederholen'
        ShowInput      = 'Kennwörter anzeigen'
        CapsLock       = 'Feststelltaste ist aktiv'
        RulesTitle     = 'Anforderungen an das neue Kennwort'
        RuleLength     = 'Mindestens {0} Zeichen'
        RuleGroups     = 'Groß- und Kleinbuchstaben, Ziffer und Sonderzeichen'
        RuleName       = 'Enthält weder Benutzer- noch Anzeigenamen'
        RuleDifferent  = 'Unterscheidet sich vom aktuellen Kennwort'
        RuleMatch      = 'Beide Eingaben stimmen überein'
        HistoryNote    = 'Die letzten {0} Kennwörter können nicht wiederverwendet werden.'
        ChangeButton   = 'Kennwort ändern'
        CloseButton    = 'Schließen'
        Working        = 'Kennwort wird geändert. Bitte warten ...'
        FillAll        = 'Bitte füllen Sie alle drei Felder aus.'
        RulesNotMet    = 'Das neue Kennwort erfüllt noch nicht alle Anforderungen. Bitte beachten Sie die rot markierten Punkte.'
        TooEarly       = 'Ihr Kennwort wurde erst kürzlich geändert. Eine erneute Änderung ist voraussichtlich erst ab {0} möglich.'
        CannotChange   = 'Ihr Konto darf das Kennwort nicht selbst ändern. Bitte wenden Sie sich an den IT-Support.'
        Success        = 'Ihr Kennwort wurde erfolgreich geändert.'
        SuccessTitle   = 'Kennwort geändert'
        SuccessHint    = "Verwenden Sie ab sofort das neue Kennwort.`n`nSperren Sie Ihren PC einmal (Windows+L) und entsperren Sie ihn mit dem neuen Kennwort. Aktualisieren Sie es auch auf Smartphone, Tablet und im VPN."
        FailedTitle    = 'Kennwort nicht geändert'
        FailWrongOld   = 'Das aktuelle Kennwort ist falsch. Achtung: Mehrere Fehlversuche können Ihr Konto sperren.'
        FailPolicy     = 'Die Domäne hat das neue Kennwort abgelehnt. Mögliche Gründe: zu kurz, zu einfach, bereits verwendet oder letzte Änderung zu kurz her.'
        FailLocked     = 'Ihr Konto ist gesperrt. Bitte versuchen Sie es später erneut oder wenden Sie sich an den IT-Support.'
        FailDenied     = 'Die Änderung wurde verweigert. Eventuell dürfen Sie das Kennwort nicht oder noch nicht wieder ändern.'
        FailDisabled   = 'Ihr Konto ist deaktiviert oder abgelaufen. Bitte wenden Sie sich an den IT-Support.'
        FailServer     = 'Es ist kein Domänencontroller erreichbar. Bitte prüfen Sie die Netzwerk- oder VPN-Verbindung.'
        FailUnknown    = 'Unerwarteter Fehler: {0}'
        ConnectTitle   = 'Keine Verbindung zu Active Directory'
        ConnectBody    = "Ihr Domänenkonto konnte nicht gelesen werden.`n`nBitte prüfen Sie:`n- Ist der PC mit dem Firmennetz oder VPN verbunden?`n- Sind Sie mit einem Domänenkonto angemeldet?`n`nTechnische Details: {0}"
    }
    en = @{
        FormTitle      = 'Change password'
        LanguageLabel  = 'Language'
        AgeKnown       = 'Password last changed on {0} ({1} days ago)'
        AgeToday       = 'Password last changed: today'
        AgeUnknown     = 'Password age could not be determined.'
        ExpiresOn      = 'Expires on {0} ({1} days left)'
        ExpiresToday   = 'Expires in less than 24 hours!'
        Expired        = 'The password has expired.'
        ExpiresNever   = 'The password does not expire.'
        OldPwLabel     = 'Current password'
        NewPwLabel     = 'New password'
        ConfirmPwLabel = 'Repeat new password'
        ShowInput      = 'Show passwords'
        CapsLock       = 'Caps Lock is on'
        RulesTitle     = 'New password requirements'
        RuleLength     = 'At least {0} characters'
        RuleGroups     = 'Upper- and lowercase letters, a digit and a special character'
        RuleName       = 'Contains neither user name nor display name'
        RuleDifferent  = 'Differs from the current password'
        RuleMatch      = 'Both entries match'
        HistoryNote    = 'The last {0} passwords cannot be reused.'
        ChangeButton   = 'Change password'
        CloseButton    = 'Close'
        Working        = 'Changing password. Please wait ...'
        FillAll        = 'Please fill in all three fields.'
        RulesNotMet    = 'The new password does not meet all requirements yet. Please check the items marked in red.'
        TooEarly       = 'Your password was changed only recently. You will probably not be able to change it again before {0}.'
        CannotChange   = 'Your account is not allowed to change its own password. Please contact IT support.'
        Success        = 'Your password has been changed successfully.'
        SuccessTitle   = 'Password changed'
        SuccessHint    = "Please use the new password from now on.`n`nLock your PC once (Windows+L) and unlock it with the new password. Also update it on your phone, tablet and VPN."
        FailedTitle    = 'Password not changed'
        FailWrongOld   = 'The current password is incorrect. Caution: several failed attempts may lock your account.'
        FailPolicy     = 'The domain rejected the new password. Possible reasons: too short, too simple, used before, or last changed too recently.'
        FailLocked     = 'Your account is locked. Please try again later or contact IT support.'
        FailDenied     = 'The change was denied. You may not be allowed to change the password, or not yet again.'
        FailDisabled   = 'Your account is disabled or has expired. Please contact IT support.'
        FailServer     = 'No domain controller can be reached. Please check your network or VPN connection.'
        FailUnknown    = 'Unexpected error: {0}'
        ConnectTitle   = 'No connection to Active Directory'
        ConnectBody    = "Your domain account could not be read.`n`nPlease check:`n- Is the PC connected to the company network or VPN?`n- Are you logged on with a domain account?`n`nTechnical details: {0}"
    }
    fr = @{
        FormTitle      = 'Modifier le mot de passe'
        LanguageLabel  = 'Langue'
        AgeKnown       = 'Mot de passe modifié le {0} (il y a {1} jours)'
        AgeToday       = "Mot de passe modifié aujourd'hui"
        AgeUnknown     = "L'ancienneté du mot de passe n'a pas pu être déterminée."
        ExpiresOn      = 'Expire le {0} (encore {1} jours)'
        ExpiresToday   = 'Expire dans moins de 24 heures !'
        Expired        = 'Le mot de passe a expiré.'
        ExpiresNever   = "Le mot de passe n'expire pas."
        OldPwLabel     = 'Mot de passe actuel'
        NewPwLabel     = 'Nouveau mot de passe'
        ConfirmPwLabel = 'Répéter le nouveau mot de passe'
        ShowInput      = 'Afficher les mots de passe'
        CapsLock       = 'Verr. Maj activé'
        RulesTitle     = 'Exigences du nouveau mot de passe'
        RuleLength     = 'Au moins {0} caractères'
        RuleGroups     = 'Majuscules, minuscules, un chiffre et un caractère spécial'
        RuleName       = "Ne contient ni nom d'utilisateur ni nom complet"
        RuleDifferent  = 'Diffère du mot de passe actuel'
        RuleMatch      = 'Les deux saisies sont identiques'
        HistoryNote    = 'Les {0} derniers mots de passe ne peuvent pas être réutilisés.'
        ChangeButton   = 'Modifier'
        CloseButton    = 'Fermer'
        Working        = 'Modification en cours. Veuillez patienter ...'
        FillAll        = 'Veuillez remplir les trois champs.'
        RulesNotMet    = 'Le nouveau mot de passe ne remplit pas encore toutes les exigences. Vérifiez les points marqués en rouge.'
        TooEarly       = 'Votre mot de passe a été modifié récemment. Une nouvelle modification ne sera probablement pas possible avant le {0}.'
        CannotChange   = "Votre compte n'est pas autorisé à modifier son mot de passe. Veuillez contacter le support informatique."
        Success        = 'Votre mot de passe a été modifié avec succès.'
        SuccessTitle   = 'Mot de passe modifié'
        SuccessHint    = "Utilisez dès maintenant le nouveau mot de passe.`n`nVerrouillez une fois votre PC (Windows+L) et déverrouillez-le avec le nouveau mot de passe. Mettez-le aussi à jour sur votre téléphone, votre tablette et votre VPN."
        FailedTitle    = 'Mot de passe non modifié'
        FailWrongOld   = 'Le mot de passe actuel est incorrect. Attention : plusieurs échecs peuvent verrouiller votre compte.'
        FailPolicy     = 'Le domaine a refusé le nouveau mot de passe. Raisons possibles : trop court, trop simple, déjà utilisé ou modifié trop récemment.'
        FailLocked     = 'Votre compte est verrouillé. Réessayez plus tard ou contactez le support informatique.'
        FailDenied     = "La modification a été refusée. Vous n'êtes peut-être pas autorisé à modifier le mot de passe, ou pas encore."
        FailDisabled   = 'Votre compte est désactivé ou a expiré. Veuillez contacter le support informatique.'
        FailServer     = "Aucun contrôleur de domaine n'est joignable. Vérifiez votre connexion réseau ou VPN."
        FailUnknown    = 'Erreur inattendue : {0}'
        ConnectTitle   = 'Aucune connexion à Active Directory'
        ConnectBody    = "Votre compte de domaine n'a pas pu être lu.`n`nVeuillez vérifier :`n- Le PC est-il connecté au réseau de l'entreprise ou au VPN ?`n- Avez-vous ouvert la session avec un compte de domaine ?`n`nDétails techniques : {0}"
    }
    it = @{
        FormTitle      = 'Modifica password'
        LanguageLabel  = 'Lingua'
        AgeKnown       = 'Password modificata il {0} ({1} giorni fa)'
        AgeToday       = 'Password modificata oggi'
        AgeUnknown     = "Impossibile determinare l'età della password."
        ExpiresOn      = 'Scade il {0} (ancora {1} giorni)'
        ExpiresToday   = 'Scade tra meno di 24 ore!'
        Expired        = 'La password è scaduta.'
        ExpiresNever   = 'La password non scade.'
        OldPwLabel     = 'Password attuale'
        NewPwLabel     = 'Nuova password'
        ConfirmPwLabel = 'Ripeti la nuova password'
        ShowInput      = 'Mostra le password'
        CapsLock       = 'Bloc Maiusc attivo'
        RulesTitle     = 'Requisiti della nuova password'
        RuleLength     = 'Almeno {0} caratteri'
        RuleGroups     = 'Maiuscole, minuscole, una cifra e un carattere speciale'
        RuleName       = 'Non contiene il nome utente né il nome visualizzato'
        RuleDifferent  = 'È diversa dalla password attuale'
        RuleMatch      = 'Le due password inserite coincidono'
        HistoryNote    = 'Le ultime {0} password non possono essere riutilizzate.'
        ChangeButton   = 'Modifica password'
        CloseButton    = 'Chiudi'
        Working        = 'Modifica della password in corso. Attendere ...'
        FillAll        = 'Compila tutti e tre i campi.'
        RulesNotMet    = 'La nuova password non soddisfa ancora tutti i requisiti. Controlla i punti contrassegnati in rosso.'
        TooEarly       = 'La password è stata modificata di recente. Probabilmente non sarà possibile modificarla di nuovo prima del {0}.'
        CannotChange   = "Il tuo account non è autorizzato a modificare la password. Contatta il supporto IT."
        Success        = 'La password è stata modificata correttamente.'
        SuccessTitle   = 'Password modificata'
        SuccessHint    = "Da ora usa la nuova password.`n`nBlocca una volta il PC (Windows+L) e sbloccalo con la nuova password. Aggiornala anche su telefono, tablet e VPN."
        FailedTitle    = 'Password non modificata'
        FailWrongOld   = "La password attuale non è corretta. Attenzione: più tentativi errati possono bloccare l'account."
        FailPolicy     = 'Il dominio ha rifiutato la nuova password. Possibili motivi: troppo corta, troppo semplice, già usata o modificata troppo di recente.'
        FailLocked     = "Il tuo account è bloccato. Riprova più tardi o contatta il supporto IT."
        FailDenied     = 'La modifica è stata negata. Forse non sei autorizzato a modificare la password, o non ancora.'
        FailDisabled   = "Il tuo account è disattivato o scaduto. Contatta il supporto IT."
        FailServer     = 'Nessun controller di dominio raggiungibile. Controlla la connessione di rete o VPN.'
        FailUnknown    = 'Errore imprevisto: {0}'
        ConnectTitle   = 'Nessuna connessione ad Active Directory'
        ConnectBody    = "Impossibile leggere il tuo account di dominio.`n`nVerifica:`n- Il PC è connesso alla rete aziendale o alla VPN?`n- Hai effettuato l'accesso con un account di dominio?`n`nDettagli tecnici: {0}"
    }
    es = @{
        FormTitle      = 'Cambiar contraseña'
        LanguageLabel  = 'Idioma'
        AgeKnown       = 'Contraseña cambiada el {0} (hace {1} días)'
        AgeToday       = 'Contraseña cambiada hoy'
        AgeUnknown     = 'No se pudo determinar la antigüedad de la contraseña.'
        ExpiresOn      = 'Caduca el {0} (quedan {1} días)'
        ExpiresToday   = '¡Caduca en menos de 24 horas!'
        Expired        = 'La contraseña ha caducado.'
        ExpiresNever   = 'La contraseña no caduca.'
        OldPwLabel     = 'Contraseña actual'
        NewPwLabel     = 'Nueva contraseña'
        ConfirmPwLabel = 'Repetir la nueva contraseña'
        ShowInput      = 'Mostrar contraseñas'
        CapsLock       = 'Bloq Mayús activado'
        RulesTitle     = 'Requisitos de la nueva contraseña'
        RuleLength     = 'Al menos {0} caracteres'
        RuleGroups     = 'Mayúsculas, minúsculas, un número y un carácter especial'
        RuleName       = 'No contiene el nombre de usuario ni el nombre completo'
        RuleDifferent  = 'Es distinta de la contraseña actual'
        RuleMatch      = 'Ambas entradas coinciden'
        HistoryNote    = 'No se pueden reutilizar las últimas {0} contraseñas.'
        ChangeButton   = 'Cambiar contraseña'
        CloseButton    = 'Cerrar'
        Working        = 'Cambiando la contraseña. Espere ...'
        FillAll        = 'Rellene los tres campos.'
        RulesNotMet    = 'La nueva contraseña aún no cumple todos los requisitos. Revise los puntos marcados en rojo.'
        TooEarly       = 'Su contraseña se cambió hace poco. Probablemente no podrá volver a cambiarla antes del {0}.'
        CannotChange   = 'Su cuenta no tiene permiso para cambiar la contraseña. Contacte con el soporte de TI.'
        Success        = 'Su contraseña se ha cambiado correctamente.'
        SuccessTitle   = 'Contraseña cambiada'
        SuccessHint    = "Utilice la nueva contraseña a partir de ahora.`n`nBloquee el PC una vez (Windows+L) y desbloquéelo con la nueva contraseña. Actualícela también en el teléfono, la tableta y la VPN."
        FailedTitle    = 'Contraseña no cambiada'
        FailWrongOld   = 'La contraseña actual es incorrecta. Atención: varios intentos fallidos pueden bloquear su cuenta.'
        FailPolicy     = 'El dominio ha rechazado la nueva contraseña. Posibles motivos: demasiado corta, demasiado simple, ya utilizada o cambiada hace muy poco.'
        FailLocked     = 'Su cuenta está bloqueada. Inténtelo más tarde o contacte con el soporte de TI.'
        FailDenied     = 'Se ha denegado el cambio. Es posible que no pueda cambiar la contraseña, o que aún no pueda volver a hacerlo.'
        FailDisabled   = 'Su cuenta está desactivada o ha caducado. Contacte con el soporte de TI.'
        FailServer     = 'No se puede acceder a ningún controlador de dominio. Compruebe la conexión de red o VPN.'
        FailUnknown    = 'Error inesperado: {0}'
        ConnectTitle   = 'Sin conexión con Active Directory'
        ConnectBody    = "No se pudo leer su cuenta de dominio.`n`nCompruebe:`n- ¿Está el PC conectado a la red de la empresa o a la VPN?`n- ¿Ha iniciado sesión con una cuenta de dominio?`n`nDetalles técnicos: {0}"
    }
}

# ============================================================================
# LOGIK (ohne Oberfläche) / LOGIC (no UI)
# ============================================================================

# Reihenfolge: Parameter, Region, Formatkultur, Anzeigesprache, Englisch.
# Die Region zuerst, damit auf englischen Citrix-Servern mit deutscher Region Deutsch erscheint.
# Order: parameter, region, format culture, UI language, English. Region comes first so
# that English Citrix servers with a German region show German.
function Resolve-Language {
    param([string]$Requested, [string]$Region, [string]$Culture, [string]$UICulture, [string[]]$Available)

    $byRegion = @{ DE = 'de'; AT = 'de'; LI = 'de'; FR = 'fr'; IT = 'it'; ES = 'es' }
    $candidates = @($Requested, $(if ($Region) { $byRegion[$Region] }), $Culture, $UICulture)
    foreach ($candidate in $candidates) {
        if (-not $candidate) { continue }
        $code = $candidate.Split('-')[0].ToLowerInvariant()
        if ($Available -contains $code) { return $code }
    }
    return 'en'
}

# AD-Regel: Anmeldename und Teile des Anzeigenamens (ab 3 Zeichen) sind im Kennwort verboten.
# AD rule: the logon name and parts of the display name (3+ characters) are forbidden.
function Test-ContainsName {
    param([string]$Password, [string]$SamAccountName, [string]$DisplayName)

    $parts = @($SamAccountName) + @($DisplayName -split '[\s,.\-_#]+')
    foreach ($part in $parts) {
        if ($part.Length -ge 3 -and $Password.IndexOf($part, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true }
    }
    return $false
}

function Test-CharacterGroups {
    param([string]$Password)

    $upper = $false; $lower = $false; $digit = $false; $special = $false
    foreach ($c in $Password.ToCharArray()) {
        if     ([char]::IsUpper($c))         { $upper = $true }
        elseif ([char]::IsLower($c))         { $lower = $true }
        elseif ([char]::IsDigit($c))         { $digit = $true }
        elseif (-not [char]::IsLetter($c))   { $special = $true }
    }
    return ($upper -and $lower -and $digit -and $special)
}

# Kennwörter immer mit -ceq/-cne vergleichen: -eq ignoriert Groß-/Kleinschreibung!
# Always compare passwords with -ceq/-cne: -eq ignores case!
function Get-RuleResults {
    param([string]$Old, [string]$New, [string]$Confirm, [int]$MinLength, [string]$SamAccountName, [string]$DisplayName)

    $hasNew = $New.Length -gt 0
    return [ordered]@{
        RuleLength    = $New.Length -ge $MinLength
        RuleGroups    = Test-CharacterGroups -Password $New
        RuleName      = $hasNew -and -not (Test-ContainsName -Password $New -SamAccountName $SamAccountName -DisplayName $DisplayName)
        RuleDifferent = $hasNew -and ($New -cne $Old)
        RuleMatch     = $hasNew -and ($New -ceq $Confirm)
    }
}

# Ordnet eine Ausnahme einem Text zu. / Maps an exception to a message.
function Get-FailureInfo {
    param([Exception]$Exception)

    $byCode = @{
        86   = 'FailWrongOld'; 1323 = 'FailWrongOld'; 1326 = 'FailWrongOld'
        1324 = 'FailPolicy';   1325 = 'FailPolicy';   2245 = 'FailPolicy'; 8239 = 'FailPolicy'; 8245 = 'FailPolicy'
        5    = 'FailDenied'
        1331 = 'FailDisabled'; 1793 = 'FailDisabled'
        1909 = 'FailLocked'
        53   = 'FailServer';   1311 = 'FailServer';   1351 = 'FailServer'; 1355 = 'FailServer'; 1722 = 'FailServer'; 8250 = 'FailServer'
    }
    $innermost = $Exception
    for ($e = $Exception; $e; $e = $e.InnerException) {
        $innermost = $e
        # HRESULT 0x8007xxxx enthält einen Win32-Fehlercode / wraps a Win32 error code
        $hex = '{0:X8}' -f $e.HResult
        if ($hex.StartsWith('8007')) {
            $win32 = [Convert]::ToInt32($hex.Substring(4), 16)
            if ($byCode.ContainsKey($win32)) {
                return @{ Key = $byCode[$win32]; Code = "0x$hex"; Message = $e.Message }
            }
        }
        if ($e.GetType().Name -eq 'PrincipalServerDownException') {
            return @{ Key = 'FailServer'; Code = "0x$hex"; Message = $e.Message }
        }
    }
    return @{ Key = 'FailUnknown'; Code = ('0x{0:X8}' -f $innermost.HResult); Message = $innermost.Message }
}

# Ein Verzeichnisobjekt lesen; fehlende Attribute fehlen auch im Ergebnis.
# Read one directory object; missing attributes are missing in the result.
function Read-DirectoryObject {
    param([string]$Server, [string]$DistinguishedName, [string[]]$Attributes)

    $entry = $null; $searcher = $null
    $values = @{}
    try {
        $entry = New-Object System.DirectoryServices.DirectoryEntry("LDAP://$Server/$($DistinguishedName.Replace('/', '\/'))")
        $searcher = New-Object System.DirectoryServices.DirectorySearcher($entry)
        $searcher.Filter = '(objectClass=*)'
        $searcher.SearchScope = [System.DirectoryServices.SearchScope]::Base
        $searcher.ClientTimeout = [TimeSpan]::FromSeconds(10)
        $searcher.PropertiesToLoad.AddRange($Attributes)
        $result = $searcher.FindOne()
        if ($result) {
            foreach ($name in $Attributes) {
                $property = $result.Properties[$name.ToLowerInvariant()]
                if ($property.Count -gt 0) { $values[$name] = $property[0] }
            }
        }
    } catch {
        # Nur Zusatzinformationen: ohne sie arbeitet das Tool mit seinen Standardwerten weiter.
        # Extra information only: without it the tool carries on with its defaults.
        $values = @{}
    } finally {
        if ($searcher) { $searcher.Dispose() }
        if ($entry) { $entry.Dispose() }
    }
    return $values
}

function Get-AccountInfo {
    $user = [System.DirectoryServices.AccountManagement.UserPrincipal]::Current
    if (-not $user -or $user.ContextType -ne [System.DirectoryServices.AccountManagement.ContextType]::Domain) {
        throw "$([Environment]::UserDomainName)\$([Environment]::UserName) is not a domain account."
    }

    $info = @{
        User = $user; SamAccountName = $user.SamAccountName; DisplayName = $user.DisplayName
        LastSet = $null; Expires = $null; NeverExpires = $false; CannotChange = $false
        MinLength = $MinimumLength; HistoryLength = 0; MinAge = [TimeSpan]::Zero
    }
    # LastPasswordSet ist UTC / is UTC
    if ($user.LastPasswordSet) { $info.LastSet = ([DateTime]$user.LastPasswordSet).ToLocalTime() }
    try { $info.CannotChange = [bool]$user.UserCannotChangePassword } catch { $info.CannotChange = $false }

    $server = $user.Context.ConnectedServer
    $dn = $user.DistinguishedName
    $account = Read-DirectoryObject $server $dn @('msDS-UserPasswordExpiryTimeComputed', 'msDS-ResultantPSO')

    $expiry = $account['msDS-UserPasswordExpiryTimeComputed']
    if ($null -ne $expiry) {
        if ($expiry -eq [Int64]::MaxValue) { $info.NeverExpires = $true }
        elseif ($expiry -gt 0) { $info.Expires = [DateTime]::FromFileTime($expiry) }
    }

    # Eine Fine-Grained Password Policy ersetzt die Domänenrichtlinie vollständig.
    # A fine-grained password policy fully replaces the domain policy.
    if ($account['msDS-ResultantPSO']) {
        $policy = Read-DirectoryObject $server $account['msDS-ResultantPSO'] @('msDS-MinimumPasswordLength', 'msDS-PasswordHistoryLength', 'msDS-MinimumPasswordAge')
        $length = $policy['msDS-MinimumPasswordLength']; $history = $policy['msDS-PasswordHistoryLength']; $minAge = $policy['msDS-MinimumPasswordAge']
    } else {
        $domainDn = $dn.Substring($dn.IndexOf(',DC=', [StringComparison]::OrdinalIgnoreCase) + 1)
        $policy = Read-DirectoryObject $server $domainDn @('minPwdLength', 'pwdHistoryLength', 'minPwdAge')
        $length = $policy['minPwdLength']; $history = $policy['pwdHistoryLength']; $minAge = $policy['minPwdAge']
    }
    if ($length)  { $info.MinLength = [Math]::Max($MinimumLength, [int]$length) }
    if ($history) { $info.HistoryLength = [int]$history }
    # AD speichert Zeitspannen negativ / AD stores durations as negative values
    if ($minAge -and $minAge -ne [Int64]::MinValue) { $info.MinAge = [TimeSpan]::FromTicks([Math]::Abs([Int64]$minAge)) }
    return $info
}

function Get-DemoAccountInfo {
    return @{
        User = $null; SamAccountName = 'm.muster'; DisplayName = 'Max Muster'
        LastSet = (Get-Date).AddDays(-81); Expires = (Get-Date).AddDays(9.5); NeverExpires = $false; CannotChange = $false
        MinLength = $MinimumLength; HistoryLength = 24; MinAge = [TimeSpan]::FromDays(1)
    }
}

# ============================================================================
# START
# ============================================================================
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
if (-not $Demo) {
    Add-Type -AssemblyName System.DirectoryServices
    Add-Type -AssemblyName System.DirectoryServices.AccountManagement
}

# Scharfe Darstellung bei Skalierung über 100 % / crisp rendering above 100 % scaling
try {
    Add-Type -Namespace PwChanger -Name Native -MemberDefinition '[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
    [void][PwChanger.Native]::SetProcessDPIAware()
} catch {
    Write-Verbose "DPI awareness not available: $_"
}
[System.Windows.Forms.Application]::EnableVisualStyles()

$currentCulture = [System.Globalization.CultureInfo]::CurrentCulture
$region = try { [System.Globalization.RegionInfo]::CurrentRegion.TwoLetterISORegionName } catch { '' }

$state = @{
    Lang   = Resolve-Language -Requested $Language -Region $region -Culture $currentCulture.Name `
                 -UICulture ([System.Globalization.CultureInfo]::CurrentUICulture.Name) -Available @($LanguageNames.Keys)
    Info   = $null
    Banner = $null
    Strict = $false   # nach einem Versuch auch leere Regeln rot zeigen / show unmet rules in red after an attempt
}

try {
    $state.Info = if ($Demo) { Get-DemoAccountInfo } else { Get-AccountInfo }
} catch {
    $t = $Strings[$state.Lang]
    $reason = $_.Exception.GetBaseException().Message
    # [void]: sonst zeigt die ps2exe-EXE den Rückgabewert "OK" als zweites Fenster an.
    # [void]: otherwise the ps2exe EXE shows the return value "OK" in a second window.
    [void][System.Windows.Forms.MessageBox]::Show(($t.ConnectBody -f $reason), $t.ConnectTitle, 'OK', 'Error')
    exit 1
}

# ============================================================================
# OBERFLÄCHE / USER INTERFACE
# ============================================================================
function New-Color { param([string]$Hex) return [System.Drawing.ColorTranslator]::FromHtml($Hex) }

$Colors = @{
    Accent = New-Color '#1F4E79'; AccentHover = New-Color '#2A659B'; HeaderSub = New-Color '#D6E4F0'
    Text   = New-Color '#1F2933'; Muted = New-Color '#5B6770'; Card = New-Color '#F3F6F9'; Border = New-Color '#C5CED6'
    Ok     = New-Color '#1B6E3C'; Bad = New-Color '#B3261E'; Warn = New-Color '#8A5300'
}
$BannerStyles = @{
    Info  = @{ Back = New-Color '#E3EEF8'; Fore = $Colors.Accent; Icon = 'i' }
    Ok    = @{ Back = New-Color '#E1F3E8'; Fore = $Colors.Ok;     Icon = [string][char]0x2713 }
    Warn  = @{ Back = New-Color '#FFF1D6'; Fore = $Colors.Warn;   Icon = '!' }
    Error = @{ Back = New-Color '#FBE4E2'; Fore = $Colors.Bad;    Icon = [string][char]0x2717 }
}

function New-Font {
    param([single]$Size, [string]$Style = 'Regular', [string]$Family = 'Segoe UI')
    return New-Object System.Drawing.Font($Family, $Size, [System.Drawing.FontStyle]$Style)
}

function New-Label {
    param($Parent, [int]$X, [int]$Y, [int]$Width, [int]$Height, $Font, $Color, [string]$Align = 'TopLeft')
    $label = New-Object System.Windows.Forms.Label
    $label.SetBounds($X, $Y, $Width, $Height)
    if ($Font) { $label.Font = $Font }
    if ($Color) { $label.ForeColor = $Color }
    $label.TextAlign = $Align
    $label.UseMnemonic = $false
    $Parent.Controls.Add($label)
    return $label
}

function New-PasswordBox {
    param($Parent, [int]$X, [int]$Y, [int]$Width)
    $box = New-Object System.Windows.Forms.TextBox
    $box.SetBounds($X, $Y, $Width, 27)
    $box.Font = New-Font 11
    $box.BorderStyle = 'FixedSingle'
    $box.UseSystemPasswordChar = $true
    $box.MaxLength = 0   # kein Limit, sonst würde Eingefügtes unbemerkt gekürzt / no limit, pasted text must not be cut silently
    $Parent.Controls.Add($box)
    return $box
}

$form = New-Object System.Windows.Forms.Form
$form.SuspendLayout()
$form.AutoScaleDimensions = New-Object System.Drawing.SizeF(96, 96)
$form.AutoScaleMode = 'Dpi'
$form.ClientSize = New-Object System.Drawing.Size(680, 476)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.MinimizeBox = $true
$form.KeyPreview = $true
$form.BackColor = [System.Drawing.Color]::White
$form.ForeColor = $Colors.Text
$form.Font = New-Font 9

# --- Kontodaten und Felder / account data and fields ---
$lblAge    = New-Label $form 24 90 632 20 $null $Colors.Muted
$lblExpiry = New-Label $form 24 110 632 20 (New-Font 9 'Bold') $Colors.Muted

$lblOld     = New-Label $form 24 146 300 18 (New-Font 9 'Bold')
$txtOld     = New-PasswordBox $form 24 166 300
$lblNew     = New-Label $form 24 204 300 18 (New-Font 9 'Bold')
$txtNew     = New-PasswordBox $form 24 224 300
$lblConfirm = New-Label $form 24 262 300 18 (New-Font 9 'Bold')
$txtConfirm = New-PasswordBox $form 24 282 300

$chkShow = New-Object System.Windows.Forms.CheckBox
$chkShow.SetBounds(24, 316, 300, 22)
$form.Controls.Add($chkShow)
$lblCaps = New-Label $form 24 339 300 18 (New-Font 9 'Bold') $Colors.Warn

# --- Anforderungen / requirements ---
$pnlRules = New-Object System.Windows.Forms.Panel
$pnlRules.SetBounds(348, 146, 308, 211)
$pnlRules.BackColor = $Colors.Card
$form.Controls.Add($pnlRules)
$lblRulesTitle = New-Label $pnlRules 12 8 288 18 (New-Font 9 'Bold')

$ruleRows = [ordered]@{}
$rowTop = 32
foreach ($rule in 'RuleLength', 'RuleGroups', 'RuleName', 'RuleDifferent', 'RuleMatch') {
    $rowHeight = if ($rule -in 'RuleGroups', 'RuleName') { 34 } else { 20 }
    $ruleRows[$rule] = @{
        Icon = New-Label $pnlRules 10 $rowTop 20 18 (New-Font 9 'Regular' 'Segoe UI Symbol')
        Text = New-Label $pnlRules 32 $rowTop 270 $rowHeight
    }
    $rowTop += $rowHeight + 2
}
$lblHistory = New-Label $pnlRules 12 174 290 34 (New-Font 8.25) $Colors.Muted

# --- Meldungsleiste / message banner ---
$pnlBanner = New-Object System.Windows.Forms.Panel
$pnlBanner.SetBounds(24, 368, 632, 50)
$pnlBanner.Visible = $false
$form.Controls.Add($pnlBanner)
$lblBannerIcon = New-Label $pnlBanner 6 0 32 50 (New-Font 14 'Bold' 'Segoe UI Symbol') $null 'MiddleCenter'
$lblBannerText = New-Label $pnlBanner 42 0 584 50 $null $null 'MiddleLeft'

# --- Schaltflächen / buttons ---
$btnChange = New-Object System.Windows.Forms.Button
$btnChange.SetBounds(336, 430, 190, 32)
$btnChange.FlatStyle = 'Flat'
$btnChange.FlatAppearance.BorderSize = 0
$btnChange.FlatAppearance.MouseOverBackColor = $Colors.AccentHover
$btnChange.BackColor = $Colors.Accent
$btnChange.ForeColor = [System.Drawing.Color]::White
$btnChange.Font = New-Font 9 'Bold'
$form.Controls.Add($btnChange)

$btnClose = New-Object System.Windows.Forms.Button
$btnClose.SetBounds(536, 430, 120, 32)
$btnClose.FlatStyle = 'Flat'
$btnClose.FlatAppearance.BorderColor = $Colors.Border
$btnClose.BackColor = [System.Drawing.Color]::White
$btnClose.DialogResult = 'Cancel'
$form.Controls.Add($btnClose)

$form.AcceptButton = $btnChange
$form.CancelButton = $btnClose

# --- Kopfzeile, zuletzt hinzugefügt = letzte in der Tab-Reihenfolge / header, added last = last tab stop ---
$pnlHeader = New-Object System.Windows.Forms.Panel
$pnlHeader.SetBounds(0, 0, 680, 76)
$pnlHeader.BackColor = $Colors.Accent
$form.Controls.Add($pnlHeader)
$lblTitle = New-Label $pnlHeader 22 11 480 32 (New-Font 15 'Bold') ([System.Drawing.Color]::White)
$lblUser  = New-Label $pnlHeader 24 45 480 20 $null $Colors.HeaderSub
$lblLang  = New-Label $pnlHeader 536 11 120 18 (New-Font 8.25) $Colors.HeaderSub
$cmbLang = New-Object System.Windows.Forms.ComboBox
$cmbLang.DropDownStyle = 'DropDownList'
$cmbLang.SetBounds(536, 32, 120, 24)
foreach ($name in $LanguageNames.Values) { [void]$cmbLang.Items.Add($name) }
$pnlHeader.Controls.Add($cmbLang)

# ============================================================================
# ANZEIGE AKTUALISIEREN / UPDATE THE VIEW
# ============================================================================
function Format-LocalDate {
    param([DateTime]$Date, [string]$Format = 'd')
    $culture = [System.Globalization.CultureInfo]::CurrentCulture
    if ($culture.TwoLetterISOLanguageName -ne $state.Lang) {
        $culture = [System.Globalization.CultureInfo]::GetCultureInfo($LanguageCultures[$state.Lang])
    }
    return $Date.ToString($Format, $culture)
}

function Show-Banner {
    param([string]$Kind, [string]$Key, [string]$Argument, [string]$Code)
    $state.Banner = @{ Kind = $Kind; Key = $Key; Argument = $Argument; Code = $Code }
    $style = $BannerStyles[$Kind]
    $text = $Strings[$state.Lang][$Key] -f $Argument
    if ($Code) { $text += " [$Code]" }
    $pnlBanner.BackColor = $style.Back
    $lblBannerIcon.ForeColor = $style.Fore
    $lblBannerIcon.Text = $style.Icon
    $lblBannerText.ForeColor = $style.Fore
    $lblBannerText.Text = $text
    $pnlBanner.Visible = $true
    $pnlBanner.Refresh()
}

function Hide-Banner {
    $state.Banner = $null
    $pnlBanner.Visible = $false
}

function Get-CurrentRuleResults {
    return Get-RuleResults -Old $txtOld.Text -New $txtNew.Text -Confirm $txtConfirm.Text -MinLength $state.Info.MinLength `
        -SamAccountName $state.Info.SamAccountName -DisplayName $state.Info.DisplayName
}

function Update-Rules {
    $results = Get-CurrentRuleResults
    foreach ($rule in $results.Keys) {
        $row = $ruleRows[$rule]
        # Erst werten, wenn etwas eingegeben wurde / only judge once something was typed
        $started = $txtNew.Text.Length -gt 0
        if ($rule -eq 'RuleMatch') { $started = $txtConfirm.Text.Length -gt 0 }
        if ($rule -eq 'RuleDifferent') { $started = $started -and $txtOld.Text.Length -gt 0 }

        if ($started -and $results[$rule])                        { $icon = 0x2713; $color = $Colors.Ok }
        elseif ($state.Strict -or ($started -and -not $results[$rule])) { $icon = 0x2717; $color = $Colors.Bad }
        else                                                      { $icon = 0x25CB; $color = $Colors.Muted }
        $row.Icon.Text = [string][char]$icon
        $row.Icon.ForeColor = $color
        $row.Text.ForeColor = $color
    }
}

function Update-AccountTexts {
    $t = $Strings[$state.Lang]
    $info = $state.Info
    $now = Get-Date

    if (-not $info.LastSet) {
        $lblAge.Text = $t.AgeUnknown
    } else {
        $days = [Math]::Max(0, ($now.Date - $info.LastSet.Date).Days)
        $lblAge.Text = if ($days -eq 0) { $t.AgeToday } else { $t.AgeKnown -f (Format-LocalDate $info.LastSet), $days }
    }

    $lblExpiry.ForeColor = $Colors.Muted
    if ($info.NeverExpires) {
        $lblExpiry.Text = $t.ExpiresNever
    } elseif ($info.Expires) {
        $left = $info.Expires - $now
        $daysLeft = [Math]::Floor($left.TotalDays)
        if ($left.TotalDays -le 0)   { $lblExpiry.Text = $t.Expired }
        elseif ($left.TotalDays -lt 1) { $lblExpiry.Text = $t.ExpiresToday }
        else { $lblExpiry.Text = $t.ExpiresOn -f (Format-LocalDate $info.Expires), $daysLeft }
        if ($left.TotalDays -lt 1) { $lblExpiry.ForeColor = $Colors.Bad }
        elseif ($daysLeft -le $ExpiryWarningDays) { $lblExpiry.ForeColor = $Colors.Warn }
    } else {
        $lblExpiry.Text = ''
    }
}

function Update-Language {
    $t = $Strings[$state.Lang]
    $form.Text = if ($Demo) { "$($t.FormTitle) - DEMO" } else { "$($t.FormTitle) - Active Directory" }
    $lblTitle.Text = $t.FormTitle
    $lblUser.Text = if ($Demo) { "DEMO\$($state.Info.SamAccountName)" } else { "$([Environment]::UserDomainName)\$($state.Info.SamAccountName)" }
    $lblLang.Text = $t.LanguageLabel
    $lblOld.Text = $t.OldPwLabel
    $lblNew.Text = $t.NewPwLabel
    $lblConfirm.Text = $t.ConfirmPwLabel
    $txtOld.AccessibleName = $t.OldPwLabel
    $txtNew.AccessibleName = $t.NewPwLabel
    $txtConfirm.AccessibleName = $t.ConfirmPwLabel
    $cmbLang.AccessibleName = $t.LanguageLabel
    $chkShow.Text = $t.ShowInput
    $lblRulesTitle.Text = $t.RulesTitle
    foreach ($rule in $ruleRows.Keys) { $ruleRows[$rule].Text.Text = $t[$rule] -f $state.Info.MinLength }
    $lblHistory.Text = if ($state.Info.HistoryLength -gt 0) { $t.HistoryNote -f $state.Info.HistoryLength } else { '' }
    $btnChange.Text = $t.ChangeButton
    $btnClose.Text = $t.CloseButton
    Update-AccountTexts
    Update-CapsLock
    Update-Rules
    if ($state.Banner) { Show-Banner $state.Banner.Kind $state.Banner.Key $state.Banner.Argument $state.Banner.Code }
}

function Update-CapsLock {
    $on = [System.Windows.Forms.Control]::IsKeyLocked([System.Windows.Forms.Keys]::CapsLock)
    $lblCaps.Text = if ($on) { $Strings[$state.Lang].CapsLock } else { '' }
}

# Hinweise, die schon vor dem ersten Versuch feststehen / notices known before the first attempt
function Show-StartNotice {
    $info = $state.Info
    if ($info.CannotChange) {
        Show-Banner 'Warn' 'CannotChange'
    } elseif ($info.LastSet -and ($info.LastSet + $info.MinAge) -gt (Get-Date)) {
        Show-Banner 'Warn' 'TooEarly' (Format-LocalDate ($info.LastSet + $info.MinAge) 'g')
    }
}

function Invoke-PasswordChange {
    if (-not $txtOld.Text -or -not $txtNew.Text -or -not $txtConfirm.Text) {
        Show-Banner 'Error' 'FillAll'
        $empty = @($txtOld, $txtNew, $txtConfirm) | Where-Object { -not $_.Text } | Select-Object -First 1
        [void]$empty.Focus()
        return
    }
    if ((Get-CurrentRuleResults).Values -contains $false) {
        $state.Strict = $true
        Update-Rules
        Show-Banner 'Error' 'RulesNotMet'
        [void]$txtNew.Focus()
        return
    }

    $failure = $null
    $btnChange.Enabled = $false
    $form.UseWaitCursor = $true
    Show-Banner 'Info' 'Working'
    try {
        if ($Demo) {
            Start-Sleep -Milliseconds 600
            if ($txtOld.Text -ceq 'wrong') { throw (New-Object System.Runtime.InteropServices.COMException('Demo', 0x80070056)) }
        } else {
            $state.Info.User.ChangePassword($txtOld.Text, $txtNew.Text)
        }
    } catch {
        $failure = Get-FailureInfo $_.Exception
    } finally {
        $form.UseWaitCursor = $false
        # Wartende Klicks verwerfen, solange die Schaltfläche gesperrt ist: jeder Fehlversuch zählt.
        # Discard queued clicks while the button is disabled: every failed attempt counts.
        [System.Windows.Forms.Application]::DoEvents()
        $btnChange.Enabled = $true
    }

    $t = $Strings[$state.Lang]
    if ($failure) {
        Show-Banner 'Error' $failure.Key $failure.Message $failure.Code
        [void][System.Windows.Forms.MessageBox]::Show($form, $lblBannerText.Text, $t.FailedTitle, 'OK', 'Error')
        if ($failure.Key -eq 'FailWrongOld') { $txtOld.SelectAll(); [void]$txtOld.Focus() }
        return
    }

    $state.Strict = $false
    $txtOld.Clear(); $txtNew.Clear(); $txtConfirm.Clear()
    # Das Kennwort ist hier bereits geändert: Fehler beim Neueinlesen dürfen nicht als Fehlschlag erscheinen.
    # The password is already changed here: errors while re-reading must not look like a failure.
    $state.Info.LastSet = Get-Date
    $state.Info.Expires = $null
    if (-not $Demo) {
        try { $state.Info = Get-AccountInfo } catch { Write-Verbose "Re-reading the account failed: $_" }
    }
    Update-AccountTexts
    Update-Rules
    Show-Banner 'Ok' 'Success'
    [void][System.Windows.Forms.MessageBox]::Show($form, "$($t.Success)`n`n$($t.SuccessHint)", $t.SuccessTitle, 'OK', 'Information')
    [void]$btnClose.Focus()
}

# ============================================================================
# EREIGNISSE / EVENTS
# ============================================================================
$onPasswordChanged = {
    if ($state.Banner -and $state.Banner.Kind -ne 'Warn') { Hide-Banner }
    Update-Rules
}
$txtOld.Add_TextChanged($onPasswordChanged)
$txtNew.Add_TextChanged($onPasswordChanged)
$txtConfirm.Add_TextChanged($onPasswordChanged)

$chkShow.Add_CheckedChanged({
    foreach ($box in $txtOld, $txtNew, $txtConfirm) { $box.UseSystemPasswordChar = -not $chkShow.Checked }
})
$cmbLang.Add_SelectedIndexChanged({
    $state.Lang = @($LanguageNames.Keys)[$cmbLang.SelectedIndex]
    Update-Language
})
$btnChange.Add_Click({ Invoke-PasswordChange })
$form.Add_KeyUp({ Update-CapsLock })
$form.Add_Activated({ Update-CapsLock })
$form.Add_Shown({ $form.Activate(); [void]$txtOld.Focus() })

$form.ResumeLayout($false)
$form.PerformAutoScale()
$cmbLang.SelectedIndex = @($LanguageNames.Keys).IndexOf($state.Lang)   # löst Update-Language aus / triggers Update-Language
Show-StartNotice

[void]$form.ShowDialog()
$form.Dispose()
