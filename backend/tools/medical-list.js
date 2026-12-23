#!/usr/bin/env node
// Makes the list of hospitals and clinics in a state, medical/<state>.json:
//
//   node tools/medical-list.js IL NC
//
// The names and addresses come from US health agencies, not from the map:
//
//   CMS     hospitals registered with Medicare, and long-term care and
//           rehabilitation hospitals
//   HRSA    community health centers
//   NPPES   every clinic with a National Provider Identifier (a download of
//           over a gigabyte, kept in the cache folder)
//
// Then each address is looked up among Overture's address points, or else with
// the Census geocoder, and matched to the building there, so that the game only
// has to ask which building holds the point. Needs curl, unzip and grep, and
// DuckDB (DUCKDB, default ~/.local/bin/duckdb). The boxes of the states are in
// overture-regions.json. Takes about ten minutes; downloads are kept in
// CACHE_DIR/medical-tmp, so delete that folder to get newer ones.
//
// CMS, HRSA, NPPES and Census data are public domain. Overture's addresses and
// buildings are (c) Overture Maps Foundation and its contributors.

'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync, spawnSync } = require('node:child_process');
const { runDuckdb, latestRelease, s3Path, inBox } = require('../overture');
const { addressKeys } = require('./addresses');

const CACHE = path.resolve(process.env.CACHE_DIR || path.join(__dirname, '..', 'cache'));
const TEMP = path.join(CACHE, 'medical-tmp');
const OUT = path.join(__dirname, '..', 'medical');
const MEMORY = process.env.DUCKDB_MEMORY || '900MB';

const CMS = 'https://data.cms.gov/provider-data/api/1/metastore/schemas/dataset/items/';
const CMS_LISTS = [
  { id: 'xubh-q36u', file: 'hospitals.csv' },
  { id: 'azum-44iv', file: 'long-term.csv', type: 'long-term care' },
  { id: '7t8x-u3ir', file: 'rehabilitation.csv', type: 'rehabilitation' },
];
const CMS_TYPES = {
  'Acute Care Hospitals': 'general', 'Critical Access Hospitals': 'general', Childrens: "children's", Psychiatric: 'psychiatric',
  'Acute Care - Veterans Administration': 'veterans', 'Acute Care - Department of Defense': 'military',
};
const HRSA = 'https://data.hrsa.gov/DataDownload/DD_Files/Health_Center_Service_Delivery_and_LookAlike_Sites.csv';
const NPPES = 'https://download.cms.gov/nppes/';
// The kinds of clinic in NPPES that people would call a medical clinic, by
// taxonomy code. Left out: dentists, therapy, counselling, imaging and labs.
const CLINIC_TYPES = {
  '261Q00000X': 'clinic', '261QF0400X': 'health center', '261QC1500X': 'health center', '261QP0905X': 'public health',
  '261QP0904X': 'public health', '261QH0100X': 'clinic', '261QP2300X': 'primary care', '261QR1300X': 'rural health',
  '261QU0200X': 'urgent care', '261QE0002X': 'emergency care', '261QM1300X': 'specialist', '261QM2500X': 'specialist',
  '261QA1903X': 'surgery', '261QE0700X': 'dialysis', '261QV0200X': 'veterans', '261QM1100X': 'military',
};

// Many of the same register as a plain clinic, so their names give them away.
const NOT_MEDICAL = /chiropract|counsel|nutrition|dental|dentist|orthodont|therap|massage|acupunct|psycholog|home ?care|home health|transport|hearing|optical|\bspa\b|pharmac/i;

// How far from its address point a building may be, in meters. Hospitals'
// addresses are often at the gate.
const REACH = { clinic: 60, hospital: 300 };
// Clinics smaller than this in square meters are somebody's shed or office.
const MIN_AREA = 80;
// Anyone can register a clinic at home. So one that is only in NPPES needs a
// building bigger than most houses, unless the map says it is no house.
const HOUSE_AREA = 250;
// A clinic never takes over a building the map knows to be one of these:
// those are clinics inside schools, or run from somebody's home.
const NOT_CLINICS = ['education', 'religious', 'residential', 'outbuilding', 'agricultural', 'transportation', 'military'];

