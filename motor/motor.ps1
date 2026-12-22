#requires -Version 5.1
<#
  GhostHardening __VERSION__ - Un Fantasma en el Sistema
  https://www.unfantasmaenelsistema.com

  Destino / Target : Windows 11 (equipo suelto / standalone computer)
  Perfil / Profile : __PERFIL__
  Medidas / Measures: __TOTAL__

  .\__FICHERO__                      Audita. No cambia nada. / Audits. Changes nothing.
  .\__FICHERO__ -Modo Aplicar -Simular  Muestra lo que cambiaria. / Shows what would change.
  .\__FICHERO__ -Modo Aplicar        Guarda una copia y aplica. / Saves a backup and applies.
  .\__FICHERO__ -Modo Verificar      Comprueba (codigo de salida 2 si algo no cumple). / Checks (exit code 2 if not compliant).
  .\__FICHERO__ -Modo Restaurar      Deshace la ultima aplicacion. / Undoes the last run.

  Codigos de salida / Exit codes: 0 correcto, 1 error, 2 no cumple (Verificar), 3 cambios incompletos.
#>
[CmdletBinding()]
param(
    [ValidateSet('Auditar', 'Aplicar', 'Verificar', 'Restaurar')]
    [string]$Modo = 'Auditar',
    [switch]$Simular,        # Con Aplicar: solo muestra los cambios
    [switch]$SinPreguntar,   # No pide confirmacion
    [string]$Copia,          # Con Restaurar: nombre de una copia concreta
    [string]$Informes,       # Carpeta para el informe HTML (por defecto, la del script)
    [switch]$SinInforme,
    [switch]$Forzar          # Permite aplicar en un Windows distinto del previsto
)

$ErrorActionPreference = 'Stop'
$Version = '__VERSION__'
$Idioma = '__IDIOMA__'
$Perfil = '__PERFIL__'

# ---------------------------------------------------------------- Medidas elegidas
$Medidas = @(
__MEDIDAS__
)

# ---------------------------------------------------------------- Textos
$Textos = @{
    es = @{
        cumple = 'Cumple'; nocumple = 'No cumple'; noaplica = 'No aplica'; nose = 'No comprobable'
        ausente = '(sin definir)'; equipo = 'Equipo'; perfil = 'Perfil'; modo = 'Modo'; resumen = 'Resumen'
        sinadmin = 'Sin permisos de administrador: algunas medidas no se pueden comprobar.'
        pideadmin = 'Este modo necesita PowerShell como administrador.'
        bits = 'Abre PowerShell de 64 bits: en el de 32 bits el resultado no es fiable.'
        otroso = 'Este script es para Windows 11 y el equipo tiene: {0}.'
        forzar = 'No se aplica nada. Si sabes lo que haces, usa -Forzar.'
        dc = 'Este equipo es un controlador de dominio. El script no se aplica en controladores de dominio.'
        dominio = 'El equipo esta en un dominio: las directivas de grupo pueden volver a cambiar estos ajustes.'
        nada = 'No hay nada que cambiar: todas las medidas comprobables cumplen.'
        cambios = 'Cambios previstos'; simulado = 'Simulacion: no se ha cambiado nada.'
        confirma = 'Se van a hacer {0} cambios. Continuar? (S/N)'; si = '^[sSyY]'; cancelado = 'Cancelado. No se ha cambiado nada.'
        copia = 'Copia guardada en'; aplicado = 'Aplicado'; fallo = 'Fallo'; remoto = 'Se omite por estar en una sesion remota'
        reinicia = 'Reinicia el equipo para que todos los cambios surtan efecto.'
        deshacer = 'Para deshacerlo: -Modo Restaurar'
        sincopias = 'No hay ninguna copia que restaurar.'; nocopia = 'No existe esa copia: {0}'
        otroequipo = 'La copia es de otro equipo ({0}). No se restaura.'
        restaura = 'Se van a restaurar {0} valores de la copia {1}. Continuar? (S/N)'
        restaurado = 'Restaurado'; restok = 'Todo ha vuelto a su valor anterior.'
        restmal = 'Hay valores que no se han podido restaurar. La copia se conserva para reintentarlo.'
        insegura = 'La carpeta de copias no es de confianza (la ha creado otro usuario o es un enlace): {0}. Borrala y vuelve a intentarlo.'
        incompleto = 'Algunas medidas siguen sin cumplir. Revisa el informe.'
        informe = 'Informe'; titulo = 'Informe de bastionado'; medida = 'Medida'; estado = 'Estado'; antes = 'Antes'; ahora = 'Ahora'; detalle = 'Detalle'; fecha = 'Fecha'
        reiniciopend = 'Los valores ya estan escritos, pero algunas medidas no actuan hasta reiniciar.'
        siguiente = 'Para aplicar las medidas: -Modo Aplicar (prueba antes con -Simular)'
        limite = 'Que un equipo cumpla estas medidas no significa que sea invulnerable: solo que tiene estos ajustes.'
        deshabilitado = 'deshabilitado'; servicio = 'servicio'
    }
    en = @{
        cumple = 'Compliant'; nocumple = 'Not compliant'; noaplica = 'Not applicable'; nose = 'Cannot check'
        ausente = '(not set)'; equipo = 'Computer'; perfil = 'Profile'; modo = 'Mode'; resumen = 'Summary'
        sinadmin = 'No administrator rights: some measures cannot be checked.'
        pideadmin = 'This mode needs PowerShell as administrator.'
        bits = 'Open 64-bit PowerShell: results from the 32-bit one are not reliable.'
        otroso = 'This script is for Windows 11 and this computer runs: {0}.'
        forzar = 'Nothing was applied. If you know what you are doing, use -Forzar.'
        dc = 'This computer is a domain controller. The script does not run on domain controllers.'
        dominio = 'This computer is in a domain: group policies may change these settings back.'
        nada = 'Nothing to change: every measure that can be checked is compliant.'
        cambios = 'Planned changes'; simulado = 'Simulation: nothing was changed.'
        confirma = '{0} changes are about to be made. Continue? (Y/N)'; si = '^[sSyY]'; cancelado = 'Cancelled. Nothing was changed.'
        copia = 'Backup saved to'; aplicado = 'Applied'; fallo = 'Failed'; remoto = 'Skipped because this is a remote session'
        reinicia = 'Restart the computer so every change takes effect.'
        deshacer = 'To undo it: -Modo Restaurar'
        sincopias = 'There is no backup to restore.'; nocopia = 'That backup does not exist: {0}'
        otroequipo = 'The backup belongs to another computer ({0}). It will not be restored.'
        restaura = '{0} values from backup {1} are about to be restored. Continue? (Y/N)'
        restaurado = 'Restored'; restok = 'Everything is back to its previous value.'
        restmal = 'Some values could not be restored. The backup is kept so you can try again.'
        insegura = 'The backup folder cannot be trusted (another user created it or it is a link): {0}. Delete it and try again.'
        incompleto = 'Some measures are still not compliant. Check the report.'
        informe = 'Report'; titulo = 'Hardening report'; medida = 'Measure'; estado = 'Status'; antes = 'Before'; ahora = 'Now'; detalle = 'Detail'; fecha = 'Date'
        reiniciopend = 'The values are already written, but some measures do not act until you restart.'
        siguiente = 'To apply the measures: -Modo Aplicar (try -Simular first)'
        limite = 'Meeting these measures does not make a computer invulnerable: it only means it has these settings.'
        deshabilitado = 'disabled'; servicio = 'service'
    }
}
$T = $Textos[$Idioma]

