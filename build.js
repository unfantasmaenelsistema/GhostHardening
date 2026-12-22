// node build.js  ->  mete motor/motor.ps1 en motor.js, para que la web funcione también abriendo index.html
const fs = require('fs'), path = require('path');
const ps = fs.readFileSync(path.join(__dirname, 'motor/motor.ps1'), 'utf8').replace(/^\uFEFF/, '').replace(/\r\n/g, '\n');
const js = '// GENERADO por build.js a partir de motor/motor.ps1. No editar a mano.\n(function (root) {\n  const MOTOR = ' +
  JSON.stringify(ps).replace(/<\//g, '<\\/') + ";\n  if (typeof module !== 'undefined' && module.exports) module.exports = MOTOR; else root.GH_MOTOR = MOTOR;\n})(typeof window !== 'undefined' ? window : globalThis);\n";
if (process.argv[2] === '--stdout') process.stdout.write(js); else fs.writeFileSync(path.join(__dirname, 'motor.js'), js);