const quote = (text) => `'${String(text).replace(/'/g, "''")}'`;
const temp = (name) => path.join(TEMP, name);

// With curl, because the health agencies turn Node's own requests away.
const read = (url) => execFileSync('curl', ['-fsSL', '--retry', '3', url], { encoding: 'utf8' });

function download(url, file) {
  if (fs.existsSync(temp(file))) return;
  console.log(`Downloading ${url}`);
  execFileSync('curl', ['-fsSL', '--retry', '3', '-o', temp(`${file}.part`), url]);
  fs.renameSync(temp(`${file}.part`), temp(file));
}

// Rows of a CSV file as objects, read by DuckDB. `columns` maps our names to the file's.
async function readCsv(file, columns, where = 'true') {
  const out = temp(`${file}.ndjson`);
  const picked = Object.entries(columns).map(([name, column]) => `"${column}" AS ${name}`).join(', ');
  await runDuckdb(`COPY (SELECT ${picked} FROM read_csv(${quote(temp(file))}, all_varchar = true, header = true, delim = ',', quote = '"', escape = '"', null_padding = true, strict_mode = false, parallel = false) WHERE ${where}) TO ${quote(out)} (FORMAT json);`, temp('duckdb.log'));
  return readRows(out);
}

function readRows(file) {
  return fs.readFileSync(file, 'utf8').split('\n').filter(Boolean).map((line) => JSON.parse(line));
}

const inStates = (column, states) => `"${column}" IN (${states.map(quote).join(', ')})`;

async function cmsHospitals(states) {
  const found = [];
  for (const list of CMS_LISTS) {
    if (!fs.existsSync(temp(list.file))) {
      const about = JSON.parse(read(`${CMS}${list.id}?show-reference-ids=false`));
      download(about.distribution[0].data.downloadURL, list.file);
    }
    const rows = await readCsv(list.file, list.type
      ? { name: 'Provider Name', address: 'Address Line 1', city: 'City/Town', state: 'State', zip: 'ZIP Code' }
      : { name: 'Facility Name', address: 'Address', city: 'City/Town', state: 'State', zip: 'ZIP Code', type: 'Hospital Type' }, inStates('State', states));
    for (const row of rows) found.push({ ...row, kind: 'hospital', type: list.type || CMS_TYPES[row.type] || 'general' });
  }
  return found;
}

async function healthCenters(states) {
  download(HRSA, 'health-centers.csv');
  const rows = await readCsv('health-centers.csv', {
    name: 'Site Name', address: 'Site Address', city: 'Site City', state: 'Site State Abbreviation', zip: 'Site Postal Code',
    lon: 'Geocoding Artifact Address Primary X Coordinate', lat: 'Geocoding Artifact Address Primary Y Coordinate',
  // Those in schools would turn the school into a clinic, and vans have no building.
  }, `${inStates('Site State Abbreviation', states)} AND "Site Status Description" = 'Active' AND "Health Center Location Type Description" = 'Permanent'
    AND "Health Center Service Delivery Site Location Setting Description" <> 'Co-located with School'`);
  return rows.map((row) => ({ ...row, kind: 'clinic', type: 'health center' }));
}

async function registeredClinics(states) {
  const page = read(`${NPPES}NPI_Files.html`);
  const name = page.match(/NPPES_Data_Dissemination_[A-Z][a-z]+_\d{4}_V2\.zip/)?.[0];
  if (!name) throw new Error('no monthly NPPES file listed');
  download(NPPES + name, name);
  const picked = name.replace('.zip', '-clinics.csv');
  if (!fs.existsSync(temp(picked))) pickClinics(temp(name), temp(picked));
  const place = 'Provider Business Practice Location Address';
  const columns = {
    name: 'Provider Organization Name (Legal Business Name)', other: 'Provider Other Organization Name', address: 'Provider First Line Business Practice Location Address',
    city: `${place} City Name`, state: `${place} State Name`, zip: `${place} Postal Code`,
  };
  for (let i = 1; i <= 15; i += 1) {
    columns[`code${i}`] = `Healthcare Provider Taxonomy Code_${i}`;
    columns[`main${i}`] = `Healthcare Provider Primary Taxonomy Switch_${i}`;
  }
  const rows = await readCsv(picked, columns, `${inStates(`${place} State Name`, states)} AND "NPI Deactivation Date" IS NULL`);
  const found = [];
  for (const row of rows) {
    // Only what it mainly is: a hospital may list a dozen clinics it also runs.
    let code = row.code1;
    for (let i = 2; i <= 15; i += 1) if (row[`main${i}`] === 'Y') code = row[`code${i}`];
    if (!CLINIC_TYPES[code] || NOT_MEDICAL.test(`${row.name} ${row.other || ''}`)) continue;
    // The name on the sign, where it is given.
    const name = row.other && !/^<|^null$/i.test(row.other) ? row.other : row.name;
    found.push({ name, address: row.address, city: row.city, state: row.state, zip: row.zip, kind: 'clinic', type: CLINIC_TYPES[code], unchecked: true });
  }
  return found;
}

