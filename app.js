(function () {
  'use strict';
  const { CATEGORIAS, MEDIDAS, NIVELES } = window.GH_DATOS, G = window.GH_GENERADOR;
  const $ = id => document.getElementById(id);
  const leer = (k, d) => { try { return JSON.parse(localStorage.getItem(k)) ?? d; } catch { return d; } };
  const guardar = (k, v) => { try { localStorage.setItem(k, typeof v === 'string' ? v : JSON.stringify(v)); } catch { /* sin almacenamiento */ } };

  const TXT = {
    es: {
      h1: 'Refuerza Windows 11 con un script que se puede deshacer',
      intro: 'Elige las medidas y descarga un único archivo de PowerShell. Primero revisa el equipo sin cambiar nada; cuando lo apliques, guarda antes los valores que va a tocar. El script se genera en tu navegador: no se envía nada.',
      destino: '1. Equipo de destino', win11: 'Windows 11, equipo suelto.', destinoNota: 'Windows Server y los equipos de dominio llegarán en otra versión.',
      perfilT: '2. Punto de partida', medidasT: '3. Medidas', buscar: 'Buscar medida', sinResultados: 'Ninguna medida coincide con la búsqueda.',
      basico: 'Básico', basicoD: 'Para cualquier equipo. Lo que protege sin estorbar.', aula: 'Aula o empresa', aulaD: 'Añade medidas que pueden afectar a equipos o programas antiguos.',
      estricto: 'Estricto', estrictoD: 'Añade medidas que quitan funciones, como el Escritorio remoto.', personalizado: 'Personalizado',
      nMedidas: n => n + (n === 1 ? ' medida' : ' medidas'), rompe: 'Qué puede cambiar: ', cambios: 'Ajustes que revisa',
      Alta: 'Prioridad alta', Media: 'Prioridad media', Baja: 'Prioridad baja', acceso: 'Puede cortar conexiones', reinicio: 'Necesita reiniciar',
      elegidas: n => n + (n === 1 ? ' medida elegida' : ' medidas elegidas'), nAcceso: n => n + (n === 1 ? ' puede' : ' pueden') + ' cortar conexiones',
      descargar: 'Descargar script', ver: 'Ver script', exportar: 'Guardar selección', importar: 'Abrir selección', copiar: 'Copiar', cerrar: 'Cerrar', copiado: 'Copiado',
      independiente: 'Proyecto independiente, sin relación con Microsoft. Windows y Microsoft Defender son marcas de Microsoft.',
      bajado: 'Descargado. SHA-256: ', importada: n => 'Selección abierta: ' + n + (n === 1 ? ' medida.' : ' medidas.'), ignoradas: n => ' No se reconocen ' + n + ' y se han descartado.',
      malJson: 'Ese archivo no es una selección de GhostHardening.', vacio: 'Elige al menos una medida.',
      usoT: '4. Usar el script',
      pasos: [
        ['Ábrelo con el Bloc de notas y léelo. Es texto normal y explica cada medida.'],
        ['Abre PowerShell como administrador en la carpeta donde lo has guardado y desbloquea este archivo, porque Windows marca lo que viene de internet:', f => `Unblock-File .\\${f}`],
        ['Permite scripts locales solo en esta ventana. Al cerrarla, todo queda como estaba:', () => 'Set-ExecutionPolicy -Scope Process RemoteSigned'],
        ['Audita. No cambia nada y deja un informe junto al script:', f => `.\\${f}`],
        ['Mira qué cambiaría y, si estás conforme, aplícalo:', f => `.\\${f} -Modo Aplicar -Simular\n.\\${f} -Modo Aplicar`],
        ['Reinicia y comprueba el resultado. Si algo deja de funcionar, deshazlo:', f => `.\\${f} -Modo Verificar\n.\\${f} -Modo Restaurar`]
      ],
      aviso: 'Pruébalo antes en una máquina virtual o en un equipo que no sea crítico, y úsalo solo en equipos que administres. Cumplir estas medidas reduce riesgos, pero no hace invulnerable al equipo.',
      claro: 'Tema claro', oscuro: 'Tema oscuro'
    },
    en: {
      h1: 'Harden Windows 11 with a script you can undo',
      intro: 'Choose the measures and download a single PowerShell file. It first checks the computer without changing anything; when you apply it, it saves the values it is about to touch. The script is generated in your browser: nothing is sent.',
      destino: '1. Target computer', win11: 'Windows 11, standalone.', destinoNota: 'Windows Server and domain computers will come in another version.',
      perfilT: '2. Starting point', medidasT: '3. Measures', buscar: 'Search measures', sinResultados: 'No measure matches your search.',
      basico: 'Basic', basicoD: 'For any computer. Protects without getting in the way.', aula: 'Classroom or business', aulaD: 'Adds measures that may affect old computers or programs.',
      estricto: 'Strict', estrictoD: 'Adds measures that remove features, such as Remote Desktop.', personalizado: 'Custom',
      nMedidas: n => n + (n === 1 ? ' measure' : ' measures'), rompe: 'What may change: ', cambios: 'Settings it checks',
      Alta: 'High priority', Media: 'Medium priority', Baja: 'Low priority', acceso: 'May cut connections', reinicio: 'Needs a restart',
      elegidas: n => n + (n === 1 ? ' measure selected' : ' measures selected'), nAcceso: n => n + ' may cut connections',
      descargar: 'Download script', ver: 'View script', exportar: 'Save selection', importar: 'Open selection', copiar: 'Copy', cerrar: 'Close', copiado: 'Copied',
      independiente: 'Independent project, not affiliated with Microsoft. Windows and Microsoft Defender are trademarks of Microsoft.',
      bajado: 'Downloaded. SHA-256: ', importada: n => 'Selection opened: ' + n + (n === 1 ? ' measure.' : ' measures.'), ignoradas: n => ' ' + n + ' not recognised and discarded.',
      malJson: 'That file is not a GhostHardening selection.', vacio: 'Choose at least one measure.',
      usoT: '4. Use the script',
      pasos: [
        ['Open it in Notepad and read it. It is plain text and explains each measure.'],
        ['Open PowerShell as administrator in the folder where you saved it and unblock this file, because Windows marks what comes from the internet:', f => `Unblock-File .\\${f}`],
        ['Allow local scripts in this window only. Everything goes back when you close it:', () => 'Set-ExecutionPolicy -Scope Process RemoteSigned'],
        ['Audit. It changes nothing and leaves a report next to the script:', f => `.\\${f}`],
        ['See what it would change and, if you agree, apply it:', f => `.\\${f} -Modo Aplicar -Simular\n.\\${f} -Modo Aplicar`],
        ['Restart and check the result. If something stops working, undo it:', f => `.\\${f} -Modo Verificar\n.\\${f} -Modo Restaurar`]
      ],
      aviso: 'Try it first in a virtual machine or a non-critical computer, and only use it on computers you manage. Meeting these measures reduces risk but does not make the computer invulnerable.',
      claro: 'Light theme', oscuro: 'Dark theme'
    }
  };

  let idioma = leer('gh_lang', (navigator.language || 'es').startsWith('es') ? 'es' : 'en');
  if (!TXT[idioma]) idioma = 'es';
  let medidas;
  try { medidas = G.validar(leer('gh_config', null)).config.medidas; } catch { medidas = G.perfil('basico').medidas; }

  const el = (tag, props, ...hijos) => { const e = Object.assign(document.createElement(tag), props); e.append(...hijos.filter(h => h != null)); return e; };
  const t = () => TXT[idioma];
  const config = () => ({ formato: 1, destino: 'win11', perfil: G.nombrePerfil(medidas), medidas });

  function mensaje(texto, error) { $('mensaje').textContent = texto; $('mensaje').className = error ? 'error' : ''; }

  function describir(op, m) {
    const v = op.value === '$p' ? m.param.opciones.find(o => o.v === (medidas[m.id] ?? m.param.def))[idioma] : op.value;
    const n = { reg: `HKLM\\${op.path}\\${op.name}`, svc: op.name, fw: `Firewall ${op.name}`, guest: 'RID 501', mp: `Defender ${op.name}`, asr: `ASR ${op.name}`, audit: `auditpol ${op.name}` }[op.k] || op.name;
    const s = { svc: 'Disabled', feature: 'Disabled', guest: 'Disabled', fw: 'On, Inbound = Block' }[op.k] ?? ({ ge: '≥ ', le1: '1–' }[op.cmp] || '= ') + v;
    return el('li', {}, el('code', { textContent: `${n}  ${s}` }));
  }

  function pintarMedidas() {
    const L = t(), abiertas = new Set([...document.querySelectorAll('.medida details[open]')].map(d => d.closest('.medida').dataset.id));
    $('medidas').replaceChildren(...CATEGORIAS.map(c => el('div', { className: 'categoria' }, el('h3', { textContent: c[idioma] }), ...c.medidas.map(m => {
      const x = m[idioma], fila = el('div', { className: 'medida' });
      fila.dataset.id = m.id;
      const chk = el('input', { type: 'checkbox', id: 'm-' + m.id, checked: m.id in medidas });
      let sel = null, opcion = null;
      if (m.param) {
        sel = el('select', { id: 'p-' + m.id }, ...m.param.opciones.map(o => el('option', { value: o.v, textContent: o[idioma] })));
        sel.value = medidas[m.id] ?? m.param.def; sel.disabled = !chk.checked;
        opcion = el('label', { className: 'opcion' }, m.param[idioma], sel);
      }
      const ajustes = el('ul', {}, ...m.ops.map(o => describir(o, m)));
      chk.onchange = () => {
        if (chk.checked) medidas[m.id] = sel ? Number(sel.value) : true; else delete medidas[m.id];
        if (sel) sel.disabled = !chk.checked;
        cambio();
      };
      if (sel) sel.onchange = () => { medidas[m.id] = Number(sel.value); ajustes.replaceChildren(...m.ops.map(o => describir(o, m))); cambio(); };
      const marcas = el('div', { className: 'marcas' }, el('span', { className: m.crit, textContent: L[m.crit] }),
        m.acceso ? el('span', { className: 'acceso', textContent: L.acceso }) : null, m.reinicio ? el('span', { textContent: L.reinicio }) : null);
      fila.append(chk, el('div', { className: 'cuerpo' }, el('label', { className: 'tit', htmlFor: chk.id, textContent: x.titulo }), el('p', { textContent: x.desc }),
        el('p', { className: 'rompe', textContent: L.rompe + x.impacto }), marcas,
        el('details', { open: abiertas.has(m.id) }, el('summary', { textContent: L.cambios }), ajustes)));
      if (opcion) fila.append(opcion);
      return fila;
    }))));
    filtrar();
  }

  function filtrar() {
    const norm = s => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase(), q = norm($('buscar').value.trim());
    let hay = 0;
    for (const c of document.querySelectorAll('.categoria')) {
      let n = 0;
      for (const f of c.querySelectorAll('.medida')) { f.hidden = !norm(f.textContent).includes(q); if (!f.hidden) n++; }
      c.hidden = !n; hay += n;
    }
    $('sinResultados').hidden = hay > 0;
  }

  function pintarEstado() {
    const L = t(), actual = G.nombrePerfil(medidas), n = Object.keys(medidas).length;
    $('perfiles').replaceChildren(...NIVELES.map(p => {
      const b = el('button', { type: 'button' }, el('b', { textContent: L[p] }), el('span', { textContent: L[p + 'D'] }), el('small', { textContent: L.nMedidas(Object.keys(G.perfil(p).medidas).length) }));
      b.dataset.perfil = p; b.setAttribute('aria-pressed', p === actual);
      b.onclick = () => { medidas = G.perfil(p).medidas; pintarMedidas(); cambio(); document.querySelector(`[data-perfil="${p}"]`).focus(); };
      return b;
    }));
    const acceso = MEDIDAS.filter(m => m.acceso && m.id in medidas).length;
    $('resumen').replaceChildren(el('b', { textContent: L.elegidas(n) }), el('small', { textContent: L[actual] + (acceso ? ' · ' + L.nAcceso(acceso) : '') }));
    for (const id of ['descargar', 'ver', 'exportar']) $(id).disabled = !n;
    const f = 'GhostHardening-win11-' + actual + '.ps1';
    $('pasos').replaceChildren(...L.pasos.map(([texto, orden]) => el('li', {}, texto, orden ? el('pre', { textContent: orden(f), tabIndex: 0 }) : null)));
  }

  function cambio() { guardar('gh_config', config()); mensaje(Object.keys(medidas).length ? '' : t().vacio, true); pintarEstado(); }

  function pintarTodo() {
    const L = t();
    document.documentElement.lang = idioma;
    document.querySelectorAll('[data-t]').forEach(e => { e.textContent = L[e.dataset.t]; });
    $('buscar').placeholder = L.buscar; $('buscar').setAttribute('aria-label', L.buscar);
    $('idioma').textContent = idioma === 'es' ? 'English' : 'Español';
    $('tema').textContent = document.documentElement.dataset.theme === 'dark' ? L.claro : L.oscuro;
    pintarMedidas(); pintarEstado();
  }

  function bajar(nombre, datos, tipo) {
    const a = el('a', { href: URL.createObjectURL(new Blob([datos], { type: tipo })), download: nombre });
    document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 10000);
  }

  $('descargar').onclick = async () => {
    const r = G.generar(config(), idioma), bytes = new TextEncoder().encode(r.texto);
    bajar(r.nombre, bytes, 'application/octet-stream');
    // crypto.subtle solo existe en contextos seguros
    if (!window.crypto?.subtle) return mensaje(r.nombre);
    const h = await crypto.subtle.digest('SHA-256', bytes);
    mensaje(t().bajado + [...new Uint8Array(h)].map(b => b.toString(16).padStart(2, '0')).join(''));
  };
  $('ver').onclick = () => { const r = G.generar(config(), idioma); $('visorTitulo').textContent = r.nombre; $('codigo').textContent = r.texto.slice(1).replace(/\r/g, ''); $('copiar').textContent = t().copiar; $('visor').showModal(); $('codigo').scrollTop = 0; };
  $('cerrar').onclick = () => $('visor').close();
  $('visor').onclick = e => { if (e.target === $('visor')) $('visor').close(); };
  $('copiar').onclick = async () => {
    try { await navigator.clipboard.writeText($('codigo').textContent); $('copiar').textContent = t().copiado; }
    catch { getSelection().selectAllChildren($('codigo')); }
  };
  $('exportar').onclick = () => bajar('GhostHardening-seleccion.json', JSON.stringify(config(), null, 2), 'application/json');
  $('importar').onclick = () => $('fichero').click();
  $('fichero').onchange = async e => {
    const f = e.target.files[0]; e.target.value = '';
    if (!f) return;
    try {
      const r = G.validar(JSON.parse(await f.text()));
      medidas = r.config.medidas; pintarMedidas(); cambio();
      const n = Object.keys(medidas).length;
      if (n) mensaje(t().importada(n) + (r.ignoradas.length ? t().ignoradas(r.ignoradas.length) : ''));
    } catch { mensaje(t().malJson, true); }
  };
  $('buscar').oninput = filtrar;
  $('idioma').onclick = () => { idioma = idioma === 'es' ? 'en' : 'es'; guardar('gh_lang', JSON.stringify(idioma)); mensaje(''); pintarTodo(); };
  $('tema').onclick = () => { const n = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark'; document.documentElement.dataset.theme = n; guardar('gh_theme', n); $('tema').textContent = n === 'dark' ? t().claro : t().oscuro; };

  pintarTodo();
})();