# ---------------------------------------------------------------- Utilidades
$EsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$CarpetaCopias = Join-Path $env:ProgramData 'GhostHardening'
$RaizRegistro = [Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine', 'Registry64')
$Cache = @{}

function Write-Aviso([string]$Texto) { Write-Host "  ! $Texto" -ForegroundColor Yellow }

function New-CarpetaTemporal {
    $ruta = Join-Path ([IO.Path]::GetTempPath()) ('gh-' + [guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $ruta)
    $ruta
}

function Invoke-Programa([string]$Programa, [string[]]$Argumentos, [int[]]$Validos = @(0)) {
    # Los programas de consola escriben en stderr sin que sea un error: manda el codigo de salida
    $ErrorActionPreference = 'Continue'
    $salida = & $Programa @Argumentos 2>&1
    if ($Validos -notcontains $LASTEXITCODE) { throw "$Programa -> $LASTEXITCODE. $(($salida | Out-String).Trim())" }
}

# Estado = foto de un valor concreto. Sirve para auditar, para la copia y para restaurar.
function New-Estado($Op, [string]$Clave, [bool]$Existe, $Valor, $Extra) {
    [pscustomobject]@{ K = $Op.K; Clave = $Clave; Nombre = $Op.Name; Existe = $Existe; Valor = $Valor; Extra = $Extra; Situacion = 'ok' }
}
function New-EstadoSin($Op, [string]$Situacion, [string]$Clave) {
    $e = New-Estado $Op $Clave $false $null $null
    $e.Situacion = $Situacion
    $e
}

# ---------------------------------------------------------------- Lectura
function Get-EstadoRegistro($Op) {
    $claves = @($Op.Path)
    if ($Op.Path.EndsWith('\*')) {
        $padre = $Op.Path.Substring(0, $Op.Path.Length - 2)
        $k = $RaizRegistro.OpenSubKey($padre)
        if (-not $k) { return New-EstadoSin $Op 'noaplica' $padre }
        $claves = @($k.GetSubKeyNames() | ForEach-Object { "$padre\$_" })
        $k.Close()
        if (-not $claves.Count) { return New-EstadoSin $Op 'noaplica' $padre }
    }
    foreach ($clave in $claves) {
        try { $k = $RaizRegistro.OpenSubKey($clave) } catch { New-EstadoSin $Op 'nose' $clave; continue }
        if (-not $k) {
            # Primera clave que falta: al restaurar se borra desde ahi si queda vacia
            $falta = $clave
            while ($falta.Contains('\')) {
                $arriba = $falta.Substring(0, $falta.LastIndexOf('\'))
                $p = $RaizRegistro.OpenSubKey($arriba)
                if ($p) { $p.Close(); break }
                $falta = $arriba
            }
            New-Estado $Op $clave $false $null @{ Tipo = $null; Falta = $falta }
            continue
        }
        if ($k.GetValueNames() -contains $Op.Name) {
            $v = $k.GetValue($Op.Name, $null, 'DoNotExpandEnvironmentNames')
            New-Estado $Op $clave $true $v @{ Tipo = [string]$k.GetValueKind($Op.Name); Falta = $null }
        } else {
            New-Estado $Op $clave $false $null @{ Tipo = $null; Falta = $null }
        }
        $k.Close()
    }
}

function Get-DirectivaLocal {
    if (-not $Cache.ContainsKey('sec')) {
        $dir = New-CarpetaTemporal
        try {
            $f = Join-Path $dir 'export.inf'
            Invoke-Programa 'secedit.exe' @('/export', '/cfg', $f, '/areas', 'SECURITYPOLICY', '/quiet')
            $h = @{}; $dentro = $false
            foreach ($l in Get-Content -LiteralPath $f) {
                if ($l -match '^\s*\[(.+)\]') { $dentro = $Matches[1] -eq 'System Access'; continue }
                if ($dentro -and $l -match '^\s*(\w+)\s*=\s*(-?\d+)\s*$') { $h[$Matches[1]] = [int]$Matches[2] }
            }
            if (-not $h.Count) { throw 'secedit: [System Access]' }
            $Cache.sec = $h
        } finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
    }
    $Cache.sec
}

function Get-DirectivaAuditoria {
    if (-not $Cache.ContainsKey('audit')) {
        $dir = New-CarpetaTemporal
        try {
            $f = Join-Path $dir 'audit.csv'
            Invoke-Programa 'auditpol.exe' @('/backup', "/file:$f")
            $h = @{}
            foreach ($l in Get-Content -LiteralPath $f) {
                # El texto va en el idioma de Windows; el GUID y el ultimo campo (0-3), no
                $c = $l.Split(',')
                if ($c.Count -ge 7 -and $c[1] -notmatch '^S-1-' -and $c[3] -match '^\{[0-9A-Fa-f-]{36}\}$' -and $c[-1].Trim() -match '^[0-3]$') {
                    $h[$c[3].ToUpperInvariant()] = [int]$c[-1].Trim()
                }
            }
            if (-not $h.Count) { throw 'auditpol /backup' }
            $Cache.audit = $h
        } finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
    }
    $Cache.audit
}

function Get-PreferenciasDefender {
    if (-not $Cache.ContainsKey('mp')) {
        $Cache.mp = $null
        try {
            $e = Get-MpComputerStatus
            if ($e.AntivirusEnabled -and [string]$e.AMRunningMode -notmatch 'Passive|EDR') { $Cache.mp = Get-MpPreference }
        } catch { $Cache.mp = $null }
    }
    $Cache.mp
}

function Get-EstadoOp($Op) {
    try {
        switch ($Op.K) {
            'reg' { Get-EstadoRegistro $Op }
            'sec' {
                if (-not $EsAdmin) { return New-EstadoSin $Op 'nose' $Op.Name }
                $h = Get-DirectivaLocal
                New-Estado $Op $Op.Name $h.ContainsKey($Op.Name) $h[$Op.Name] $null
            }
            'audit' {
                if (-not $EsAdmin) { return New-EstadoSin $Op 'nose' $Op.Name }
                $h = Get-DirectivaAuditoria
                if (-not $h.ContainsKey($Op.Name)) { return New-EstadoSin $Op 'noaplica' $Op.Name }
                New-Estado $Op $Op.Name $true $h[$Op.Name] $null
            }
            'svc' {
                $s = Get-Service -Name $Op.Name -ErrorAction SilentlyContinue
                if (-not $s) { return New-EstadoSin $Op 'noaplica' $Op.Name }
                $k = $RaizRegistro.OpenSubKey("SYSTEM\CurrentControlSet\Services\$($Op.Name)")
                $inicio = [int]$k.GetValue('Start'); $retraso = [int]$k.GetValue('DelayedAutostart', 0); $k.Close()
                New-Estado $Op $Op.Name $true $inicio @{ Retraso = $retraso; Activo = ([string]$s.Status -eq 'Running') }
            }
            'fw' {
                $p = Get-NetFirewallProfile -Name $Op.Name
                New-Estado $Op $Op.Name $true "$($p.Enabled)/$($p.DefaultInboundAction)" $null
            }
            'feature' {
                if (-not $EsAdmin) { return New-EstadoSin $Op 'nose' $Op.Name }
                $f = Get-WindowsOptionalFeature -Online -FeatureName $Op.Name
                if (-not $f) { return New-EstadoSin $Op 'noaplica' $Op.Name }
                New-Estado $Op $Op.Name $true ([string]$f.State) $null
            }
            'guest' {
                $u = Get-LocalUser | Where-Object { $_.SID.Value -like "S-1-5-21-*-$($Op.Name)" }
                if (-not $u) { return New-EstadoSin $Op 'noaplica' $Op.Name }
                New-Estado $Op $Op.Name $true ([bool]$u.Enabled) $null
            }
            'mp' {
                $p = Get-PreferenciasDefender
                if (-not $p -or $null -eq $p.($Op.Name)) { return New-EstadoSin $Op 'noaplica' $Op.Name }
                New-Estado $Op $Op.Name $true ([int]$p.($Op.Name)) $null
            }
            'asr' {
                $p = Get-PreferenciasDefender
                if (-not $p) { return New-EstadoSin $Op 'noaplica' $Op.Name }
                # Sin permisos, Defender devuelve un texto de aviso (o nada) en lugar de las reglas
                if (-not $EsAdmin) { return New-EstadoSin $Op 'nose' $Op.Name }
                $ids = @($p.AttackSurfaceReductionRules_Ids | Where-Object { $_ }); $acc = @($p.AttackSurfaceReductionRules_Actions)
                for ($i = 0; $i -lt $ids.Count; $i++) {
                    if ($ids[$i] -eq $Op.Name) { return New-Estado $Op $Op.Name $true ([int]$acc[$i]) $null }
                }
                New-Estado $Op $Op.Name $false $null $null
            }
        }
    } catch {
        $e = New-EstadoSin $Op 'nose' $Op.Name
        $e.Extra = @{ Error = $_.Exception.Message }
        $e
    }
}

# ---------------------------------------------------------------- Comparacion
function ConvertTo-Numero($v) {
    # Un DWORD por encima de 2^31 llega como entero negativo
    if ($v -is [int] -and $v -lt 0) { return [long][BitConverter]::ToUInt32([BitConverter]::GetBytes($v), 0) }
    $v
}
function Test-Valor($Op, $Estado) {
    if ($Estado.Situacion -ne 'ok') { return $Estado.Situacion }
    $v = $Estado.Valor
    $bien = switch ($Op.K) {
        'svc' { $v -eq 4 }
        'fw' { $v -notmatch '^False/' -and $v -notmatch '/Allow$' }
        'feature' { $v -like 'Disabled*' -or $v -eq 'DisablePending' }
        'guest' { -not $v }
        'audit' { ($v -band $Op.Value) -eq $Op.Value }
        default {
            if (-not $Estado.Existe) { [bool]$Op.AusenteOk }
            elseif ($Op.K -eq 'reg' -and $Estado.Extra.Tipo -ne $Op.Tipo) { $false }
            elseif (@($Op.Ok) -contains $v) { $true }
            else {
                if ($Op.K -eq 'reg') { $v = ConvertTo-Numero $v }
                switch ($Op.Cmp) {
                    'ge' { $v -ge $Op.Value }
                    'le1' { $v -ge 1 -and $v -le $Op.Value }
                    default { $v -eq $Op.Value }
                }
            }
        }
    }
    if ($bien) { 'cumple' } else { 'nocumple' }
}

function Format-Estado($Op, $Estado) {
    $nombre = switch ($Op.K) {
        'reg' { "HKLM\$($Estado.Clave)\$($Op.Name)" }
        'svc' { "$($T.servicio) $($Op.Name)" }
        'audit' { "auditpol $($Op.Name)" }
        'fw' { "firewall $($Op.Name)" }
        'guest' { 'RID 501' }
        'asr' { "ASR $($Op.Name)" }
        'mp' { "Defender $($Op.Name)" }
        default { $Op.Name }
    }
    $valor = if ($Estado.Situacion -ne 'ok') { $T[$Estado.Situacion] }
    elseif (-not $Estado.Existe) { $T.ausente }
    elseif ($Op.K -eq 'reg') { [string](ConvertTo-Numero $Estado.Valor) }
    else { [string]$Estado.Valor }
    [pscustomobject]@{ Nombre = $nombre; Valor = $valor }
}
function Format-Objetivo($Op) {
    switch ($Op.K) {
        'svc' { '4 (' + $T.deshabilitado + ')' }
        'fw' { 'True/Block' }
        'feature' { 'Disabled' }
        'guest' { 'False' }
        default { switch ($Op.Cmp) { 'ge' { "min. $($Op.Value)" } 'le1' { "1-$($Op.Value)" } default { [string]$Op.Value } } }
    }
}

function Get-Evaluacion {
    $Cache.Clear()
    foreach ($m in $Medidas) {
        $partes = @(foreach ($op in $m.Ops) {
                foreach ($e in @(Get-EstadoOp $op)) {
                    $f = Format-Estado $op $e
                    [pscustomobject]@{ Op = $op; Estado = $e; Resultado = (Test-Valor $op $e); Nombre = $f.Nombre; Valor = $f.Valor }
                }
            })
        $r = @($partes | ForEach-Object { $_.Resultado })
        $total = if ($r -contains 'nocumple') { 'nocumple' } elseif ($r -contains 'nose') { 'nose' } elseif ($r -contains 'cumple') { 'cumple' } else { 'noaplica' }
        [pscustomobject]@{ Medida = $m; Resultado = $total; Partes = $partes }
    }
}

# ---------------------------------------------------------------- Escritura
function Set-ValorRegistro([string]$Clave, [string]$Nombre, $Valor, [string]$Tipo) {
    $k = $RaizRegistro.CreateSubKey($Clave)
    try { $k.SetValue($Nombre, $Valor, [Microsoft.Win32.RegistryValueKind]$Tipo) } finally { $k.Close() }
}

function Set-DirectivaLocal([hashtable]$Valores) {
    $dir = New-CarpetaTemporal
    try {
        $inf = Join-Path $dir 'cambio.inf'
        $l = @('[Unicode]', 'Unicode=yes', '[System Access]') + @($Valores.Keys | ForEach-Object { "$_ = $($Valores[$_])" }) + @('[Version]', 'signature="$CHICAGO$"', 'Revision=1')
        Set-Content -LiteralPath $inf -Value $l -Encoding Unicode
        Invoke-Programa 'secedit.exe' @('/configure', '/db', (Join-Path $dir 'cambio.sdb'), '/cfg', $inf, '/areas', 'SECURITYPOLICY', '/quiet')
    } finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
}

function Set-Auditoria([string]$Guid, [int]$Valor) {
    $a = if ($Valor -band 1) { 'enable' } else { 'disable' }
    $e = if ($Valor -band 2) { 'enable' } else { 'disable' }
    Invoke-Programa 'auditpol.exe' @('/set', "/subcategory:$Guid", "/success:$a", "/failure:$e")
}

function Set-ReglaAsr([string]$Id, $Accion) {
    $nombres = @{ 0 = 'Disabled'; 1 = 'Enabled'; 2 = 'AuditMode'; 5 = 'NotConfigured'; 6 = 'Warn' }
    Add-MpPreference -AttackSurfaceReductionRules_Ids $Id -AttackSurfaceReductionRules_Actions $nombres[[int]$Accion]
}

function Set-Preferencia([string]$Nombre, [int]$Valor) {
    $p = @{ $Nombre = $Valor }
    Set-MpPreference @p
}

function Set-Objetivo($Op, $Estado) {
    switch ($Op.K) {
        'reg' { Set-ValorRegistro $Estado.Clave $Op.Name $Op.Value $Op.Tipo }
        'audit' { Set-Auditoria $Op.Name ($Estado.Valor -bor $Op.Value) }
        'svc' { Set-Service -Name $Op.Name -StartupType Disabled; Stop-Service -Name $Op.Name -Force }
        'fw' { Set-NetFirewallProfile -Name $Op.Name -Enabled True -DefaultInboundAction Block }
        'feature' { [void](Disable-WindowsOptionalFeature -Online -FeatureName $Op.Name -NoRestart -WarningAction SilentlyContinue) }
        'guest' { Get-LocalUser | Where-Object { $_.SID.Value -like "S-1-5-21-*-$($Op.Name)" } | Disable-LocalUser }
        'mp' { Set-Preferencia $Op.Name $Op.Value }
        'asr' { Set-ReglaAsr $Op.Name $Op.Value }
    }
}

function Restore-Estado($E) {
    switch ($E.K) {
        'reg' {
            if ($E.Existe) {
                $v = switch ($E.Extra.Tipo) {
                    'DWord' { [int]$E.Valor } 'QWord' { [long]$E.Valor } 'Binary' { , [byte[]]@($E.Valor) }
                    'MultiString' { , [string[]]@($E.Valor) } default { [string]$E.Valor }
                }
                Set-ValorRegistro $E.Clave $E.Nombre $v $E.Extra.Tipo
            } else {
                $k = $RaizRegistro.OpenSubKey($E.Clave, $true)
                if ($k) { $k.DeleteValue($E.Nombre, $false); $k.Close() }
                # Quita las claves que creo el script, solo si han quedado vacias
                if ($E.Extra.Falta) {
                    $c = $E.Clave
                    while ($c.Length -ge $E.Extra.Falta.Length) {
                        $k = $RaizRegistro.OpenSubKey($c)
                        if ($k) {
                            $vacia = ($k.ValueCount + $k.SubKeyCount) -eq 0; $k.Close()
                            if (-not $vacia) { break }
                            $RaizRegistro.DeleteSubKey($c, $false)
                        }
                        $c = $c.Substring(0, $c.LastIndexOf('\'))
                    }
                }
            }
        }
        'audit' { Set-Auditoria $E.Nombre $E.Valor }
        'svc' {
            $tipo = switch ([int]$E.Valor) { 2 { if ($E.Extra.Retraso) { 'delayed-auto' } else { 'auto' } } 3 { 'demand' } default { 'disabled' } }
            Invoke-Programa 'sc.exe' @('config', $E.Nombre, 'start=', $tipo)
            if ($E.Extra.Activo) { Start-Service -Name $E.Nombre }
        }
        'fw' { $p = $E.Valor.Split('/'); Set-NetFirewallProfile -Name $E.Nombre -Enabled $p[0] -DefaultInboundAction $p[1] }
        'feature' { if ($E.Valor -like 'Enable*') { [void](Enable-WindowsOptionalFeature -Online -FeatureName $E.Nombre -NoRestart -WarningAction SilentlyContinue) } }
        'guest' { if ($E.Valor) { Get-LocalUser | Where-Object { $_.SID.Value -like "S-1-5-21-*-$($E.Nombre)" } | Enable-LocalUser } }
        'mp' { Set-Preferencia $E.Nombre $E.Valor }
        'asr' { if ($E.Existe) { Set-ReglaAsr $E.Nombre $E.Valor } else { Remove-MpPreference -AttackSurfaceReductionRules_Ids $E.Nombre } }
    }
}

# ---------------------------------------------------------------- Copias
function Test-CarpetaCopias {
    # Solo se confia en la carpeta si es de Administradores o de SYSTEM y no es un enlace
    $i = Get-Item -LiteralPath $CarpetaCopias -Force
    $d = (Get-Acl -LiteralPath $CarpetaCopias).GetOwner([Security.Principal.SecurityIdentifier]).Value
    if (($i.Attributes -band [IO.FileAttributes]::ReparsePoint) -or @('S-1-5-32-544', 'S-1-5-18') -notcontains $d) { throw ($T.insegura -f $CarpetaCopias) }
}
function Initialize-CarpetaCopias {
    if (-not (Test-Path -LiteralPath $CarpetaCopias)) {
        [void](New-Item -ItemType Directory -Path $CarpetaCopias)
        $adm = New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544'
        $sis = New-Object Security.Principal.SecurityIdentifier 'S-1-5-18'
        $acl = New-Object Security.AccessControl.DirectorySecurity
        $acl.SetOwner($adm)
        $acl.SetAccessRuleProtection($true, $false)
        foreach ($s in $adm, $sis) {
            $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule $s, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow'))
        }
        Set-Acl -LiteralPath $CarpetaCopias -AclObject $acl
    }
    Test-CarpetaCopias
}

# ---------------------------------------------------------------- Salida
$Colores = @{ cumple = 'Green'; nocumple = 'Red'; noaplica = 'DarkGray'; nose = 'Yellow' }

function Show-Evaluacion($Ev) {
    Write-Host ''
    foreach ($r in $Ev) {
        Write-Host ('  {0,-16}' -f $T[$r.Resultado]) -ForegroundColor $Colores[$r.Resultado] -NoNewline
        Write-Host $r.Medida.Titulo
        foreach ($p in $r.Partes) {
            if ($p.Resultado -eq 'nocumple') { Write-Host "                    $($p.Nombre): $($p.Valor) -> $(Format-Objetivo $p.Op)" -ForegroundColor DarkGray }
        }
    }
    Write-Host ''
    $g = foreach ($e in 'cumple', 'nocumple', 'noaplica', 'nose') { "$($T[$e]): $(@($Ev | Where-Object { $_.Resultado -eq $e }).Count)" }
    Write-Host "  $($T.resumen) - $($g -join ' | ')"
}

function ConvertTo-Html2([string]$s) { [Net.WebUtility]::HtmlEncode($s) }

function Save-Informe($Antes, $Ahora) {
    if ($SinInforme) { return }
    $carpeta = $Informes
    if (-not $carpeta) { $carpeta = $PSScriptRoot }
    if (-not $carpeta) { $carpeta = (Get-Location).ProviderPath }
    $filas = foreach ($r in $Ahora) {
        $a = @($Antes | Where-Object { $_.Medida.Id -eq $r.Medida.Id })[0]
        $det = foreach ($p in $r.Partes) {
            $v = @($a.Partes | Where-Object { $_.Nombre -eq $p.Nombre })[0].Valor
            $cambio = if ($null -ne $v -and $v -ne $p.Valor) { "$(ConvertTo-Html2 $v) &rarr; $(ConvertTo-Html2 $p.Valor)" } else { ConvertTo-Html2 $p.Valor }
            "<li><code>$(ConvertTo-Html2 $p.Nombre)</code>: $cambio <small>[$(ConvertTo-Html2 (Format-Objetivo $p.Op))]</small></li>"
        }
        $ant = if ($Antes) { "<td><b class='$($a.Resultado)'>$($T[$a.Resultado])</b></td>" }
        "<tr><td>$(ConvertTo-Html2 $r.Medida.Titulo)<details><summary>$($T.detalle)</summary><ul>$($det -join '')</ul></details></td>$ant<td><b class='$($r.Resultado)'>$($T[$r.Resultado])</b></td></tr>"
    }
    $thAntes = if ($Antes) { "<th>$($T.antes)</th>" }
    $resumen = foreach ($e in 'cumple', 'nocumple', 'noaplica', 'nose') { "<span><b class='$e'>$(@($Ahora | Where-Object { $_.Resultado -eq $e }).Count)</b> $($T[$e])</span>" }
    $html = @"
<!DOCTYPE html><html lang="$Idioma"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>$($T.titulo) - $(ConvertTo-Html2 $env:COMPUTERNAME)</title>
<style>body{font:16px/1.5 system-ui,sans-serif;max-width:960px;margin:2rem auto;padding:0 1rem;color:#1c2430}h1{margin-bottom:.2rem}table{width:100%;border-collapse:collapse;margin-top:1rem}th,td{text-align:left;padding:.6rem;border-bottom:1px solid #d5dbe5;vertical-align:top}.sum{display:flex;gap:1.5rem;flex-wrap:wrap}code{word-break:break-all}summary{cursor:pointer;color:#4a5568;font-size:.9rem}.cumple{color:#0a7a4b}.nocumple{color:#c01f3f}.noaplica{color:#5d6878}.nose{color:#8a5a00}@media print{details>*{display:block}}</style></head><body>
<h1>$($T.titulo)</h1><p>$($T.equipo): <b>$(ConvertTo-Html2 $env:COMPUTERNAME)</b> &middot; $(ConvertTo-Html2 $NombreSO) &middot; $($T.fecha): $(Get-Date -Format 'yyyy-MM-dd HH:mm') &middot; $($T.perfil): $Perfil &middot; $($T.modo): $Modo</p>
<div class="sum">$($resumen -join '')</div><table><thead><tr><th>$($T.medida)</th>$thAntes<th>$($T.estado)</th></tr></thead><tbody>$($filas -join "`n")</tbody></table>
<p><small>$($T.limite) GhostHardening $Version &middot; <a href="https://www.unfantasmaenelsistema.com">unfantasmaenelsistema.com</a></small></p></body></html>
"@
    $nombre = "GhostHardening_$($env:COMPUTERNAME)_$(Get-Date -Format 'yyyyMMdd-HHmmss')_$Modo.html"
    try { $ruta = Join-Path $carpeta $nombre; Set-Content -LiteralPath $ruta -Value $html -Encoding UTF8 }
    catch { $ruta = Join-Path ([IO.Path]::GetTempPath()) $nombre; Set-Content -LiteralPath $ruta -Value $html -Encoding UTF8 }
    Write-Host "  $($T.informe): $ruta"
}

function Confirm-Paso([string]$Pregunta) {
    if ($SinPreguntar) { return $true }
    (Read-Host "  $Pregunta") -match $T.si
}

# ---------------------------------------------------------------- Modos
function Invoke-Aplicar {
    $antes = @(Get-Evaluacion)
    $remoto = $env:SESSIONNAME -like 'RDP-*' -or $null -ne $PSSenderInfo
    $pend = @(foreach ($r in $antes) {
            if ($r.Resultado -eq 'nocumple' -and $r.Medida.NoEnRemoto -and $remoto) { Write-Aviso "$($T.remoto): $($r.Medida.Titulo)"; continue }
            foreach ($p in $r.Partes) { if ($p.Resultado -eq 'nocumple') { [pscustomobject]@{ Medida = $r.Medida; Parte = $p } } }
        })
    Show-Evaluacion $antes
    if (-not $pend.Count) { Write-Host "`n  $($T.nada)" -ForegroundColor Green; Save-Informe $null $antes; return 0 }
    if ($Simular) { Write-Host "`n  $($T.cambios): $($pend.Count). $($T.simulado)" -ForegroundColor Cyan; Save-Informe $null $antes; return 0 }
    if (-not (Confirm-Paso ($T.confirma -f $pend.Count))) { Write-Host "  $($T.cancelado)"; return 0 }

    # La copia se escribe entera antes del primer cambio: si algo se interrumpe, se puede deshacer
    Initialize-CarpetaCopias
    $vistos = @{}
    $valores = @(foreach ($x in $pend) {
            $e = $x.Parte.Estado; $id = "$($e.K)|$($e.Clave)|$($e.Nombre)"
            if (-not $vistos[$id]) { $vistos[$id] = $true; $e }
        })
    # Bloqueo de cuentas: los tres valores dependen entre si, se guardan juntos
    if ($valores | Where-Object { $_.K -eq 'sec' -and $_.Nombre -like '*Lockout*' }) {
        foreach ($r in $antes) { foreach ($p in $r.Partes) {
                $e = $p.Estado; $id = "$($e.K)|$($e.Clave)|$($e.Nombre)"
                if ($e.K -eq 'sec' -and $e.Nombre -like '*Lockout*' -and -not $vistos[$id]) { $vistos[$id] = $true; $valores += $e }
            } }
    }
    $fichero = Join-Path $CarpetaCopias "copia_$(Get-Date -Format 'yyyyMMdd-HHmmss-fff').json"
    [pscustomobject]@{ Formato = 1; Version = $Version; Equipo = $env:COMPUTERNAME; Fecha = (Get-Date -Format 's'); Perfil = $Perfil; Valores = $valores } |
        ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $fichero -Encoding UTF8
    Write-Host "  $($T.copia): $fichero`n"

    foreach ($g in $pend | Group-Object { $_.Medida.Id }) {
        $errores = @()
        $dir = @{}
        foreach ($x in $g.Group) {
            if ($x.Parte.Op.K -eq 'sec') { $dir[$x.Parte.Op.Name] = $x.Parte.Op.Value; continue }
            try { Set-Objetivo $x.Parte.Op $x.Parte.Estado } catch { $errores += "$($x.Parte.Nombre): $($_.Exception.Message)" }
        }
        if ($dir.Count) { try { Set-DirectivaLocal $dir } catch { $errores += $_.Exception.Message } }
        $titulo = $g.Group[0].Medida.Titulo
        if ($errores.Count) { Write-Host "  $($T.fallo): $titulo" -ForegroundColor Red; $errores | ForEach-Object { Write-Host "      $_" -ForegroundColor DarkGray } }
        else { Write-Host "  $($T.aplicado): $titulo" -ForegroundColor Green }
    }

    $ahora = @(Get-Evaluacion)
    Show-Evaluacion $ahora
    Save-Informe $antes $ahora
    $hechas = @($pend | ForEach-Object { $_.Medida.Id } | Select-Object -Unique)
    if (@($pend | Where-Object { $_.Medida.Reinicio }).Count) { Write-Aviso $T.reiniciopend; Write-Aviso $T.reinicia }
    Write-Host "  $($T.deshacer)"
    if (@($ahora | Where-Object { $_.Resultado -eq 'nocumple' -and $hechas -contains $_.Medida.Id }).Count) { Write-Aviso $T.incompleto; return 3 }
    0
}

function Format-Clave($E) { if ($E.K -eq 'reg') { "HKLM\$($E.Clave)\$($E.Nombre)" } else { "$($E.K) $($E.Nombre)" } }

function Invoke-Restaurar {
    if (-not (Test-Path -LiteralPath $CarpetaCopias)) { Write-Host "  $($T.sincopias)"; return 0 }
    Test-CarpetaCopias
    if ($Copia) {
        $f = Get-Item -LiteralPath (Join-Path $CarpetaCopias (Split-Path $Copia -Leaf)) -ErrorAction SilentlyContinue
        if (-not $f) { throw ($T.nocopia -f $Copia) }
    } else {
        $f = Get-ChildItem -LiteralPath $CarpetaCopias -Filter 'copia_*.json' | Sort-Object Name | Select-Object -Last 1
        if (-not $f) { Write-Host "  $($T.sincopias)"; return 0 }
    }
    $c = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($c.Equipo -ne $env:COMPUTERNAME) { throw ($T.otroequipo -f $c.Equipo) }
    $valores = @($c.Valores)
    if (-not (Confirm-Paso ($T.restaura -f $valores.Count, $f.Name))) { Write-Host "  $($T.cancelado)"; return 0 }

    $mal = 0
    [array]::Reverse($valores)
    $dir = @{}
    foreach ($e in $valores) {
        if ($e.K -eq 'sec') { if ($e.Existe) { $dir[$e.Nombre] = $e.Valor }; continue }
        try { Restore-Estado $e; Write-Host "  $($T.restaurado): $(Format-Clave $e)" -ForegroundColor Green }
        catch { $mal++; Write-Host "  $($T.fallo): $(Format-Clave $e) - $($_.Exception.Message)" -ForegroundColor Red }
    }
    if ($dir.Count) {
        try { Set-DirectivaLocal $dir; Write-Host "  $($T.restaurado): secedit $($dir.Keys -join ', ')" -ForegroundColor Green }
        catch { $mal++; Write-Host "  $($T.fallo): secedit - $($_.Exception.Message)" -ForegroundColor Red }
    }
    # Se relee cada valor: no basta con que la orden no diera error
    $Cache.Clear()
    foreach ($e in $valores) {
        $op = @{ K = $e.K; Name = $e.Nombre; Path = $e.Clave }
        $h = @(Get-EstadoOp $op)[0]
        $igual = $h.Existe -eq $e.Existe -and (-not $e.Existe -or (@($h.Valor) -join '|') -eq (@($e.Valor) -join '|'))
        if ($e.K -eq 'feature' -and $e.Valor -like 'Enable*' -and $h.Valor -like 'Enable*') { $igual = $true }
        if (-not $igual) { $mal++; Write-Host "  $($T.fallo): $(Format-Clave $e)" -ForegroundColor Red }
    }
    if ($mal) { Write-Aviso $T.restmal; return 3 }
    Move-Item -LiteralPath $f.FullName -Destination ($f.FullName -replace 'copia_([^\\]+)\.json$', 'restaurada_$1.json') -Force
    Write-Host "`n  $($T.restok)" -ForegroundColor Green
    Write-Aviso $T.reinicia
    0
}

# ---------------------------------------------------------------- Principal
$codigo = 0
try {
    $so = Get-CimInstance Win32_OperatingSystem
    $eq = Get-CimInstance Win32_ComputerSystem
    $NombreSO = "$($so.Caption) ($($so.BuildNumber))"
    Write-Host "`n  GhostHardening $Version" -ForegroundColor Cyan
    Write-Host "  $($T.equipo): $env:COMPUTERNAME - $NombreSO`n  $($T.perfil): $Perfil - $($T.modo): $Modo"
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) { throw $T.bits }
    if ($so.ProductType -eq 2) { throw $T.dc }
    $esperado = $so.ProductType -eq 1 -and [int]$so.BuildNumber -ge 22000
    if (-not $esperado) { Write-Aviso ($T.otroso -f $NombreSO) }
    if ($eq.PartOfDomain) { Write-Aviso $T.dominio }

    $cambia = $Modo -eq 'Restaurar' -or ($Modo -eq 'Aplicar' -and -not $Simular)
    if ($cambia -and -not $EsAdmin) { throw $T.pideadmin }
    if (-not $EsAdmin) { Write-Aviso $T.sinadmin }
    if ($Modo -eq 'Aplicar' -and -not $Simular -and -not $esperado -and -not $Forzar) { throw $T.forzar }

    switch ($Modo) {
        'Aplicar' { $codigo = [int](Invoke-Aplicar | Select-Object -Last 1) }
        'Restaurar' { $codigo = [int](Invoke-Restaurar | Select-Object -Last 1) }
        default {
            $ev = @(Get-Evaluacion)
            Show-Evaluacion $ev
            Save-Informe $null $ev
            if ($Modo -eq 'Verificar') { if (@($ev | Where-Object { $_.Resultado -eq 'nocumple' -or $_.Resultado -eq 'nose' }).Count) { $codigo = 2 } }
            else { Write-Host "  $($T.siguiente)" }
        }
    }
} catch {
    Write-Host "`n  $($_.Exception.Message)" -ForegroundColor Red
    $codigo = 1
}
Write-Host ''
exit $codigo