// The register is twelve gigabytes unpacked, so only the lines that could
// matter are kept: organizations (type 2) that name one of our codes.
function pickClinics(zip, out) {
  const inside = execFileSync('unzip', ['-Z1', zip], { encoding: 'utf8' }).split('\n').find((f) => /^npidata_pfile_[\d-]+\.csv$/.test(f));
  fs.writeFileSync(temp('codes.txt'), `${Object.keys(CLINIC_TYPES).map((code) => `"${code}"`).join('\n')}\n`);
  console.log(`Reading ${inside}`);
  // `head` stops early, which unzip reports as an error.
  const step = spawnSync('bash', ['-c', `{ unzip -p "$1" "$2" 2> /dev/null || true; } | head -n 1 > "$3"
    set -eo pipefail
    unzip -p "$1" "$2" | LC_ALL=C grep -aE '^"[0-9]+","2"' | LC_ALL=C grep -aF -f "$4" >> "$3"`,
  'sh', zip, inside, `${out}.part`, temp('codes.txt')], { stdio: 'inherit' });
  if (step.status !== 0) throw new Error('could not read the NPPES file');
  fs.renameSync(`${out}.part`, out);
}

const SMALL = new Set(['of', 'the', 'and', 'at', 'in', 'for', 'on']);
const CAPITALS = new Set(['LLC', 'PLLC', 'PC', 'PA', 'LTD', 'UNC', 'VA', 'OSF', 'SSM', 'HSHS', 'UI', 'UIC', 'NC', 'IL', 'USA', 'II', 'III', 'IV', 'MD', 'SC', 'ECU', 'WFU', 'DVA', 'BMA', 'FMC', 'RCG', 'RML', 'PAM', 'LP', 'NE', 'NW', 'SE', 'SW', 'SIU', 'ENT', 'ER']);

