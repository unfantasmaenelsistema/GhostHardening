// node --test tests/
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const { execFileSync } = require('child_process');
const { MEDIDAS, NIVELES } = require('../data.js');
const g = require('../generador.js');

test('ids únicos, textos completos en los dos idiomas y operaciones conocidas', () => {
  assert.equal(new Set(MEDIDAS.map(m => m.id)).size, MEDIDAS.length);
  for (const m of MEDIDAS) {
    assert.ok(NIVELES.includes(m.nivel) && ['Alta', 'Media', 'Baja'].includes(m.crit), m.id);
    for (const l of ['es', 'en']) for (const k of ['titulo', 'desc', 'impacto']) assert.ok(m[l][k], `${m.id} ${l}.${k}`);
    for (const o of m.ops) assert.ok(['reg', 'sec', 'audit', 'svc', 'fw', 'feature', 'guest', 'mp', 'asr'].includes(o.k), m.id);
    assert.equal(!!m.param, m.ops.some(o => o.value === '$p'), m.id + ': param y $p van juntos');
    if (m.param) assert.ok(m.param.opciones.some(o => o.v === m.param.def), m.id);
  }
});
test('el perfil básico no incluye nada que corte el Escritorio remoto ni LSASS con bloqueo UEFI', () => {
  assert.ok(!('rdp-apagado' in g.perfil('basico').medidas));
  assert.equal(MEDIDAS.find(m => m.id === 'lsa-protegido').ops[0].value, 2);
});
test('los perfiles son acumulativos', () => {
  const [a, b, c] = NIVELES.map(n => Object.keys(g.perfil(n).medidas));
  assert.ok(a.every(x => b.includes(x)) && b.every(x => c.includes(x)) && a.length < b.length && b.length < c.length);
});
test('script con BOM, CRLF, sin marcadores pendientes y determinista', () => {
  for (const n of NIVELES) for (const l of ['es', 'en']) {
    const r = g.generar(g.perfil(n), l);
    assert.equal(r.texto[0], '\uFEFF');
    assert.ok(!/[^\r]\n/.test(r.texto));
    assert.ok(!/__[A-Z]+__/.test(r.texto) && !r.texto.includes("'$p'"));
    assert.equal(r.texto, g.generar(g.perfil(n), l).texto);
  }
});
test('un JSON manipulado no puede colar código', () => {
  const malo = { formato: 1, destino: 'win11', perfil: "x'; Remove-Item C:\\", medidas: { 'bloqueo-cuenta': "5; calc", "a'; calc #": true, uac: { x: 1 }, __proto__x: true } };
  const { config, ignoradas } = g.validar(malo);
  assert.deepEqual(config.medidas, { 'bloqueo-cuenta': 10, uac: true });
  assert.equal(ignoradas.length, 2);
  assert.ok(!/calc|Remove-Item C:/.test(g.generar(malo, 'es').texto));
  for (const x of [null, 3, [], {}, { formato: 2 }]) assert.throws(() => g.validar(x));
  assert.throws(() => g.generar({ formato: 1, destino: 'win11', medidas: {} }, 'es'));
});
test('motor.js está al día con motor.ps1', () => {
  const raiz = path.join(__dirname, '..');
  const esperado = execFileSync(process.execPath, [path.join(raiz, 'build.js'), '--stdout'], { encoding: 'utf8', maxBuffer: 1e7 });
  assert.equal(fs.readFileSync(path.join(raiz, 'motor.js'), 'utf8').replace(/\r\n/g, '\n'), esperado);
});
