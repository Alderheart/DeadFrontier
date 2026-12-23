// Makes addresses written in different ways comparable: "355 East Erie Street,
// Suite 5" and "355 E ERIE ST" get the same key.

'use strict';

const SHORT = {
  NORTH: 'N', SOUTH: 'S', EAST: 'E', WEST: 'W', NORTHEAST: 'NE', NORTHWEST: 'NW', SOUTHEAST: 'SE', SOUTHWEST: 'SW',
  STREET: 'ST', AVENUE: 'AVE', AV: 'AVE', ROAD: 'RD', DRIVE: 'DR', BOULEVARD: 'BLVD', LANE: 'LN', COURT: 'CT', CIRCLE: 'CIR',
  PLACE: 'PL', PARKWAY: 'PKWY', PKY: 'PKWY', HIGHWAY: 'HWY', TERRACE: 'TER', TRAIL: 'TRL', SQUARE: 'SQ', PLAZA: 'PLZ', EXPRESSWAY: 'EXPY',
  TURNPIKE: 'TPKE', CROSSING: 'XING', EXTENSION: 'EXT', CENTER: 'CTR', CENTRE: 'CTR', ROUTE: 'RTE', RT: 'RTE', POINT: 'PT',
  COMMONS: 'CMNS', LOOP: 'LOOP', SAINT: 'ST', MOUNT: 'MT', FORT: 'FT',
  FIRST: '1ST', SECOND: '2ND', THIRD: '3RD', FOURTH: '4TH', FIFTH: '5TH', SIXTH: '6TH', SEVENTH: '7TH', EIGHTH: '8TH', NINTH: '9TH', TENTH: '10TH',
};
const DIRECTIONS = new Set(['N', 'S', 'E', 'W', 'NE', 'NW', 'SE', 'SW']);
const SUFFIXES = new Set(['ST', 'AVE', 'RD', 'DR', 'BLVD', 'LN', 'CT', 'CIR', 'PL', 'PKWY', 'HWY', 'TER', 'TRL', 'SQ', 'PLZ', 'EXPY', 'TPKE', 'XING', 'EXT', 'CTR', 'CMNS', 'LOOP', 'WAY']);
// Where the part inside the building starts.
const UNIT = /(,|#|\b(SUITE|STE|UNIT|APT|APARTMENT|FLOOR|FL|ROOM|RM|BLDG|BUILDING|DEPT|LEVEL|PO BOX|P\.?O\.? BOX)\b).*$|\b\d+(ST|ND|RD|TH) (FLOOR|FL)\b.*$/;

// "number|zip|street" keys for an address, the exact one first, then one
// without directions and "Street", "Road" and so on, for when either is
// missing. Empty when there is no house number.
function addressKeys(address, zip) {
  const text = String(address || '').toUpperCase().trim().replace(UNIT, '').replace(/[.']/g, '').replace(/[^A-Z0-9-]+/g, ' ').trim();
  // Some numbers near Chicago are like 26W171.
  const match = text.match(/^(\d+(?:[NSEW]\d+)?)(?:-\d+)? (.+)$/);
  if (!match || !zip) return [];
  const words = match[2].split(/[ -]+/).map((word) => SHORT[word] || word);
  const core = words.filter((word) => !DIRECTIONS.has(word) && !SUFFIXES.has(word));
  const keys = [`${match[1]}|${zip}|${words.join(' ')}`];
  if (core.length) keys.push(`${match[1]}|${zip}|~${core.join(' ')}`);
  return keys;
}

module.exports = { addressKeys };
