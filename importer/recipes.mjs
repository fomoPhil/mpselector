// What the importer knows about each firmware's release ZIP.
// plan() never touches the card. It returns the files to write.
import { decode, sha256, sums, utf8 } from './engine.mjs';

const MELODEE_STOCK_START = 'exec /bin/systemctl start ac50.service\n';
const SIMPLE_MODELS = 'MPC-Simple/Models/';

// Folder inside the ZIP that holds a given card file, or null.
function rootOf(zip, marker) {
  const hit = zip.names().find((n) => n === marker || n.endsWith('/' + marker));
  return hit == null ? null : hit.slice(0, hit.length - marker.length);
}

function entry(id, files, assets, names) {
  for (const name of names) files.push([`firmware/${id}/${name}`, assets[`${id}/${name}`]]);
  files.push([`firmware/${id}/SHA256SUMS`, sums(files, `firmware/${id}`)]);
  files.push([`firmware/${id}/cover.rgb565`, assets[`${id}/cover.rgb565`]]);
}

const READY = [
  {
    id: 'melodee',
    name: 'Melodee',
    home: 'https://github.com/keremimo/melodee-sample/releases',
    tested: {
      '3dbe3dd6b50bb8fefde92ff6ad436e78425ab690074b16ef32a47d2142b6e125': '0.8.2',
      'f4d5530b95ddc2c5b1536bf49b8f695261fc01f4eb6d0fcd8a485de5cf0e8ecc': '0.12.0',
    },
    async match(zip) {
      const root = rootOf(zip, 'autorun/melodee/sample-base');
      if (root == null || !zip.has(root + 'autorun/melodee/app')) return null;
      if (decode(await zip.read(root + 'autorun/melodee/app')).trim() !== 'melodee') return null;
      // Forks such as hdslaveOS keep Melodee's layout and add a suffix to its version.
      const version = root + 'autorun/melodee/VERSION';
      if (zip.has(version) && !/^v?\d+(\.\d+)*$/.test(decode(await zip.read(version)).trim().split(/\s+/)[0])) return null;
      return root;
    },
    async build(zip, root, assets) {
      const from = root + 'autorun/melodee/';
      const files = [];
      const stems = [];
      for (const member of zip.names().sort()) {
        if (!member.startsWith(from)) continue;
        const name = member.slice(from.length);
        if (name === 'sample-base') {
          files.push(['firmware/melodee/sample-base', await zip.read(member)]);
        } else if (/^(stems|licenses)\//.test(name) || name === 'README.txt' || name === 'VERSION') {
          // The selector copies visible files to memory. Model weights and
          // notices stay on the card in a hidden folder, where Melodee looks.
          const bytes = await zip.read(member);
          files.push(['firmware/melodee/.release/' + name, bytes]);
          if (/^stems\/[^/]+$/.test(name)) stems.push(`${sha256(bytes)}  ${name}\n`);
        }
      }
      if (!stems.length) throw new Error('This Melodee ZIP has no stems folder.');
      const restore = decode(await zip.read(from + 'restore-stock.sh'));
      if (!restore.endsWith(MELODEE_STOCK_START) || restore.split(MELODEE_STOCK_START).length !== 2) {
        throw new Error('This Melodee version shuts down in a way this tool does not know yet.');
      }
      // Keep Melodee's own cleanup. Only the selector restarts what comes next.
      files.push(['firmware/melodee/restore-selector.sh', utf8(
        restore.slice(0, -MELODEE_STOCK_START.length) + '# MP Selector resumes its menu after cleanup.\nexit 0\n')]);
      files.push(['firmware/melodee/stems.sha256', utf8(stems.join(''))]);
      entry('melodee', files, assets, ['run.sh', 'name', 'caption']);
      const version = zip.has(from + 'VERSION') ? decode(await zip.read(from + 'VERSION')).trim().split(' ')[0] : '';
      return { files, version };
    },
  },
  {
    id: 'mpc-simple',
    name: 'MPC Simple',
    home: 'https://sourceforge.net/projects/mpcsimple/files/',
    tested: {
      'bd691e9b44e8263c55491aa1713cc4666bc102610a24fdb30be83a61bf2c09e2': '1.0 Beta 10',
      'b3d7730b2edea1f7cd55f60b96bf2c6bcadb2997fe86f2403725cea340cf6718': '1.0 Beta 15',
    },
    async match(zip) {
      return rootOf(zip, 'MPC-Simple/System/mpcsimple') ?? rootOf(zip, 'autorun/mpcsimple');
    },
    async build(zip, root, assets) {
      const bin = zip.has(root + 'MPC-Simple/System/mpcsimple') ? 'MPC-Simple/System/mpcsimple' : 'autorun/mpcsimple';
      const files = [['firmware/mpc-simple/mpcsimple', await zip.read(root + bin)]];
      entry('mpc-simple', files, assets, ['run.sh', 'app.sh', 'caption', 'name']);
      const from = root + SIMPLE_MODELS;
      const keep = [];
      for (const member of zip.names().sort()) {
        if (!member.startsWith(from) || member.endsWith('/')) continue;
        const rel = member.slice(from.length);
        if (rel.startsWith('._') || rel.includes('/._')) continue;
        const dest = SIMPLE_MODELS + rel;
        // Stem models are card data. They live outside the entry so they are not
        // copied to memory, next to the user's own projects and plugins.
        files.push([dest, await zip.read(member)]);
        keep.push(dest);
      }
      if (!keep.length) throw new Error('This MPC Simple ZIP has no stem model.');
      const version = (root.match(/MPC-Simple-([^/]+)\//) || [])[1] || '';
      return { files, version: version.replace(/-/g, ' '), keep };
    },
  },
];

// The Akai firmware MP Selector runs on. An entry's akai file must list it.
const AKAI = '1.4.0.8';
const rows = (bytes) => decode(bytes).split('\n').map((row) => row.replace(/\r$/, '')).filter(Boolean);

// A release that ships its own entry: firmware/<id>/ with name, run.sh and akai.
// Returns null when the ZIP has no such folder.
async function shipped(zip) {
  const hit = zip.names().map((n) => n.match(/^(.*\/)?firmware\/([^/]+)\/run\.sh$/)).find(Boolean);
  if (!hit) return null;
  const id = hit[2];
  const from = `${hit[1] || ''}firmware/${id}/`;
  const has = (name) => zip.has(from + name);
  const problems = [];
  if (!/^[a-z0-9][a-z0-9-]{0,31}$/.test(id) || id === 'akai') {
    problems.push(`The folder name "${id}" must be lowercase letters, numbers and dashes, 32 at most, and not "akai".`);
  }
  let name = id;
  if (!has('name')) problems.push('name is missing. It holds the title shown on screen.');
  else if (!(name = (rows(await zip.read(from + 'name'))[0] || '').trim())) problems.push('name is empty.');
  let versions = [];
  if (!has('akai')) problems.push(`akai is missing. It lists the Akai firmware versions this runs on, one per line, such as ${AKAI}.`);
  else {
    versions = rows(await zip.read(from + 'akai'));
    if (!versions.length || versions.some((v) => !/^\d+(\.\d+){3}$/.test(v))) {
      problems.push(`akai must hold only version numbers, one per line, such as ${AKAI}.`);
    }
  }
  if (decode(await zip.read(from + 'run.sh')).includes('\r')) {
    problems.push('run.sh has Windows line endings. Save it with Unix (LF) line endings.');
  }
  if (has('cover.rgb565') && (await zip.read(from + 'cover.rgb565')).length !== 96 * 96 * 2) {
    problems.push('cover.rgb565 must be 96 x 96 pixels, RGB565 little-endian: exactly 18,432 bytes.');
  }
  if (has('caption') && !/^[\x20-\x7e]*$/.test(rows(await zip.read(from + 'caption'))[0] || '')) {
    problems.push('caption must be plain ASCII.');
  }
  if (has('SHA256SUMS')) {
    for (const row of rows(await zip.read(from + 'SHA256SUMS'))) {
      const file = row.slice(66);
      if (!/^[0-9a-f]{64}  [^/]+$/.test(row)) problems.push(`SHA256SUMS has a line it cannot use: ${row}`);
      else if (!has(file)) problems.push(`SHA256SUMS lists ${file}, which is not in the folder.`);
      else if (sha256(await zip.read(from + file)) !== row.slice(0, 64)) problems.push(`SHA256SUMS does not match ${file}.`);
    }
  }
  if (problems.length) {
    return { status: 'blocked', name, reason: `firmware/${id} is not ready for MP Selector.`, problems };
  }
  const files = [];
  for (const member of zip.names().sort()) {
    if (member.startsWith(from)) files.push([`firmware/${id}/${member.slice(from.length)}`, await zip.read(member)]);
  }
  return {
    status: 'ready', id, name, home: '', version: '', tested: false, testedVersions: [], files, keep: [],
    warn: versions.includes(AKAI)
      ? 'It needs MP Selector 1.1 or later on your card. On 1.0.1 its cover shows "Not verified".'
      : `It lists Akai firmware ${versions.join(', ')}. MP Selector runs on ${AKAI}, where its cover shows a message and does not open.`,
  };
}

// The MP Selector Standard (docs/STANDARD.md): a download that carries
// mpselector.txt in its autorun folder is copied to the card as it is.
// Returns null when the ZIP has no such file.
async function standard(zip) {
  const hit = zip.names().find((n) => /(^|\/)mpselector\.txt$/.test(n));
  if (!hit) return null;
  const from = hit.slice(0, -'mpselector.txt'.length);
  const root = from.replace(/autorun\/$/, '');
  const field = {};
  for (const row of rows(await zip.read(hit))) {
    const pair = row.match(/^([a-z]+):\s*(.*?)\s*$/);
    if (pair && !(pair[1] in field)) field[pair[1]] = pair[2];
  }
  const problems = [];
  const name = field.name || '';
  if (!name) problems.push('name is missing. It is the title shown in Cover Flow, as in "name: My Firmware".');
  else if (!/^[\x20-\x7e]+$/.test(name)) problems.push('name must be plain ASCII.');
  if ('standard' in field && field.standard !== '1') problems.push('standard must be 1. That is the only version so far.');
  const versions = (field.akai || '').split(/[\s,]+/).filter(Boolean);
  if (!versions.length) problems.push(`akai is missing. It lists the Akai firmware versions you ran this on, as in "akai: ${AKAI}".`);
  else if (versions.some((v) => !/^\d+(\.\d+){3}$/.test(v))) problems.push(`akai must hold only version numbers with spaces between them, such as ${AKAI}.`);
  if ('quit' in field && !/^[\x20-\x7e]{1,37}$/.test(field.quit)) problems.push('quit must be plain ASCII, 37 characters at most.');
  const start = field.start || '';
  const scripts = zip.names().filter((n) => n.startsWith(from) && n.endsWith('.sh'));
  if (!start) problems.push('start is missing. It names the script that starts your firmware, as in "start: start.sh".');
  else if (start.startsWith('/') || start.includes('..')) problems.push('start must name a script inside the same folder as mpselector.txt.');
  else if (!zip.has(from + start)) problems.push(`start names ${start}, which is not next to mpselector.txt.`);
  else if (!scripts.includes(from + start)) scripts.push(from + start);
  let text = '';
  for (const script of scripts) {
    const body = decode(await zip.read(script));
    if (body.includes('\r')) problems.push(`${script.slice(from.length)} has Windows line endings. Save it with Unix (LF) line endings.`);
    text += body.replace(/^\s*#.*$/gm, '') + '\n';
  }
  // The rules a file can show. The rest needs a run on an MPC.
  const asked = text.includes('MPSELECTOR');
  if (/\/media\/[^\s"']*autorun/.test(text)) {
    problems.push('Rule 1: a script names a fixed card path ending in autorun. Find your folder from your own script: here=$(cd "$(dirname "$0")" && pwd).');
  }
  if (/proc\/(self\/)?mount/.test(text) && !/MPSELECTOR_CARD/.test(text)) {
    problems.push('Rule 1: a script reads the mount table to find the card. Under MP Selector the card is in $MPSELECTOR_CARD and your folder is not <card>/autorun.');
  }
  if (/(sha256sum|md5sum|wc -c|stat )[^\n]*MPC Sample/.test(text) && !asked) {
    problems.push('Rule 2: a script checks the Akai app by size or fingerprint. Skip that when $MPSELECTOR is set. MP Selector has already checked your akai line.');
  }
  if (/systemctl\s+(--\S+\s+)*(re)?start\s+ac50|\breboot\b/.test(text) && !asked) {
    problems.push('Rule 3: a script starts the Akai app or reboots. When $MPSELECTOR is set, end your start script instead and Cover Flow comes back.');
  }
  if (problems.length) {
    return { status: 'blocked', name, reason: 'This download is not up to the MP Selector Standard yet.', problems };
  }
  const id = name.replace(/[^A-Za-z0-9 ._-]/g, '').trim() || 'firmware';
  const files = [];
  for (const member of zip.names().sort()) {
    if (member.startsWith(root) && !member.endsWith('/')) files.push([`firmware/${id}/${member.slice(root.length)}`, await zip.read(member)]);
  }
  return {
    status: 'ready', id, name, home: '', version: field.version || '', tested: false, testedVersions: [], files, keep: [],
    warn: versions.includes(AKAI)
      ? 'It follows the MP Selector Standard. It needs MP Selector 1.3 or later on your card.'
      : `It lists Akai firmware ${versions.join(', ')}. MP Selector runs on ${AKAI}, where its cover shows a message and does not open.`,
  };
}

const OLD = 'It is made for Akai firmware 1.3.0.12. MP Selector runs on 1.4.0.8, so it cannot open here yet.';
const LATER = 'MP Selector cannot open this one yet.';
const DROP = 'Copy the ZIP into the firmware folder on your card. MP Selector 1.4 adds it the next time it starts.';
const COPY = `It runs as it is. ${DROP}`;
const INSTALLS = 'It installs itself onto the MPC, so it cannot run from a menu.';
const OWN_CARD = 'Use it on a card of its own.';
const AKAI_1408_RE = /2b1ce171e951c90bf08cf375d7db9065f1782745b07a436bb2d22fdaabba0af0|473fb7260e597e61cc55d9d30595eb9d9aa1304ff1b88960e633ad19457dc91a/;

async function supports1408(zip, root) {
  for (const script of ['autorun/autorun.sh', 'autorun.sh']) {
    if (zip.has(root + script) && AKAI_1408_RE.test(decode(await zip.read(root + script)))) return true;
  }
  return false;
}

// Firmware this tool can name but not add. [marker file, name, reason].
const KNOWN = [
  ['autorun/mpcqol-1408.so', 'SampQOL OS', COPY],
  ['autorun/mpcqol.so', 'SampQOL OS', OLD],
  ['WaveGrid/CURRENT', 'GRIDZILLA', OLD],
  ['Setup/99-gridzilla-startup.conf', 'GRIDZILLA', INSTALLS],
  ['autorun/legacy14-preflight.sh', 'Am MOD', `On Akai 1.4 it needs its own installer. ${OWN_CARD}`],
  ['autorun/mod-launcher.sh', 'Am MOD', OLD],
  ['autorun/rhythmer/sample-base', 'RHYTHMER OS', COPY],
  ['autorun/app.delta.gz', 'MaiaOS', OLD],
  ['autorun/arpeggigator.so', 'ArpeggiGator', async (zip, root) => (await supports1408(zip, root)) ? COPY : OLD],
  ['autorun/minimod.so', 'MINIMOD', async (zip, root) => (await supports1408(zip, root)) ? COPY : OLD],
  ['autorun/kaoslayer.so', 'KAOSAMPLE', OLD],
  ['autorun/stemloop-mod.so', 'MPC Stemloop', OLD],
  ['autorun/libmpc_pcmfix.so', 'USB DeClick', OLD],
  ['autorun/1.4.0.8-to-1.3.xor.gz', 'MPC SXL', `It only starts from the autorun folder at the top of a card, so it cannot open from a menu yet. ${OWN_CARD}`],
  ['autorun/sxl-sd-maintenance', 'MPC SXL', `Its installer sets up a whole card. ${OWN_CARD}`],
  ['autorun/1.4-to-1.3.xor.gz', 'MPC SXL', OLD.replace('1.3.0.12', '1.3.0.12 and 1.4.0.7')],
  ['autorun/sampleboot/', 'SampleBoot', 'It is a boot menu of its own. Use it or MP Selector on a card, not both.'],
  ['autorun/mpc-os', 'MPC 600 S', COPY],
  ['autorun/mpc-doom', 'MP DOOM', COPY],
  ['autorun/dfos-launch.sh', 'DFOS', COPY],
  ['autorun/tracker.sh', 'MPCTRACKER', COPY],
  ['autorun/doom.sh', 'MPC DOOM', COPY],
  ['autorun/epicycle/', 'EPICYCLE', COPY],
  ['Console/install.sh', 'Console', INSTALLS],
  ['FMSTEP/bin/', 'FM-STEP', LATER],
  ['autorun/beattrain', 'Beat-Train', COPY],
];

async function known(zip) {
  const names = zip.names();
  for (const [marker, name, reason] of KNOWN) {
    const root = marker.endsWith('/')
      ? (names.some((n) => n.startsWith(marker) || n.includes('/' + marker)) ? '' : null)
      : rootOf(zip, marker);
    if (root != null) {
      return { name, reason: typeof reason === 'function' ? await reason(zip, root) : reason };
    }
  }
  return null;
}

// Decide what to do with a release ZIP.
//   { status: 'ready', id, name, version, tested, files, keep, warn }
//   { status: 'blocked', name, reason, problems, drop, askMaker }  drop: the launcher adds the ZIP itself. askMaker: its developer can add it with the standard
export async function plan(zip, archiveSha, assets) {
  const ready = await standard(zip);
  if (ready) return ready;
  for (const recipe of READY) {
    const root = await recipe.match(zip);
    if (root == null) continue;
    const built = await recipe.build(zip, root, assets);
    const tested = recipe.tested[archiveSha];
    return {
      status: 'ready', id: recipe.id, name: recipe.name, home: recipe.home,
      version: tested || built.version, tested: !!tested,
      testedVersions: Object.values(recipe.tested),
      files: built.files, keep: built.keep || [],
      warn: tested ? '' :
        `Phil has not tested this version. Tested: ${Object.values(recipe.tested).join(', ')}. It should work, but if it does not, use that version.`,
    };
  }
  const own = await shipped(zip);
  if (own) return own;
  const found = await known(zip);
  if (found) return { status: 'blocked', name: found.name, reason: found.reason, drop: found.reason === COPY, askMaker: found.reason === LATER };
  const card = rootOf(zip, 'autorun.json') ?? rootOf(zip, 'autorun.sh');
  return {
    status: 'blocked', name: '', drop: card != null, askMaker: card != null,
    reason: card == null
      ? 'This ZIP does not look like MPC Sample firmware. Use the ZIP you downloaded from the firmware\'s own page.'
      : 'This page does not know this firmware. Many run as they are. ' + DROP,
  };
}

// For browsers that cannot write to the card. The ZIP's folders are named
// after what to do with them, so nothing has to be merged by hand:
// one folder goes into "firmware", and card data (if any) goes to the top.
const INTO = '1 - Drag into the firmware folder';
const TOP = '2 - Drag to the top of the card';
export function handoff(result) {
  const inside = `firmware/${result.id}/`;
  const extra = [...new Set(result.files.filter(([path]) => !path.startsWith(inside)).map(([path]) => path.split('/')[0]))];
  const steps = [
    'Unzip the file you just downloaded.',
    `Open the folder "${INTO}". Drag the "${result.id}" folder from it into the "firmware" folder on your card. If it asks, choose Replace.`,
    ...extra.map((folder) => `If your card has no "${folder}" folder at the top, open "${TOP}" and drag "${folder}" to the top of the card. If the card already has one, skip this.`),
    'Eject the card and put it in your MPC.',
  ];
  const files = result.files.map(([path, bytes]) =>
    [path.startsWith(inside) ? `${INTO}/${path.slice('firmware/'.length)}` : `${TOP}/${path}`, bytes]);
  files.push(['READ ME.txt', utf8(`${result.name} for MP Selector\n\n${steps.map((step, i) => `${i + 1}. ${step}`).join('\n')}\n`)]);
  return { files, steps };
}

export const SUPPORTED = READY.map((r) => ({ name: r.name, home: r.home }));

// Write a plan through a sink: { has(path), remove(path), write(path, bytes) }.
// The entry folder is replaced. Paths in plan.keep are left alone if present.
export async function apply(result, sink, progress) {
  for (const need of ['autorun', 'firmware']) {
    if (!(await sink.has(need))) {
      throw new Error('That is not an MP Selector card. Pick the card that has autorun and firmware on it.');
    }
  }
  await sink.remove(`firmware/${result.id}`);
  let done = 0;
  for (const [path, bytes] of result.files) {
    if (!(result.keep.includes(path) && await sink.has(path))) await sink.write(path, bytes);
    if (progress) progress(++done / result.files.length);
  }
}