// The lists shout. "CARLE FOUNDATION HOSPITAL" -> "Carle Foundation Hospital"
function calm(text) {
  const words = text.replace(/\s+/g, ' ').trim();
  if (words !== words.toUpperCase()) return words;
  return words.split(' ').map((word, i) => {
    if (CAPITALS.has(word.replace(/[^A-Z]/g, ''))) return word;
    const low = word.toLowerCase();
    return i && SMALL.has(low) ? low : low.replace(/(^|[-/(.&])([a-z])/g, (all, before, letter) => before + letter.toUpperCase()).replace(/^Mc([a-z])/, (all, letter) => `Mc${letter.toUpperCase()}`);
  }).join(' ');
}

// Gives entries `at` = [lon, lat] from Overture's address points.
async function findAddresses(entries, region, release) {
  const wanted = new Set();
  for (const e of entries) for (const key of e.keys) wanted.add(key.split('|').slice(0, 2).join('|'));
  const list = temp(`${region.state}-wanted.ndjson`);
  fs.writeFileSync(list, [...wanted].map((key) => JSON.stringify({ number: key.split('|')[0], zip: key.split('|')[1] })).join('\n'));
  const out = temp(`${region.state}-addresses.ndjson`);
  await runDuckdb(`
LOAD spatial; LOAD httpfs; SET s3_region = 'us-west-2'; SET memory_limit = '${MEMORY}'; SET preserve_insertion_order = false; SET temp_directory = ${quote(TEMP)};
COPY (
  SELECT number, street, substr(postcode, 1, 5) AS zip, ST_X(geometry) AS lon, ST_Y(geometry) AS lat
  FROM read_parquet('${s3Path(release)}/theme=addresses/type=address/*')
  WHERE country = 'US' AND ${inBox(region)}
    AND (upper(number), substr(postcode, 1, 5)) IN (SELECT (number, zip) FROM read_json(${quote(list)}, columns = {number: 'VARCHAR', zip: 'VARCHAR'}))
) TO ${quote(out)} (FORMAT json);`, temp('duckdb.log'));
  const points = new Map();
  for (const row of readRows(out)) {
    // Two streets can look alike once shortened; then neither is safe to use.
    addressKeys(`${row.number} ${row.street}`, row.zip).forEach((key, loose) => {
      const known = points.get(key);
      if (!known) points.set(key, { at: [row.lon, row.lat], street: row.street, loose });
      else if (loose && known.loose && known.street !== row.street) known.unclear = true;
      else if (!loose && known.loose) points.set(key, { at: [row.lon, row.lat], street: row.street, loose });
    });
  }
  for (const e of entries) {
    const point = e.keys.map((key) => points.get(key)).find((p) => p && !p.unclear);
    if (point) e.at = point.at;
  }
}

// The same for the rest, from the US Census, which knows how house numbers run
// along each street and so is off by a few houses at times.
async function geocode(entries) {
  for (let from = 0; from < entries.length; from += 1000) {
    const part = entries.slice(from, from + 1000);
    const clean = (text) => String(text).replace(/[",\r\n]/g, ' ');
    const body = new FormData();
    body.set('benchmark', 'Public_AR_Current');
    body.set('addressFile', new Blob([part.map((e, i) => [i, clean(e.address), clean(e.city), e.state, e.zip].join(',')).join('\n')]), 'addresses.csv');
    const reply = await fetch('https://geocoding.geo.census.gov/geocoder/locations/addressbatch', { method: 'POST', body, signal: AbortSignal.timeout(600000) });
    if (!reply.ok) throw new Error(`Census geocoder: HTTP ${reply.status}`);
    for (const line of (await reply.text()).split('\n')) {
      const match = line.match(/^"(\d+)".*"Match","(?:Exact|Non_Exact)".*"(-?[\d.]+),(-?[\d.]+)"/);
      if (match) part[Number(match[1])].at = [Number(match[2]), Number(match[3])];
    }
  }
}

// Words that half of all hospitals have in their name.
const COMMON = new Set('HOSPITAL HOSPITALS MEDICAL CENTER CTR HEALTH HEALTHCARE SYSTEM REGIONAL MEMORIAL COMMUNITY COUNTY THE OF AND AT INC LLC CORPORATION'.split(' '));
const nameWords = (name) => new Set(name.toUpperCase().replace(/[^A-Z0-9 ]+/g, ' ').split(' ').filter((word) => word && !COMMON.has(word)));

// A few hospitals give a post box or a street that has been renamed. Those are
// looked up by name among the hospitals Overture has in the same town.
async function findHospitals(entries, region, release) {
  if (!entries.length) return;
  const out = temp(`${region.state}-hospitals.ndjson`);
  await runDuckdb(`
LOAD spatial; LOAD httpfs; SET s3_region = 'us-west-2'; SET memory_limit = '${MEMORY}';
COPY (
  SELECT names."primary" AS name, upper(addresses[1].locality) AS city, substr(addresses[1].postcode, 1, 5) AS zip, ST_X(geometry) AS lon, ST_Y(geometry) AS lat
  FROM read_parquet('${s3Path(release)}/theme=places/type=place/*')
  WHERE ${inBox(region)} AND basic_category = 'hospital' AND confidence >= 0.5 AND names."primary" IS NOT NULL
) TO ${quote(out)} (FORMAT json);`, temp('duckdb.log'));
  const known = readRows(out).map((row) => ({ ...row, words: nameWords(row.name) }));
  for (const e of entries) {
    const words = nameWords(e.name);
    // How much of both names is the same, from 0 to 1.
    const alike = (row) => {
      const shared = [...words].filter((word) => row.words.has(word)).length;
      return shared / (words.size + row.words.size - shared || 1);
    };
    const best = known.filter((row) => row.zip === e.zip || row.city === e.city.toUpperCase())
      .map((row) => ({ row, score: alike(row) })).sort((x, y) => y.score - x.score)[0];
    if (best?.score >= 0.4) e.at = [best.row.lon, best.row.lat];
    console.log(`  ${e.name}, ${e.address}, ${e.city}: ${best?.score >= 0.4 ? `found as ${best.row.name}` : 'not found'}`);
  }
}

// Moves entries into the building at their address: `at` becomes a point inside
// it, and `building` its Overture id.
async function findBuildings(entries, region, release) {
  const list = temp(`${region.state}-points.ndjson`);
  fs.writeFileSync(list, entries.map((e, i) => JSON.stringify({ i, kind: e.kind, lon: e.at[0], lat: e.at[1] })).join('\n'));
  const out = temp(`${region.state}-buildings.ndjson`);
  // Squares of about 400 m, so that only buildings near a point are looked at.
  const cell = 0.004;
  await runDuckdb(`
LOAD spatial; LOAD httpfs; SET s3_region = 'us-west-2'; SET memory_limit = '${MEMORY}'; SET preserve_insertion_order = false; SET temp_directory = ${quote(TEMP)};
CREATE MACRO meters(g) AS ST_Transform(g, 'EPSG:4326', 'EPSG:5070', always_xy := true);
CREATE TABLE points AS SELECT i, kind, meters(ST_Point(lon, lat)) AS spot, floor(lon / ${cell})::INT AS cx, floor(lat / ${cell})::INT AS cy
  FROM read_json(${quote(list)}, columns = {i: 'INT', kind: 'VARCHAR', lon: 'DOUBLE', lat: 'DOUBLE'});
CREATE TABLE near AS SELECT i, kind, spot, cx + dx AS cx, cy + dy AS cy FROM points, range(-1, 2) x(dx), range(-1, 2) y(dy);
CREATE TABLE buildings AS
  SELECT id, class, subtype, geometry, floor(bbox.xmin / ${cell})::INT AS cx, floor(bbox.ymin / ${cell})::INT AS cy
  FROM read_parquet('${s3Path(release)}/theme=buildings/type=building/*')
  WHERE ${inBox(region)} AND NOT coalesce(is_underground, false)
    AND (floor(bbox.xmin / ${cell})::INT, floor(bbox.ymin / ${cell})::INT) IN (SELECT (cx, cy) FROM near);
COPY (
  WITH b AS MATERIALIZED (SELECT *, meters(geometry) AS shape FROM buildings),
  pairs AS (
    SELECT p.i, b.id, b.class, b.subtype, ST_Distance(p.spot, b.shape) AS away, ST_Area(b.shape) AS area, b.geometry
    FROM b JOIN near p USING (cx, cy)
    WHERE ST_Distance(p.spot, b.shape) <= CASE WHEN p.kind = 'hospital' THEN ${REACH.hospital} ELSE ${REACH.clinic} END
  )
  SELECT i, id, class, subtype, round(away, 1) AS away, round(area) AS area, ST_X(ST_PointOnSurface(geometry)) AS lon, ST_Y(ST_PointOnSurface(geometry)) AS lat FROM pairs
) TO ${quote(out)} (FORMAT json);`, temp('duckdb.log'));
  const choices = entries.map(() => []);
  for (const row of readRows(out)) choices[row.i].push(row);
  entries.forEach((e, i) => {
    const best = e.kind === 'hospital' ? hospitalBuilding(choices[i]) : clinicBuilding(choices[i], e.unchecked);
    if (best) Object.assign(e, { at: [best.lon, best.lat], building: best.id });
  });
}

function clinicBuilding(choices, unchecked) {
  const nearest = choices.filter((b) => b.area >= MIN_AREA && b.subtype !== 'outbuilding').sort((a, b) => a.away - b.away)[0];
  if (!nearest || NOT_CLINICS.includes(nearest.subtype)) return null;
  return unchecked && !nearest.subtype && nearest.area < HOUSE_AREA ? null : nearest;
}

// Hospitals are big. The point can be on a gatehouse or a garage, so the size
// of a building counts as well as how near it is, and what the map calls it.
function hospitalBuilding(choices) {
  const score = (b) => Math.log(b.area) - b.away / 60 + (b.class === 'hospital' || b.subtype === 'medical' ? 2 : 0);
  return choices
    .filter((b) => b.area >= 300 && !['parking', 'garage', 'garages', 'roof'].includes(b.class) && !['residential', 'religious', 'education'].includes(b.subtype))
    .sort((a, b) => score(b) - score(a))[0] || null;
}

async function main() {
  const states = process.argv.slice(2).map((s) => s.toUpperCase());
  const { regions } = require('../overture-regions.json');
  const unknown = states.filter((s) => !regions.some((r) => r.state === s));
  if (!states.length || unknown.length) throw new Error(`usage: medical-list.js <state>..., with states that overture-regions.json has a box for${unknown.length ? ` (not ${unknown})` : ''}`);
  fs.mkdirSync(TEMP, { recursive: true });
  fs.mkdirSync(OUT, { recursive: true });
  const release = await latestRelease();
  // Hospitals first and the general register last, so that the best source names a place.
  const all = [...(await cmsHospitals(states)), ...(await healthCenters(states)), ...(await registeredClinics(states))].filter((e) => e.name && e.address);
  await Promise.all(states.map((state) => makeState(regions.find((r) => r.state === state), all.filter((e) => e.state === state), release)));
}

async function makeState(region, found, release) {
  const entries = [];
  const seen = new Set();
  for (const e of found) {
    e.zip = String(e.zip).replace(/\D/g, '').slice(0, 5);
    e.keys = addressKeys(e.address, e.zip);
    const same = `${e.name.toUpperCase().replace(/\b(LLC|PLLC|INC|PC|PA|LTD|LP)\b|[^A-Z0-9]/g, '')}|${e.keys[0] || e.address}`;
    // A hospital's rehabilitation ward is on two lists.
    const hospital = e.kind === 'hospital' && e.keys[0];
    if (seen.has(same) || (hospital && seen.has(hospital))) continue;
    seen.add(same);
    if (hospital) seen.add(hospital);
    entries.push(e);
  }
  await findAddresses(entries, region, release);
  const matched = entries.filter((e) => e.at).length;
  for (const e of entries) if (!e.at && Number(e.lon)) e.at = [Number(e.lon), Number(e.lat)];
  await geocode(entries.filter((e) => !e.at));
  await findHospitals(entries.filter((e) => !e.at && e.kind === 'hospital'), region, release);
  const placed = entries.filter((e) => e.at);
  await findBuildings(placed, region, release);

  // The hospital lists do not always agree on a ZIP code, so one hospital can
  // have come through twice.
  const listed = new Set();
  const once = entries.filter((e) => {
    const key = `${[...nameWords(e.name)].join(' ')}|${e.building}`;
    if (e.kind !== 'hospital' || !e.building) return true;
    return !listed.has(key) && listed.add(key);
  });
  const rows = once.map((e) => ({
    name: calm(e.name), kind: e.kind, type: e.type, address: calm(e.address), city: calm(e.city), zip: e.zip,
    ...(e.at ? { at: e.at.map((n) => Number(n.toFixed(6))) } : {}), ...(e.building ? { building: e.building } : {}),
  }));
  const order = (r) => `${r.kind === 'hospital' ? 0 : 1}|${r.city.toUpperCase()}|${r.name.toUpperCase()}|${r.address}`;
  rows.sort((a, b) => (order(a) < order(b) ? -1 : 1));
  // A line for each place, so that a newer list can be compared with this one.
  const head = JSON.stringify({ state: region.state, made: new Date().toISOString().slice(0, 10), overture: release }).slice(0, -1);
  fs.writeFileSync(path.join(OUT, `${region.state}.json`), `${head},"places":[\n${rows.map((r) => JSON.stringify(r)).join(',\n')}\n]}\n`);
  const count = (kind) => rows.filter((r) => r.kind === kind);
  console.log(`${region.state}: ${matched} of ${rows.length} addresses on the map, ${placed.length - matched} located otherwise, ${rows.length - placed.length} not found`);
  for (const kind of ['hospital', 'clinic']) console.log(`  ${kind}: ${count(kind).length}, in ${new Set(count(kind).map((r) => r.building).filter(Boolean)).size} buildings, ${count(kind).filter((r) => !r.building).length} without one`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
