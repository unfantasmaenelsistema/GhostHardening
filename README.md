# GhostHardening

Generador web de scripts de PowerShell para bastionar **Windows 11** (equipo suelto). Se eligen las medidas en el navegador y se descarga un único `.ps1` que audita, aplica, verifica y deshace los cambios. No hay servidor: nada sale del equipo.

**Web:** https://unfantasmaenelsistema.github.io/GhostHardening/

Por [Un Fantasma en el Sistema](https://www.unfantasmaenelsistema.com).

## El script

| Modo | Qué hace |
|---|---|
| `-Modo Auditar` (por defecto) | Comprueba cada medida. No cambia nada. Sin permisos de administrador, algunas salen como «No comprobable» |
| `-Modo Aplicar -Simular` | Enseña lo que cambiaría |
| `-Modo Aplicar` | Guarda una copia de los valores anteriores y aplica solo lo que no cumple |
| `-Modo Verificar` | Como auditar, pero termina con código 2 si algo no cumple o no se puede comprobar |
| `-Modo Restaurar` | Deshace la última aplicación (`-Copia nombre.json` para otra) |

Otros parámetros: `-SinPreguntar`, `-Informes carpeta`, `-SinInforme`, `-Forzar` (otro Windows distinto del previsto; nunca en un controlador de dominio).

- Nunca rebaja un valor que ya sea más estricto.
- La copia se escribe entera antes del primer cambio, en `%ProgramData%\GhostHardening`, donde solo escriben administradores.
- Tras aplicar y tras restaurar se vuelve a leer cada valor.
- Deja un informe HTML junto al script.

## Desarrollo

| Fichero | Contenido |
|---|---|
| `data.js` | Catálogo de medidas (ES/EN), perfiles y ajustes |
| `motor/motor.ps1` | Motor del script. Tras editarlo: `node build.js` |
| `motor.js` | Generado a partir del anterior. No editar |
| `generador.js` | Convierte la selección en el script |
| `app.js`, `index.html`, `styles.css` | Interfaz |

```
node --test "tests/*.test.js"
powershell -ExecutionPolicy Bypass -File tests\motor.test.ps1
```

`motor.test.ps1` no toca la configuración del equipo: desvía el registro a `HKCU` y simula `secedit`, `auditpol`, Defender, el cortafuegos, los servicios y los usuarios. Por eso, cada cambio del motor hay que repetirlo también en una máquina virtual.

### Pruebas en máquina virtual

- **Windows Server 2022 (22/12/2026, con `-Forzar`, perfil estricto):** 31/31 medidas aplicadas, comprobadas tras reiniciar y restauradas sin diferencias en la configuración, incluido SMBv1 activado de partida.
- **Windows 11 Enterprise 26H2 en español (compilación 26300, 22/12/2026, perfil estricto):** 31/31 medidas aplicadas con la protección contra alteraciones de Defender activa, comprobadas tras reiniciar y restauradas sin diferencias atribuibles al script. Comprobados en funcionamiento: bloqueo de cuenta, longitud de contraseña, LSASS protegido, SMBv1 desactivado, acceso SMB local con firma y eventos 4625, 4688, 4104 y 4740.
- **Sin comprobar en funcionamiento** (solo que el ajuste queda puesto): reglas ASR, protección de red, TLS, LLMNR, NetBIOS y mDNS, y la compatibilidad con equipos antiguos reales.

## Aviso

Proyecto independiente, sin relación con Microsoft. Windows y Microsoft Defender son marcas de Microsoft.
