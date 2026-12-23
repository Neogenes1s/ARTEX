// Prüft das Lockfile gegen bekannte Schwachstellen in Abhängigkeiten.
// Aktuell: es-toolkit CVE-2026-144776 / GHSA-mc5p-3gj7-h877 (hoch, CVSS 8.1) —
// die `compat`-Funktion `template` macht aus angreiferkontrollierten Optionen
// ausführbaren Code. Betroffen >= 1.26.0, < 1.53.1; behoben in 1.53.1.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const HIER = dirname(fileURLToPath(import.meta.url));
const LOCKFILE = join(HIER, '..', 'package-lock.json');

// Numerischer Versionsvergleich (major.minor.patch), Vorab-Kennungen ignoriert.
function cmp(a, b) {
  const pa = a.split('-')[0].split('.').map(Number);
  const pb = b.split('-')[0].split('.').map(Number);
  for (let i = 0; i < 3; i++) {
    const d = (pa[i] ?? 0) - (pb[i] ?? 0);
    if (d !== 0) return d < 0 ? -1 : 1;
  }
  return 0;
}

// Je Eintrag: Paketname, der verwundbare Bereich [von, bis) und die behobene Fassung.
const SCHWACH = [
  { paket: 'es-toolkit', von: '1.26.0', bis: '1.53.1', behoben: '1.53.1',
    cve: 'CVE-2026-144776' },
];

function versionenAusLockfile(lock, paket) {
  const treffer = [];
  for (const [pfad, eintrag] of Object.entries(lock.packages ?? {})) {
    if (!eintrag?.version) continue;
    // Pfad endet auf node_modules/<paket> (auch verschachtelt).
    if (pfad === `node_modules/${paket}` || pfad.endsWith(`/node_modules/${paket}`)) {
      treffer.push({ pfad, version: eintrag.version });
    }
  }
  return treffer;
}

const lock = JSON.parse(readFileSync(LOCKFILE, 'utf8'));

for (const s of SCHWACH) {
  test(`${s.paket}: keine verwundbare Fassung < ${s.behoben} (${s.cve})`, () => {
    const treffer = versionenAusLockfile(lock, s.paket);
    const verwundbar = treffer.filter(
      (t) => cmp(t.version, s.von) >= 0 && cmp(t.version, s.bis) < 0,
    );
    assert.deepEqual(
      verwundbar,
      [],
      `Verwundbare ${s.paket}-Fassung(en) im Lockfile: ` +
        verwundbar.map((t) => `${t.version} (${t.pfad})`).join(', ') +
        ` — auf >= ${s.behoben} heben.`,
    );
  });
}
