# Aufruf / run:  Invoke-Pester ./tests
# Testet die Logik ohne Windows, Domäne oder Oberfläche. / Tests the logic without Windows, domain or UI.
BeforeAll {
    $path = Join-Path $PSScriptRoot '../Password-Changer.ps1'
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$null)
    $wanted = 'Resolve-Language', 'Test-ContainsName', 'Test-CharacterGroups', 'Get-RuleResults', 'Get-FailureInfo'
    $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -in $wanted }, $false) |
        ForEach-Object { . ([scriptblock]::Create($_.Extent.Text)) }
    $ast.FindAll({ $args[0] -is [System.Management.Automation.Language.AssignmentStatementAst] -and $args[0].Left.Extent.Text -in '$Strings', '$LanguageNames', '$LanguageCultures' }, $false) |
        ForEach-Object { . ([scriptblock]::Create($_.Extent.Text)) }
    $source = [IO.File]::ReadAllText($path)

    function Get-Rules($Old, $New, $Confirm, $Min = 10) {
        Get-RuleResults -Old $Old -New $New -Confirm $Confirm -MinLength $Min -SamAccountName 'm.muster' -DisplayName 'Max Muster'
    }
}

Describe 'Datei / file' {
    It 'hat ein UTF-8-BOM (Windows PowerShell 5.1)' {
        $bytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot '../Password-Changer.ps1'))
        $bytes[0..2] | Should -Be 0xEF, 0xBB, 0xBF
    }
}

Describe 'Regeln / rules' {
    It 'akzeptiert ein gültiges Kennwort' { (Get-Rules 'Alt-Wort-11' 'Neu-Wort-22' 'Neu-Wort-22').Values | Should -Not -Contain $false }
    It 'erkennt Bestätigung mit anderer Groß-/Kleinschreibung' { (Get-Rules 'Alt-Wort-11' 'Neu-Wort-22' 'neu-Wort-22').RuleMatch | Should -BeFalse }
    It 'erlaubt eine Änderung nur der Groß-/Kleinschreibung' { (Get-Rules 'neu-Wort-22' 'Neu-Wort-22' 'Neu-Wort-22').RuleDifferent | Should -BeTrue }
    It 'lehnt das alte Kennwort ab' { (Get-Rules 'Neu-Wort-22' 'Neu-Wort-22' 'Neu-Wort-22').RuleDifferent | Should -BeFalse }
    It 'zählt Umlaute als Buchstaben' {
        Test-CharacterGroups 'Ä-wort-2' | Should -BeTrue
        Test-CharacterGroups 'Äwort2wort' | Should -BeFalse
    }
    It 'beachtet die Mindestlänge' { (Get-Rules 'x' 'Neu-Wort-22' 'Neu-Wort-22' 14).RuleLength | Should -BeFalse }
    It 'findet Teile des Namens' {
        (Get-Rules 'x' 'xxMUSTER-22' 'xxMUSTER-22').RuleName | Should -BeFalse
        Test-ContainsName 'Li-Kennwort-1' 'ab' 'Li Wu' | Should -BeFalse
    }
    It 'wertet leere Eingaben als nicht erfüllt' { (Get-Rules '' '' '').Values | Should -Not -Contain $true }
}

Describe 'Sprache / language' {
    It '<Requested>|<Region>|<Culture>|<UI> -> <Expected>' -ForEach @(
        @{ Requested = '';      Region = 'DE'; Culture = 'en-DE'; UI = 'en-US'; Expected = 'de' }
        @{ Requested = '';      Region = 'AT'; Culture = 'de-AT'; UI = 'de-DE'; Expected = 'de' }
        @{ Requested = '';      Region = 'CH'; Culture = 'fr-CH'; UI = 'de-DE'; Expected = 'fr' }
        @{ Requested = '';      Region = 'US'; Culture = 'en-US'; UI = 'en-US'; Expected = 'en' }
        @{ Requested = '';      Region = 'JP'; Culture = 'ja-JP'; UI = 'ja-JP'; Expected = 'en' }
        @{ Requested = 'it';    Region = 'DE'; Culture = 'de-DE'; UI = 'de-DE'; Expected = 'it' }
        @{ Requested = 'xx';    Region = 'DE'; Culture = 'de-DE'; UI = 'de-DE'; Expected = 'de' }
        @{ Requested = '';      Region = '';   Culture = '';      UI = '';      Expected = 'en' }
    ) {
        Resolve-Language $Requested $Region $Culture $UI @('de', 'en', 'fr', 'it', 'es') | Should -Be $Expected
    }
    It 'hat in jeder Sprache dieselben Schlüssel und Platzhalter' {
        foreach ($lang in $LanguageNames.Keys) {
            $LanguageCultures.Keys | Should -Contain $lang
            ($Strings[$lang].Keys | Sort-Object) | Should -Be ($Strings.de.Keys | Sort-Object)
            foreach ($key in $Strings.de.Keys) {
                $expected = [regex]::Matches($Strings.de[$key], '\{\d\}').Value | Sort-Object
                $actual = [regex]::Matches($Strings[$lang][$key], '\{\d\}').Value | Sort-Object
                "$actual" | Should -Be "$expected" -Because "$lang/$key"
            }
        }
    }
    It 'hat keine unbenutzten Texte' {
        foreach ($key in $Strings.de.Keys) {
            [regex]::Matches($source, "\b$key\b").Count | Should -BeGreaterThan $LanguageNames.Count -Because $key
        }
    }
}

Describe 'Fehlermeldungen / failures' {
    It '0x<Hex> -> <Key>' -ForEach @(
        @{ Hex = '80070056'; Key = 'FailWrongOld' }
        @{ Hex = '800708C5'; Key = 'FailPolicy' }
        @{ Hex = '8007202F'; Key = 'FailPolicy' }
        @{ Hex = '80070005'; Key = 'FailDenied' }
        @{ Hex = '80070775'; Key = 'FailLocked' }
        @{ Hex = '80070533'; Key = 'FailDisabled' }
        @{ Hex = '8007203A'; Key = 'FailServer' }
        @{ Hex = '80004005'; Key = 'FailUnknown' }
    ) {
        $com = [System.Runtime.InteropServices.COMException]::new('com', [Convert]::ToInt32($Hex, 16))
        $wrapped = [Exception]::new('outer', [InvalidOperationException]::new('middle', $com))
        $result = Get-FailureInfo $wrapped
        $result.Key | Should -Be $Key
        $result.Code | Should -Be "0x$Hex"
        $result.Message | Should -Be 'com'
    }
}
