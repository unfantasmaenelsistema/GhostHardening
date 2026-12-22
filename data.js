// GhostHardening · catálogo de medidas (sin DOM: también se usa desde Node en las pruebas)
//
// nivel: 'basico' | 'aula' | 'estricto' (acumulativos). crit: 'Alta' | 'Media' | 'Baja'.
// acceso: true  -> puede dejar a alguien sin acceso al equipo o a un recurso compartido.
// reinicio: true -> no surte todo su efecto hasta reiniciar.
// param: única parte configurable de la medida; en las ops, '$p' se sustituye por la opción elegida.
//
// Operaciones (las interpreta motor/motor.ps1):
//   reg      valor del registro en HKLM ('*' en la ruta = todas las subclaves que existan)
//   sec      directiva de cuentas (secedit, [System Access])
//   audit    subcategoría de auditpol, por GUID. valor: 1 aciertos, 2 errores, 3 ambos
//   svc      servicio deshabilitado
//   fw       perfil del cortafuegos activo y con entrada bloqueada por defecto
//   feature  característica opcional de Windows deshabilitada
//   guest    cuenta de invitado (RID 501) deshabilitada
//   mp       preferencia de Microsoft Defender
//   asr      regla de reducción de la superficie expuesta a ataques
// cmp: eq (igual) · ge (igual o mayor) · le1 (entre 1 y el valor). ok: valores extra que también cumplen.
// ausenteOk: si el valor no existe, Windows ya se comporta de forma segura.
(function (root) {
  'use strict';

  const D = 'DWord';
  const reg = (path, name, value, extra) => Object.assign({ k: 'reg', path, name, tipo: D, value, cmp: 'eq' }, extra);
  const sec = (name, value, cmp, ok) => ({ k: 'sec', name, value, cmp, ok: ok || [] });
  const audit = (guid, value) => ({ k: 'audit', name: '{' + guid + '-69AE-11D9-BED3-505054503030}', value });
  const mp = (name, value, ok) => ({ k: 'mp', name, value, cmp: 'eq', ok: ok || [] });
  const asr = guid => ({ k: 'asr', name: guid, value: '$p' });

  const LSA = 'SYSTEM\\CurrentControlSet\\Control\\Lsa';
  const POL = 'SOFTWARE\\Policies\\Microsoft\\';
  const POLSYS = 'SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System';
  const EXPL = 'SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\Explorer';
  const TS = 'SYSTEM\\CurrentControlSet\\Control\\Terminal Server';
  const SRV = 'SYSTEM\\CurrentControlSet\\Services\\';
  const TLS = 'SYSTEM\\CurrentControlSet\\Control\\SecurityProviders\\SCHANNEL\\Protocols\\';

  const tlsOps = [];
  for (const v of ['TLS 1.0', 'TLS 1.1']) for (const l of ['Server', 'Client']) {
    tlsOps.push(reg(TLS + v + '\\' + l, 'Enabled', 0), reg(TLS + v + '\\' + l, 'DisabledByDefault', 1));
  }

  const MODO_ASR = {
    def: 1, es: 'Modo', en: 'Mode',
    opciones: [{ v: 1, es: 'Bloquear', en: 'Block' }, { v: 2, es: 'Solo auditar', en: 'Audit only' }],
    // Si se pide auditar, un equipo que ya bloquea (1) o avisa (6) también cumple: nunca se rebaja
    aceptar: { 2: [1, 6] }
  };

  // m(id, nivel, crit, [título, qué hace, qué puede romper] es, ídem en, ops, extra)
  const m = (id, nivel, crit, es, en, ops, extra) => Object.assign({
    id, nivel, crit,
    es: { titulo: es[0], desc: es[1], impacto: es[2] },
    en: { titulo: en[0], desc: en[1], impacto: en[2] },
    ops
  }, extra);

  const CATEGORIAS = [
    { id: 'cuentas', es: 'Cuentas y contraseñas', en: 'Accounts and passwords', medidas: [
      m('bloqueo-cuenta', 'basico', 'Alta',
        ['Bloquear la cuenta tras varios fallos', 'Bloquea la cuenta 15 minutos cuando se falla la contraseña varias veces seguidas. Frena la fuerza bruta.', 'Quien se equivoque varias veces tendrá que esperar 15 minutos.'],
        ['Lock the account after several failures', 'Locks the account for 15 minutes after several wrong passwords in a row. Slows down brute force.', 'Anyone who mistypes several times will have to wait 15 minutes.'],
        [sec('LockoutBadCount', '$p', 'le1'), sec('ResetLockoutCount', 15, 'ge'), sec('LockoutDuration', 15, 'ge', [-1])],
        { param: { def: 10, es: 'Intentos', en: 'Attempts', opciones: [{ v: 5, es: '5', en: '5' }, { v: 10, es: '10', en: '10' }] } }),
      m('contrasenas', 'basico', 'Alta',
        ['Exigir contraseñas robustas', 'Fija una longitud mínima, exige complejidad y recuerda las 24 últimas para que no se repitan.', 'Solo afecta a las contraseñas nuevas: las actuales siguen valiendo hasta que se cambien.'],
        ['Require strong passwords', 'Sets a minimum length, requires complexity and remembers the last 24 so they are not reused.', 'Only affects new passwords: current ones keep working until they are changed.'],
        [sec('MinimumPasswordLength', '$p', 'ge'), sec('PasswordComplexity', 1, 'eq'), sec('PasswordHistorySize', 24, 'ge')],
        { param: { def: 12, es: 'Longitud mínima', en: 'Minimum length', opciones: [{ v: 12, es: '12', en: '12' }, { v: 14, es: '14', en: '14' }] } }),
      m('invitado', 'basico', 'Alta',
        ['Cerrar el paso a invitados y contraseñas vacías', 'Desactiva la cuenta de invitado y limita las cuentas sin contraseña al inicio de sesión en la propia consola.', 'Ninguno en un uso normal.'],
        ['Shut out guests and blank passwords', 'Disables the guest account and limits accounts without a password to console logon.', 'None in normal use.'],
        [{ k: 'guest', name: '501' }, reg(LSA, 'LimitBlankPasswordUse', 1)]),
      m('uac', 'basico', 'Alta',
        ['Control de cuentas de usuario al máximo', 'Pide confirmación en el escritorio seguro cada vez que un programa quiere permisos de administrador.', 'Aparecen más avisos al instalar programas o cambiar ajustes.'],
        ['User Account Control at its highest', 'Asks for confirmation on the secure desktop whenever a program wants administrator rights.', 'More prompts when installing programs or changing settings.'],
        [reg(POLSYS, 'EnableLUA', 1), reg(POLSYS, 'ConsentPromptBehaviorAdmin', 2, { ok: [1] }), reg(POLSYS, 'PromptOnSecureDesktop', 1)],
        { reinicio: true }),
      m('inactividad', 'aula', 'Media',
        ['Bloquear la pantalla por inactividad', 'Bloquea la sesión cuando nadie usa el equipo durante un tiempo.', 'Puede molestar en presentaciones largas o equipos que muestran información sin que nadie los toque.'],
        ['Lock the screen when idle', 'Locks the session when nobody uses the computer for a while.', 'May be annoying in long presentations or on unattended displays.'],
        [reg(POLSYS, 'InactivityTimeoutSecs', '$p', { cmp: 'le1' })],
        { reinicio: true, param: { def: 900, es: 'Tiempo', en: 'Time', opciones: [{ v: 300, es: '5 min', en: '5 min' }, { v: 600, es: '10 min', en: '10 min' }, { v: 900, es: '15 min', en: '15 min' }] } }),
      m('wdigest', 'basico', 'Alta',
        ['No guardar contraseñas en claro en memoria', 'Impide que WDigest deje la contraseña legible en la memoria de LSASS. Es lo normal en Windows 11: la medida corrige el equipo si alguien lo cambió.', 'Ninguno en un uso normal.'],
        ['Do not keep clear-text passwords in memory', 'Stops WDigest from leaving the password readable in LSASS memory. This is the Windows 11 default: the measure fixes the computer if someone changed it.', 'None in normal use.'],
        [reg('SYSTEM\\CurrentControlSet\\Control\\SecurityProviders\\WDigest', 'UseLogonCredential', 0, { ausenteOk: true })]),
      m('lsa-protegido', 'aula', 'Alta',
        ['Proteger el proceso LSASS', 'Ejecuta LSASS como proceso protegido para dificultar el robo de credenciales. Se activa sin bloqueo UEFI, así que se puede deshacer.', 'Pueden dejar de cargar complementos de autenticación antiguos: algunos lectores de tarjetas o VPN.'],
        ['Protect the LSASS process', 'Runs LSASS as a protected process to make credential theft harder. Enabled without a UEFI lock, so it can be undone.', 'Old authentication plug-ins may stop loading: some smart card readers or VPNs.'],
        [reg(LSA, 'RunAsPPL', 2, { ok: [1] })], { reinicio: true }),
      m('ntlm', 'aula', 'Alta',
        ['Usar solo NTLMv2', 'Rechaza LM y NTLMv1, que se rompen con facilidad, y no guarda el hash LM.', 'Un NAS, impresora o equipo muy antiguo puede dejar de aceptar la conexión.'],
        ['Use NTLMv2 only', 'Rejects LM and NTLMv1, which are easy to break, and does not store the LM hash.', 'A very old NAS, printer or computer may stop accepting the connection.'],
        [reg(LSA, 'LmCompatibilityLevel', 5), reg(LSA, 'NoLMHash', 1)], { acceso: true }),
      m('anonimos', 'aula', 'Media',
        ['Limitar las consultas anónimas', 'Impide listar cuentas y recursos compartidos sin identificarse.', 'Algún programa antiguo que explora la red sin credenciales puede dejar de ver el equipo.'],
        ['Restrict anonymous queries', 'Prevents listing accounts and shares without signing in.', 'Some old programs that browse the network without credentials may stop seeing the computer.'],
        [reg(LSA, 'RestrictAnonymousSAM', 1), reg(LSA, 'RestrictAnonymous', 1), reg(LSA, 'EveryoneIncludesAnonymous', 0),
          reg(SRV + 'LanmanServer\\Parameters', 'RestrictNullSessAccess', 1, { ausenteOk: true })])
    ] },
    { id: 'red', es: 'Red y acceso remoto', en: 'Network and remote access', medidas: [
      m('cortafuegos', 'basico', 'Alta',
        ['Cortafuegos activo en todos los perfiles', 'Activa el cortafuegos en las redes de dominio, privadas y públicas, y bloquea las conexiones entrantes que no tengan una regla.', 'Un servicio que funcionaba con el cortafuegos apagado necesitará su propia regla. Las reglas que ya existen se conservan.'],
        ['Firewall on in every profile', 'Turns the firewall on for domain, private and public networks and blocks inbound connections without a rule.', 'A service that worked with the firewall off will need its own rule. Existing rules are kept.'],
        ['Domain', 'Private', 'Public'].map(name => ({ k: 'fw', name })), { acceso: true }),
      m('smb1', 'basico', 'Alta',
        ['Desactivar SMBv1', 'Quita el protocolo de archivos compartidos que aprovechó WannaCry.', 'Los NAS, escáneres e impresoras que solo hablan SMBv1 dejarán de conectar.'],
        ['Disable SMBv1', 'Removes the file sharing protocol exploited by WannaCry.', 'NAS devices, scanners and printers that only speak SMBv1 will stop connecting.'],
        [reg(SRV + 'LanmanServer\\Parameters', 'SMB1', 0, { ausenteOk: true }),
          { k: 'feature', name: 'SMB1Protocol-Client' }, { k: 'feature', name: 'SMB1Protocol-Server' }, { k: 'feature', name: 'SMB1Protocol' }],
        { reinicio: true, acceso: true }),
      m('smb-firma', 'aula', 'Alta',
        ['Exigir firma SMB y rechazar invitados', 'Obliga a firmar el tráfico de carpetas compartidas, para que no se pueda alterar ni retransmitir, y no entra como invitado.', 'No se podrá entrar en carpetas o NAS que no pidan usuario y contraseña o que no admitan firma.'],
        ['Require SMB signing and refuse guests', 'Forces shared folder traffic to be signed so it cannot be altered or relayed, and refuses guest access.', 'Folders or NAS devices without user and password, or without signing support, will not open.'],
        [reg(SRV + 'LanmanServer\\Parameters', 'RequireSecuritySignature', 1), reg(SRV + 'LanmanWorkstation\\Parameters', 'RequireSecuritySignature', 1),
          reg(POL + 'Windows\\LanmanWorkstation', 'AllowInsecureGuestAuth', 0)],
        { reinicio: true, acceso: true }),
      m('llmnr', 'basico', 'Alta',
        ['Desactivar LLMNR', 'Evita que el equipo pregunte nombres a toda la red, algo que se aprovecha para capturar credenciales.', 'En redes sin DNS propio quizá haya que usar la IP en lugar del nombre de un equipo.'],
        ['Disable LLMNR', 'Stops the computer from asking the whole network for names, which is abused to capture credentials.', 'On networks without their own DNS you may need the IP instead of a computer name.'],
        [reg(POL + 'Windows NT\\DNSClient', 'EnableMulticast', 0)]),
      m('netbios', 'aula', 'Media',
        ['Desactivar NetBIOS sobre TCP/IP', 'Cierra el otro sistema antiguo de nombres que permite suplantar equipos en la red local.', 'Los programas y equipos muy antiguos pueden dejar de encontrarse por nombre.'],
        ['Disable NetBIOS over TCP/IP', 'Closes the other legacy naming system that allows spoofing on the local network.', 'Very old programs and computers may stop finding each other by name.'],
        [reg(SRV + 'NetBT\\Parameters\\Interfaces\\*', 'NetbiosOptions', 2)], { reinicio: true }),
      m('mdns', 'estricto', 'Baja',
        ['Desactivar mDNS', 'Apaga en el cliente DNS de Windows el descubrimiento de dispositivos por multidifusión.', 'Puede fallar la detección automática de impresoras, televisores y altavoces de la red.'],
        ['Disable mDNS', 'Turns off multicast device discovery in the Windows DNS client.', 'Automatic discovery of printers, TVs and speakers on the network may fail.'],
        [reg(SRV + 'Dnscache\\Parameters', 'EnableMDNS', 0)], { reinicio: true }),
      m('rdp-seguro', 'basico', 'Alta',
        ['Proteger el Escritorio remoto', 'Si se usa Escritorio remoto, exige identificarse antes de abrir la sesión y cifrado alto. También desactiva la Asistencia remota. No enciende ni apaga el Escritorio remoto.', 'Los clientes de Escritorio remoto muy antiguos no podrán conectar.'],
        ['Protect Remote Desktop', 'If Remote Desktop is used, requires signing in before the session opens and high encryption. Also disables Remote Assistance. It does not turn Remote Desktop on or off.', 'Very old Remote Desktop clients will not be able to connect.'],
        [reg(TS + '\\WinStations\\RDP-Tcp', 'UserAuthentication', 1), reg(TS + '\\WinStations\\RDP-Tcp', 'SecurityLayer', 2),
          reg(TS + '\\WinStations\\RDP-Tcp', 'MinEncryptionLevel', 3, { cmp: 'ge' }), reg('SYSTEM\\CurrentControlSet\\Control\\Remote Assistance', 'fAllowToGetHelp', 0)]),
      m('rdp-apagado', 'estricto', 'Alta',
        ['Apagar el Escritorio remoto', 'No acepta conexiones de Escritorio remoto.', 'Si administras el equipo a distancia, perderás ese acceso. El script se salta esta medida si lo ejecutas desde una sesión remota.'],
        ['Turn Remote Desktop off', 'Refuses Remote Desktop connections.', 'If you manage the computer remotely you will lose that access. The script skips this measure when run from a remote session.'],
        [reg(TS, 'fDenyTSConnections', 1)], { acceso: true, noEnRemoto: true }),
      m('tls-antiguo', 'aula', 'Media',
        ['Desactivar TLS 1.0 y 1.1', 'Impide usar versiones de TLS retiradas en los programas que emplean el cifrado de Windows.', 'Programas o webs internas muy antiguos pueden dejar de conectar.'],
        ['Disable TLS 1.0 and 1.1', 'Prevents retired TLS versions in programs that use Windows cryptography.', 'Very old programs or internal sites may stop connecting.'],
        tlsOps, { reinicio: true })
    ] },
    { id: 'registro', es: 'Auditoría y registros', en: 'Auditing and logs', medidas: [
      m('auditoria', 'basico', 'Alta',
        ['Registrar inicios de sesión y cambios de cuentas', 'Anota en el registro de seguridad los accesos, los bloqueos y los cambios en usuarios, grupos y auditoría.', 'El registro de seguridad crece más deprisa.'],
        ['Log sign-ins and account changes', 'Records sign-ins, lockouts and changes to users, groups and auditing in the Security log.', 'The Security log grows faster.'],
        [reg(LSA, 'SCENoApplyLegacyAuditPolicy', 1), audit('0CCE9215', 3), audit('0CCE9217', 2), audit('0CCE921B', 1), audit('0CCE923F', 3),
          audit('0CCE9235', 3), audit('0CCE9237', 1), audit('0CCE922F', 1)]),
      m('procesos', 'aula', 'Media',
        ['Registrar los programas que se ejecutan', 'Anota cada proceso nuevo con su línea de comandos (evento 4688).', 'Si alguien escribe una contraseña en un comando, quedará en el registro.'],
        ['Log the programs that run', 'Records each new process with its command line (event 4688).', 'If someone types a password in a command, it will stay in the log.'],
        [reg(LSA, 'SCENoApplyLegacyAuditPolicy', 1), audit('0CCE922B', 1), reg(POLSYS + '\\Audit', 'ProcessCreationIncludeCmdLine_Enabled', 1)]),
      m('ps-registro', 'basico', 'Alta',
        ['Registrar los scripts de PowerShell', 'Guarda el contenido de los bloques de PowerShell que se ejecutan (evento 4104).', 'Las contraseñas escritas dentro de un script quedarán en el registro.'],
        ['Log PowerShell scripts', 'Stores the content of the PowerShell blocks that run (event 4104).', 'Passwords written inside a script will stay in the log.'],
        [reg(POL + 'Windows\\PowerShell\\ScriptBlockLogging', 'EnableScriptBlockLogging', 1)]),
      m('tamano-registros', 'basico', 'Media',
        ['Ampliar los registros de eventos', 'Reserva al menos 192 MB para Seguridad y 32 MB para Sistema y Aplicación, para no perder los eventos antiguos tan pronto.', 'Ocupa como mucho unos 256 MB de disco.'],
        ['Enlarge the event logs', 'Reserves at least 192 MB for Security and 32 MB for System and Application so old events last longer.', 'Uses about 256 MB of disk at most.'],
        [reg(SRV + 'EventLog\\Security', 'MaxSize', 201326592, { cmp: 'ge' }), reg(SRV + 'EventLog\\System', 'MaxSize', 33554432, { cmp: 'ge' }),
          reg(SRV + 'EventLog\\Application', 'MaxSize', 33554432, { cmp: 'ge' })], { reinicio: true })
    ] },
    { id: 'sistema', es: 'Sistema y aplicaciones', en: 'System and applications', medidas: [
      m('autorun', 'basico', 'Media',
        ['Desactivar la reproducción automática', 'No ejecuta nada por su cuenta al conectar un USB o un disco.', 'Habrá que abrir el USB a mano desde el Explorador.'],
        ['Disable AutoPlay and AutoRun', 'Runs nothing on its own when a USB drive or disc is connected.', 'You will have to open the USB drive from File Explorer.'],
        [reg(EXPL, 'NoDriveTypeAutoRun', 255), reg(EXPL, 'NoAutorun', 1), reg(POL + 'Windows\\Explorer', 'NoAutoplayfornonVolume', 1)]),
      m('smartscreen', 'basico', 'Alta',
        ['Activar SmartScreen', 'Avisa antes de abrir programas descargados que Microsoft no reconoce.', 'Los programas poco conocidos muestran un aviso, que se puede aceptar.'],
        ['Turn SmartScreen on', 'Warns before opening downloaded programs Microsoft does not recognise.', 'Little-known programs show a warning, which can be accepted.'],
        [reg(POL + 'Windows\\System', 'EnableSmartScreen', 1), reg(POL + 'Windows\\System', 'ShellSmartScreenLevel', 'Warn', { tipo: 'String', ok: ['Block'] })]),
      m('msi-elevado', 'basico', 'Alta',
        ['No instalar MSI con privilegios elevados', 'Quita la directiva que permite a cualquier usuario instalar paquetes como SYSTEM.', 'Ninguno, salvo que se use a propósito para que los usuarios instalen programas.'],
        ['Do not install MSI packages elevated', 'Removes the policy that lets any user install packages as SYSTEM.', 'None, unless it is used on purpose to let users install programs.'],
        [reg(POL + 'Windows\\Installer', 'AlwaysInstallElevated', 0, { ausenteOk: true })]),
      m('registro-remoto', 'basico', 'Media',
        ['Desactivar el Registro remoto', 'Impide leer o cambiar el Registro desde otro equipo.', 'Algunas herramientas de inventario lo necesitan.'],
        ['Disable Remote Registry', 'Prevents reading or changing the Registry from another computer.', 'Some inventory tools need it.'],
        [{ k: 'svc', name: 'RemoteRegistry' }]),
      m('actualizaciones', 'basico', 'Alta',
        ['No bloquear las actualizaciones automáticas', 'Corrige la directiva que apaga Windows Update, si alguien la activó.', 'El equipo volverá a descargar e instalar actualizaciones.'],
        ['Do not block automatic updates', 'Fixes the policy that turns Windows Update off, if someone enabled it.', 'The computer will download and install updates again.'],
        [reg(POL + 'Windows\\WindowsUpdate\\AU', 'NoAutoUpdate', 0, { ausenteOk: true })])
    ] },
    { id: 'defender', es: 'Microsoft Defender', en: 'Microsoft Defender', medidas: [
      m('defender-nube', 'basico', 'Alta',
        ['Protección en la nube y programas no deseados', 'Activa la protección en la nube, el envío automático de muestras seguras y el bloqueo de programas potencialmente no deseados.', 'Se envían a Microsoft muestras de archivos sospechosos. Puede bloquear algunas utilidades gratuitas con publicidad.'],
        ['Cloud protection and unwanted apps', 'Turns on cloud protection, automatic submission of safe samples and blocking of potentially unwanted apps.', 'Samples of suspicious files are sent to Microsoft. It may block some ad-supported free tools.'],
        [mp('MAPSReporting', 2, [1]), mp('SubmitSamplesConsent', 1, [3]), mp('PUAProtection', 1)]),
      m('defender-red', 'aula', 'Alta',
        ['Protección de red', 'Bloquea en cualquier programa las conexiones a sitios maliciosos conocidos.', 'Puede bloquear laboratorios de ciberseguridad o webs mal clasificadas.'],
        ['Network protection', 'Blocks connections to known malicious sites from any program.', 'It may block cybersecurity labs or misclassified sites.'],
        [mp('EnableNetworkProtection', '$p')], { param: MODO_ASR }),
      m('asr-base', 'aula', 'Alta',
        ['Reglas ASR de protección estándar', 'Impide robar credenciales de LSASS, aprovechar controladores vulnerables y quedarse en el equipo mediante WMI.', 'Son las tres reglas que Microsoft considera de menor impacto. Alguna herramienta de administración puede verse afectada.'],
        ['Standard protection ASR rules', 'Stops LSASS credential theft, abuse of vulnerable drivers and persistence through WMI.', 'These are the three rules Microsoft considers lowest impact. Some management tools may be affected.'],
        ['9e6c4e1f-7d60-472f-ba1a-a39ef669e4b2', '56a863a9-875e-4185-98a7-b882c64b5ce5', 'e6db77e5-3df2-4cf1-b95a-636979351e5b'].map(asr), { param: MODO_ASR }),
      m('asr-office', 'estricto', 'Alta',
        ['Reglas ASR para Office, correo y scripts', 'Impide que Office cree procesos o ejecutables, y bloquea scripts ofuscados y ejecutables que llegan por correo.', 'Las macros y complementos de empresa pueden fallar. Conviene empezar en «Solo auditar».'],
        ['ASR rules for Office, mail and scripts', 'Stops Office from creating processes or executables, and blocks obfuscated scripts and executables received by email.', 'Business macros and add-ins may fail. Starting with "Audit only" is advisable.'],
        ['d4f940ab-401b-4efc-aadc-ad5f3c50688a', '3b576869-a4ec-4529-8536-b80a7769e899', '75668c1f-73b5-4cf0-bb93-3ecf5cb7cc84',
          '92e97fa1-2edf-4476-bdd6-9dd0b4dddc7b', '5beb7efe-fd9a-4556-801d-275e5ffc04cc', 'be9ba2d9-53ea-4cdc-84e5-9b1eeee46550'].map(asr),
        { param: Object.assign({}, MODO_ASR, { def: 2 }) })
    ] }
  ];

  const NIVELES = ['basico', 'aula', 'estricto'];
  const api = { CATEGORIAS, NIVELES, MEDIDAS: CATEGORIAS.flatMap(c => c.medidas) };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.GH_DATOS = api;
})(typeof window !== 'undefined' ? window : globalThis);
