# Prueba el ciclo completo SIN tocar la configuracion del equipo y sin permisos de administrador:
#  - el registro se desvia a HKCU\Software\GhostHardeningTest_<proceso>
#  - secedit, auditpol, sc, Defender, cortafuegos, servicios y usuarios son simulados (estado en un JSON)
# Lo que NO cubre: esas ordenes reales ni los permisos de la carpeta de copias. Eso va en maquina virtual.
#   powershell -ExecutionPolicy Bypass -File tests\motor.test.ps1
# Sin -Parte lanza todas las partes a la vez, cada una en su proceso y con su propia clave de registro.
param([string]$Parte)
$ErrorActionPreference = 'Stop'
$partes = 'basico/es', 'aula/es', 'estricto/es', 'estricto/en', 'fallos'
if (-not $Parte) {
    $procesos = foreach ($p in $partes) {
        $i = New-Object Diagnostics.ProcessStartInfo 'powershell.exe', "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Parte $p"
        $i.UseShellExecute = $false; $i.RedirectStandardOutput = $true
        $x = [Diagnostics.Process]::Start($i)
        [pscustomobject]@{ Parte = $p; Proceso = $x; Salida = $x.StandardOutput.ReadToEndAsync() }
    }
    $mal = 0
    foreach ($x in $procesos) { $x.Proceso.WaitForExit(); Write-Host $x.Salida.Result.TrimEnd(); if ($x.Proceso.ExitCode) { $mal++; Write-Host "FALLO la parte $($x.Parte)" } }
    if ($mal) { exit 1 }
    Write-Host "`nTodo correcto ($($partes.Count) partes)"; exit 0
}
$raiz = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('ghtest-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory $tmp)
$claveTest = "GhostHardeningTest_$PID"
$prueba = "HKCU:\Software\$claveTest"
$estado = Join-Path $tmp 'estado.json'; $copias = Join-Path $tmp 'copias'
$script:fallos = 0
function Comprobar([string]$que, [bool]$bien) { if ($bien) { Write-Host "ok    $que" } else { $script:fallos++; Write-Host "FALLO $que" -ForegroundColor Red } }

$simulados = @'
$FicheroEstado = '#ESTADO#'
function Leer { Get-Content -LiteralPath $FicheroEstado -Raw | ConvertFrom-Json }
function Guardar($s) { ConvertTo-Json $s -Depth 6 | Set-Content -LiteralPath $FicheroEstado }
function Poner($o, $n, $v) { $o | Add-Member -NotePropertyName $n -NotePropertyValue $v -Force }
function secedit.exe {
    $s = Leer; $global:LASTEXITCODE = 0; $i = [array]::IndexOf($args, '/cfg'); $f = $args[$i + 1]
    if ($args -contains '/export') {
        $l = @('[Unicode]', 'Unicode=yes', '[System Access]')
        foreach ($p in $s.sec.PSObject.Properties) { if ($s.sec.LockoutBadCount -eq 0 -and $p.Name -in 'ResetLockoutCount', 'LockoutDuration') { continue }; $l += "$($p.Name) = $($p.Value)" }
        $l + 'NewAdministratorName = "Administrador"' + '[Version]' | Set-Content -LiteralPath $f -Encoding Unicode
    } else {
        if ($env:GH_FALLO -eq 'secedit') { $global:LASTEXITCODE = 1; return 'fallo simulado' }
        foreach ($l in Get-Content -LiteralPath $f) { if ($l -match '^(\w+) = (-?\d+)$') { Poner $s.sec $Matches[1] ([int]$Matches[2]) } }
        Guardar $s
    }
}
function auditpol.exe {
    $s = Leer; $global:LASTEXITCODE = 0
    if ($args[0] -eq '/backup') {
        $f = $args[1].Substring(6); $l = @('Nombre de equipo,Destino de directiva,Subcategoria,GUID de subcategoria,Configuracion de inclusion,Configuracion de exclusion,Valor de configuracion')
        foreach ($p in $s.audit.PSObject.Properties) { $l += "PC,System,Algo,$($p.Name.ToLower()),Aciertos,,$($p.Value)" }
        $l + 'PC,,Option:CrashOnAuditFail,,Deshabilitado,,0' | Set-Content -LiteralPath $f
    } else {
        $g = $args[1].Substring(13); $v = 0; if ($args[2] -eq '/success:enable') { $v += 1 }; if ($args[3] -eq '/failure:enable') { $v += 2 }
        Poner $s.audit $g $v; Guardar $s
    }
}
function sc.exe { $global:LASTEXITCODE = 0; $n = @{ auto = 2; 'delayed-auto' = 2; demand = 3; disabled = 4 }[$args[3]]; Set-ValorRegistro "SYSTEM\CurrentControlSet\Services\$($args[1])" 'Start' $n 'DWord' }
function Get-Service { param($Name, $ErrorAction) [pscustomobject]@{ Name = $Name; Status = (Leer).servicio } }
function Set-Service { param($Name, $StartupType) Set-ValorRegistro "SYSTEM\CurrentControlSet\Services\$Name" 'Start' 4 'DWord' }
function Stop-Service { param($Name, [switch]$Force) $s = Leer; $s.servicio = 'Stopped'; Guardar $s }
function Start-Service { param($Name) $s = Leer; $s.servicio = 'Running'; Guardar $s }
function Get-NetFirewallProfile { param($Name) (Leer).fw.$Name }
function Set-NetFirewallProfile { param($Name, $Enabled, $DefaultInboundAction)
    if ($env:GH_FALLO -eq 'corte') { [Environment]::Exit(9) }
    $s = Leer; $s.fw.$Name.Enabled = "$Enabled"; $s.fw.$Name.DefaultInboundAction = "$DefaultInboundAction"; Guardar $s }
function Get-WindowsOptionalFeature { param([switch]$Online, $FeatureName) $v = (Leer).feature.$FeatureName; if ($v) { [pscustomobject]@{ State = $v } } }
function Disable-WindowsOptionalFeature { param([switch]$Online, $FeatureName, [switch]$NoRestart, $WarningAction) $s = Leer; $s.feature.$FeatureName = 'Disabled'; Guardar $s }
function Enable-WindowsOptionalFeature { param([switch]$Online, $FeatureName, [switch]$NoRestart, $WarningAction) $s = Leer; $s.feature.$FeatureName = 'Enabled'; Guardar $s }
function Get-LocalUser { [pscustomobject]@{ SID = [pscustomobject]@{ Value = 'S-1-5-21-1-2-3-501' }; Enabled = (Leer).guest } }
function Disable-LocalUser { $s = Leer; $s.guest = $false; Guardar $s }
function Enable-LocalUser { $s = Leer; $s.guest = $true; Guardar $s }
function Get-MpComputerStatus { [pscustomobject]@{ AntivirusEnabled = $true; AMRunningMode = 'Normal' } }
function Get-MpPreference { $s = Leer; $o = $s.mp; Poner $o 'AttackSurfaceReductionRules_Ids' @($s.asr.PSObject.Properties.Name); Poner $o 'AttackSurfaceReductionRules_Actions' @($s.asr.PSObject.Properties.Value); $o }
function Set-MpPreference { param($MAPSReporting, $SubmitSamplesConsent, $PUAProtection, $EnableNetworkProtection) $s = Leer; foreach ($k in $PSBoundParameters.Keys) { $s.mp.$k = $PSBoundParameters[$k] }; Guardar $s }
function Add-MpPreference { param($AttackSurfaceReductionRules_Ids, $AttackSurfaceReductionRules_Actions) $s = Leer; Poner $s.asr $AttackSurfaceReductionRules_Ids (@{ Disabled = 0; Enabled = 1; AuditMode = 2; NotConfigured = 5; Warn = 6 }[$AttackSurfaceReductionRules_Actions]); Guardar $s }
function Remove-MpPreference { param($AttackSurfaceReductionRules_Ids) $s = Leer; $s.asr.PSObject.Properties.Remove($AttackSurfaceReductionRules_Ids); Guardar $s }
function Test-CarpetaCopias { }
# El sistema tambien se simula: el resultado no depende del Windows donde se lance la prueba
function Get-CimInstance { param($ClassName)
    if ($ClassName -eq 'Win32_ComputerSystem') { return [pscustomobject]@{ PartOfDomain = $false } }
    $tipo = switch ($env:GH_SO) { 'server' { 3 } 'dc' { 2 } default { 1 } }
    [pscustomobject]@{ Caption = "Windows simulado $env:GH_SO"; BuildNumber = '26100'; ProductType = $tipo } }
function Initialize-CarpetaCopias { [void](New-Item -ItemType Directory -Path $CarpetaCopias -Force) }

# ---------------------------------------------------------------- Principal
'@

function Preparar([string]$perfil, [string]$idioma) {
    $f = Join-Path $tmp "$idioma-$perfil.ps1"
    $js = "const g=require('./generador.js');require('fs').writeFileSync(process.argv[1],g.generar(g.perfil('$perfil'),'$idioma').texto)"
    Push-Location $raiz; try { node -e $js $f } finally { Pop-Location }
    $t = [IO.File]::ReadAllText($f)
    $cambios = @(
        @("[Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', 'Registry64')", "[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\$claveTest', `$true)"),
        @("`$EsAdmin = ([Security", "`$EsAdmin = `$true; `$null = ([Security"),
        @("`$CarpetaCopias = Join-Path `$env:ProgramData 'GhostHardening'", "`$CarpetaCopias = '$copias'"),
        @('# ---------------------------------------------------------------- Principal', $simulados.Replace('#ESTADO#', $estado))
    )
    foreach ($c in $cambios) {
        # Si el motor cambia y un desvio no encaja, se para ANTES de ejecutar nada contra el equipo real
        if (($t.Length - $t.Replace($c[0], '').Length) -ne $c[0].Length) { throw "Desvio no aplicado: $($c[0])" }
        $t = $t.Replace($c[0], $c[1])
    }
    if ($t -match 'LocalMachine') { throw 'Queda una referencia a HKLM' }
    [IO.File]::WriteAllText($f, $t, (New-Object Text.UTF8Encoding $true)); $f
}
function Sembrar {
    if (Test-Path $prueba) { Remove-Item $prueba -Recurse -Force }
    if (Test-Path $copias) { Remove-Item $copias -Recurse -Force }
    $l = 'SYSTEM\CurrentControlSet\Control\Lsa'; $s = 'SYSTEM\CurrentControlSet\Services'
    foreach ($v in @(
            @($l, 'LimitBlankPasswordUse', 0, 'DWord'), @($l, 'RestrictAnonymous', '0', 'String'), @($l, 'Otro', 'no tocar', 'String'),
            @("$s\LanmanServer\Parameters", 'SMB1', 1, 'DWord'), @("$s\EventLog\Security", 'MaxSize', 1073741824, 'DWord'), @("$s\EventLog\System", 'MaxSize', 20971520, 'DWord'),
            @("$s\EventLog\Application", 'MaxSize', -65536, 'DWord'), @("$s\NetBT\Parameters\Interfaces\Tcpip_{a}", 'NetbiosOptions', 0, 'DWord'), @("$s\NetBT\Parameters\Interfaces\Tcpip_{b}", 'x', 1, 'DWord'),
            @("$s\RemoteRegistry", 'Start', 3, 'DWord'), @('SYSTEM\CurrentControlSet\Control\Terminal Server', 'fDenyTSConnections', 0, 'DWord'),
            @('SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp', 'MinEncryptionLevel', 4, 'DWord'),
            @('SOFTWARE\Policies\Microsoft\Windows\System', 'ShellSmartScreenLevel', 'Block', 'String'), @('SOFTWARE\Policies\Microsoft\Windows\Installer', 'AlwaysInstallElevated', 1, 'DWord'))) {
        $k = "$prueba\$($v[0])"; if (-not (Test-Path -LiteralPath $k)) { [void](New-Item $k -Force) }
        [void](New-ItemProperty -LiteralPath $k -Name $v[1] -Value $v[2] -PropertyType $v[3] -Force)
    }
    $a = @{}; foreach ($g in '15', '17', '1B', '3F', '35', '37', '2F', '2B') { $a["{0CCE92$g-69AE-11D9-BED3-505054503030}"] = 0 }
    $a['{0CCE9217-69AE-11D9-BED3-505054503030}'] = 1
    $fw = @{ Enabled = 'True'; DefaultInboundAction = 'NotConfigured' }
    @{ sec = @{ MinimumPasswordLength = 16; PasswordComplexity = 0; PasswordHistorySize = 0; LockoutBadCount = 0; ResetLockoutCount = 30; LockoutDuration = 30 }; audit = $a; servicio = 'Running'
        fw = @{ Domain = $fw; Private = $fw; Public = @{ Enabled = 'False'; DefaultInboundAction = 'Allow' } }; guest = $true
        feature = @{ 'SMB1Protocol' = 'Enabled'; 'SMB1Protocol-Client' = 'Enabled'; 'SMB1Protocol-Server' = 'Disabled' }
        mp = @{ MAPSReporting = 0; SubmitSamplesConsent = 2; PUAProtection = 0; EnableNetworkProtection = 0 }; asr = @{ '9e6c4e1f-7d60-472f-ba1a-a39ef669e4b2' = 6; 'd4f940ab-401b-4efc-aadc-ad5f3c50688a' = 1 } } | ConvertTo-Json -Depth 6 | Set-Content $estado
}
function Foto {
    $r = @(Get-Item $prueba) + @(Get-ChildItem $prueba -Recurse) | Sort-Object Name | ForEach-Object { $k = $_; $k.Name; $k.GetValueNames() | Sort-Object | ForEach-Object { "  $_ = $($k.GetValueKind($_)) $($k.GetValue($_))" } }
    $s = Get-Content $estado -Raw | ConvertFrom-Json
    # Como en Windows: sin bloqueo de cuentas, los otros dos valores no cuentan
    if ($s.sec.LockoutBadCount -eq 0) { $s.sec.ResetLockoutCount = 0; $s.sec.LockoutDuration = 0 }
    $j = foreach ($g in $s.PSObject.Properties | Sort-Object Name) { if ($g.Value -is [Management.Automation.PSCustomObject]) { foreach ($p in $g.Value.PSObject.Properties | Sort-Object Name) { "$($g.Name).$($p.Name)=$($p.Value | ConvertTo-Json -Compress)" } } else { "$($g.Name)=$($g.Value)" } }
    (@($r) + @($j)) -join "`n"
}
function Ejecutar([string]$f, [string[]]$a) { $script:salida = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $f @a -Informes $tmp 2>&1 | Out-String; $LASTEXITCODE }
function NumCopias { @(Get-ChildItem $copias -Filter 'copia_*' -ErrorAction SilentlyContinue).Count }

try {
    if ($Parte -ne 'fallos') {
        $n = $Parte; $caso = $Parte.Split('/'); $f = Preparar $caso[0] $caso[1]
        Sembrar; $inicio = Foto
        Comprobar "$n auditar termina bien" ((Ejecutar $f @()) -eq 0)
        Comprobar "$n verificar devuelve 2 antes de aplicar" ((Ejecutar $f @('-Modo', 'Verificar')) -eq 2)
        Comprobar "$n simular termina bien" ((Ejecutar $f @('-Modo', 'Aplicar', '-Simular')) -eq 0)
        Comprobar "$n auditar, verificar y simular no cambian nada" ((Foto) -ceq $inicio -and (NumCopias) -eq 0)
        $c = Ejecutar $f @('-Modo', 'Aplicar', '-SinPreguntar'); Comprobar "$n aplicar devuelve 0" ($c -eq 0); if ($c) { Write-Host $script:salida }
        $c = Ejecutar $f @('-Modo', 'Verificar'); Comprobar "$n verificar devuelve 0 tras aplicar" ($c -eq 0); if ($c) { Write-Host $script:salida }
        $s = Get-Content $estado -Raw | ConvertFrom-Json
        Comprobar "$n no rebaja lo que ya era mas estricto" ($s.sec.MinimumPasswordLength -eq 16 -and (Get-ItemProperty "$prueba\SYSTEM\CurrentControlSet\Services\EventLog\Security").MaxSize -eq 1073741824 -and
            (Get-ItemProperty "$prueba\SOFTWARE\Policies\Microsoft\Windows\System").ShellSmartScreenLevel -eq 'Block' -and $s.asr.'d4f940ab-401b-4efc-aadc-ad5f3c50688a' -eq 1)
        [void](Ejecutar $f @('-Modo', 'Aplicar', '-SinPreguntar')); Comprobar "$n repetir no crea otra copia" ((NumCopias) -eq 1)
        $c = Ejecutar $f @('-Modo', 'Restaurar', '-SinPreguntar'); $fin = Foto
        Comprobar "$n restaurar devuelve 0" ($c -eq 0); if ($c) { Write-Host $script:salida }
        Comprobar "$n restaurar deja todo identico" ($fin -ceq $inicio)
        if ($fin -cne $inicio) { Compare-Object ($inicio -split "`n") ($fin -split "`n") | Out-String | Write-Host }
        Comprobar "$n la copia usada queda archivada" ((NumCopias) -eq 0 -and @(Get-ChildItem $copias -Filter 'restaurada_*').Count -eq 1)
    }
    if ($Parte -eq 'fallos') {
    $f = Preparar 'estricto' 'es'
    Sembrar; $inicio = Foto; $env:GH_SO = 'server'
    Comprobar 'en Server no aplica sin -Forzar' ((Ejecutar $f @('-Modo', 'Aplicar', '-SinPreguntar')) -eq 1 -and (Foto) -ceq $inicio)
    $env:GH_SO = 'dc'
    Comprobar 'en un controlador de dominio no aplica ni con -Forzar' ((Ejecutar $f @('-Modo', 'Aplicar', '-SinPreguntar', '-Forzar')) -eq 1 -and (Foto) -ceq $inicio)
    $env:GH_SO = ''
    Sembrar; $inicio = Foto; $env:GH_FALLO = 'secedit'
    Comprobar 'si falla una orden, aplicar devuelve 3' ((Ejecutar $f @('-Modo', 'Aplicar', '-SinPreguntar')) -eq 3)
    $env:GH_FALLO = ''
    Comprobar 'y se puede restaurar' ((Ejecutar $f @('-Modo', 'Restaurar', '-SinPreguntar')) -eq 0 -and (Foto) -ceq $inicio)
    Sembrar; $inicio = Foto; $env:GH_FALLO = 'corte'
    Comprobar 'corte brusco a medias' ((Ejecutar $f @('-Modo', 'Aplicar', '-SinPreguntar')) -eq 9 -and (Foto) -cne $inicio)
    $env:GH_FALLO = ''
    Comprobar 'y se puede restaurar' ((Ejecutar $f @('-Modo', 'Restaurar', '-SinPreguntar')) -eq 0 -and (Foto) -ceq $inicio)
    }
} finally {
    $env:GH_FALLO = ''; $env:GH_SO = ''
    if (Test-Path $prueba) { Remove-Item $prueba -Recurse -Force }
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
if ($script:fallos) { Write-Host "`n$($script:fallos) fallos" -ForegroundColor Red; exit 1 }
exit 0
