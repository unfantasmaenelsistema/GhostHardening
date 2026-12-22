// GhostHardening · convierte una configuración en el texto del script (sin DOM)
// Al script solo llegan datos del catálogo: nada de lo que haya en un JSON importado se copia tal cual.
(function (root) {
  'use strict';
  const enNode = typeof module !== 'undefined' && module.exports;
  const { MEDIDAS, NIVELES } = enNode ? require('./data.js') : root.GH_DATOS;
  const MOTOR = enNode ? require('./motor.js') : root.GH_MOTOR;
  const VERSION = '0.1.0';
  const IDIOMAS = ['es', 'en'];

  const porId = new Map(MEDIDAS.map(m => [m.id, m]));

  function perfil(nivel) {
    const tope = NIVELES.indexOf(nivel);
    if (tope < 0) throw new Error('Perfil desconocido: ' + nivel);
    const medidas = {};
    for (const m of MEDIDAS) if (NIVELES.indexOf(m.nivel) <= tope) medidas[m.id] = m.param ? m.param.def : true;
    return { formato: 1, destino: 'win11', perfil: nivel, medidas };
  }

  // Devuelve una configuración limpia o lanza un error; ignora los ids que ya no existan
  function validar(c) {
    if (!c || typeof c !== 'object' || c.formato !== 1 || c.destino !== 'win11' || !c.medidas || typeof c.medidas !== 'object') throw new Error('formato');
    const medidas = {}, ignoradas = [];
    for (const id of Object.keys(c.medidas)) {
      const m = porId.get(id);
      if (!m || c.medidas[id] === false) { if (!m) ignoradas.push(id); continue; }
      medidas[id] = !m.param ? true : m.param.opciones.some(o => o.v === c.medidas[id]) ? c.medidas[id] : m.param.def;
    }
    return { config: { formato: 1, destino: 'win11', perfil: NIVELES.includes(c.perfil) ? c.perfil : 'personalizado', medidas }, ignoradas };
  }

  // Perfil al que equivale la selección, o 'personalizado'
  function nombrePerfil(medidas) {
    for (const n of NIVELES) {
      const p = perfil(n).medidas, a = Object.keys(p);
      if (a.length === Object.keys(medidas).length && a.every(id => p[id] === medidas[id])) return n;
    }
    return 'personalizado';
  }

  // PowerShell trata las comillas tipográficas como comillas simples: también hay que duplicarlas
  const cad = s => "'" + String(s).replace(/['\u2018\u2019\u201A\u201B]/g, '$&$&') + "'";
  const val = v => typeof v === 'number' ? String(v) : typeof v === 'boolean' ? (v ? '$true' : '$false') : cad(v);

  function opPS(op, m, elegido) {
    const conParam = op.value === '$p';
    const value = conParam ? elegido : op.value;
    const ok = (op.ok || []).concat(conParam && m.param.aceptar && m.param.aceptar[elegido] || []);
    const p = ['K = ' + cad(op.k)];
    if (op.path) p.push('Path = ' + cad(op.path));
    p.push('Name = ' + cad(op.name));
    if (op.tipo) p.push('Tipo = ' + cad(op.tipo));
    if (value !== undefined) p.push('Value = ' + val(value));
    if (op.cmp && op.cmp !== 'eq') p.push('Cmp = ' + cad(op.cmp));
    if (ok.length) p.push('Ok = @(' + ok.map(val).join(', ') + ')');
    if (op.ausenteOk) p.push('AusenteOk = $true');
    return '@{ ' + p.join('; ') + ' }';
  }

  function nombreFichero(perfilNombre) { return 'GhostHardening-win11-' + perfilNombre + '.ps1'; }

  function generar(config, idioma) {
    const c = validar(config).config;
    const lang = IDIOMAS.includes(idioma) ? idioma : 'es';
    const elegidas = MEDIDAS.filter(m => m.id in c.medidas);
    if (!elegidas.length) throw new Error('vacio');
    const nombre = nombrePerfil(c.medidas);
    const bloque = elegidas.map(m => {
      const cab = ['Id = ' + cad(m.id), 'Titulo = ' + cad(m[lang].titulo)];
      if (m.reinicio) cab.push('Reinicio = $true');
      if (m.noEnRemoto) cab.push('NoEnRemoto = $true');
      return '    # ' + m[lang].desc + '\n    @{ ' + cab.join('; ') + '; Ops = @(\n' +
        m.ops.map(o => '            ' + opPS(o, m, c.medidas[m.id])).join('\n') + '\n        ) }';
    }).join('\n');
    const sust = { VERSION, PERFIL: nombre, TOTAL: String(elegidas.length), FICHERO: nombreFichero(nombre), IDIOMA: lang, MEDIDAS: bloque };
    const texto = MOTOR.replace(/__([A-Z]+)__/g, (t, k) => k in sust ? sust[k] : t);
    // Windows PowerShell 5.1 necesita BOM para leer UTF-8, y CRLF es lo normal en Windows
    return { nombre: sust.FICHERO, texto: '\uFEFF' + texto.replace(/\r?\n/g, '\r\n'), total: elegidas.length };
  }

  const api = { VERSION, perfil, validar, nombrePerfil, generar };
  if (enNode) module.exports = api; else root.GH_GENERADOR = api;
})(typeof window !== 'undefined' ? window : globalThis);
