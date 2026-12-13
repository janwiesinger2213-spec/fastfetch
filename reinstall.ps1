# Windows Recovery guide. Opens Settings only, never deletes files or starts a reset.
& {
    $ErrorActionPreference = 'Stop'
    if ($env:SystemDrive -ne 'C:' -or !(Get-Partition -DriveLetter C).IsBoot) {
        throw 'C: is not the current Windows volume. Stop and check your drives.'
    }
    $de = [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'de'
    if ($de) {
        Write-Warning 'Vorher alle wichtigen Daten von C: und den BitLocker-Wiederherstellungsschluessel sichern.'
        Write-Host 'PC zuruecksetzen > Alles entfernen > Lokale Neuinstallation'
        Write-Host 'Einstellungen aendern: Dateien von allen Laufwerken loeschen? NEIN.' -ForegroundColor Yellow
        Write-Host 'Nur das Windows-Laufwerk C: auswaehlen. Falls auch W: betroffen ist oder die Auswahl unklar ist, abbrechen.'
        Write-Host 'Windows wird neu installiert. Dateien, Apps, Konten und Einstellungen auf C: gehen verloren.'
    } else {
        Write-Warning 'Back up C: and save your BitLocker recovery key first.'
        Write-Host 'Reset PC > Remove everything > Local reinstall'
        Write-Host 'Change settings > Delete files from all drives? NO.' -ForegroundColor Yellow
        Write-Host 'Choose only the Windows drive C:. Cancel if W: is included or the scope is unclear.'
        Write-Host 'Windows will be reinstalled. Files, apps, accounts and settings on C: will be lost.'
    }
    Start-Process -FilePath 'ms-settings:recovery'
}
