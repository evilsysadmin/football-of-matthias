import { FOOTBALL_SCOUTING_ATTRIBUTES, footballPlayerOverall } from './footballPlayerProfiles.js';

// Read-only mirror of the Godot match's authored Vision catalog. The parity
// test fails if either side changes. Do not extend the career journal or
// alter the exported seven-attribute roster schema in this presentation PR.
export const FOOTBALL_MATCH_VISION = Object.freeze({
  "fc-matthias-por-1": 76,
  "fc-matthias-def-1": 83,
  "fc-matthias-med-1": 93,
  "fc-matthias-med-2": 78,
  "fc-matthias-del-1": 65,
  "fc-matthias-por-2": 77,
  "fc-matthias-def-2": 61,
  "fc-matthias-med-3": 89,
  "fc-matthias-del-2": 81,
  "fc-matthias-def-3": 80,
  "fc-matthias-def-4": 70,
  "fc-matthias-del-3": 76,
  "real-enroque-por-1": 80,
  "real-enroque-def-1": 84,
  "real-enroque-med-1": 91,
  "real-enroque-med-2": 86,
  "real-enroque-del-1": 88,
  "real-enroque-por-2": 68,
  "real-enroque-def-2": 89,
  "real-enroque-med-3": 90,
  "real-enroque-del-2": 53,
  "real-enroque-def-3": 78,
  "real-enroque-def-4": 87,
  "real-enroque-del-3": 74,
  "atletico-torreon-por-1": 73,
  "atletico-torreon-def-1": 76,
  "atletico-torreon-med-1": 83,
  "atletico-torreon-med-2": 74,
  "atletico-torreon-del-1": 65,
  "atletico-torreon-por-2": 60,
  "atletico-torreon-def-2": 77,
  "atletico-torreon-med-3": 88,
  "atletico-torreon-del-2": 70,
  "atletico-torreon-def-3": 68,
  "atletico-torreon-def-4": 75,
  "atletico-torreon-del-3": 74,
  "union-alfil-por-1": 73,
  "union-alfil-def-1": 76,
  "union-alfil-med-1": 78,
  "union-alfil-med-2": 75,
  "union-alfil-del-1": 79,
  "union-alfil-por-2": 74,
  "union-alfil-def-2": 72,
  "union-alfil-med-3": 77,
  "union-alfil-del-2": 62,
  "union-alfil-def-3": 65,
  "union-alfil-def-4": 87,
  "union-alfil-del-3": 69,
  "deportivo-gambito-por-1": 57,
  "deportivo-gambito-def-1": 61,
  "deportivo-gambito-med-1": 49,
  "deportivo-gambito-med-2": 74,
  "deportivo-gambito-del-1": 58,
  "deportivo-gambito-por-2": 64,
  "deportivo-gambito-def-2": 52,
  "deportivo-gambito-med-3": 54,
  "deportivo-gambito-del-2": 77,
  "deportivo-gambito-def-3": 68,
  "deportivo-gambito-def-4": 47,
  "deportivo-gambito-del-3": 72,
  "peones-del-norte-por-1": 80,
  "peones-del-norte-def-1": 77,
  "peones-del-norte-med-1": 82,
  "peones-del-norte-med-2": 66,
  "peones-del-norte-del-1": 74,
  "peones-del-norte-por-2": 75,
  "peones-del-norte-def-2": 59,
  "peones-del-norte-med-3": 83,
  "peones-del-norte-del-2": 72,
  "peones-del-norte-def-3": 86,
  "peones-del-norte-def-4": 78,
  "peones-del-norte-del-3": 76
});
export const FOOTBALL_TEAM_SCOUTING_ATTRIBUTES = Object.freeze([
  ...FOOTBALL_SCOUTING_ATTRIBUTES,
  Object.freeze({ key: 'vision', label: 'Visión' }),
]);

export function footballSquadScouting(players, order = 'roster') {
  const rows = players.map(player => ({
    ...player,
    overall: player.overall ?? footballPlayerOverall(player.role, player.scouting),
    scouting: { ...player.scouting, vision: FOOTBALL_MATCH_VISION[player.id] ?? 75 },
  }));
  if (order === 'roster') return rows;
  if (order === 'overall') return rows.sort((a, b) => b.overall - a.overall);
  if (!FOOTBALL_TEAM_SCOUTING_ATTRIBUTES.some(({ key }) => key === order)) return rows;
  return rows.sort((a, b) => b.scouting[order] - a.scouting[order]);
}

// A collective scouting snapshot, not a match-performance metric. Use
// exactly the displayed roster (career or reference XI), not a hidden
// lineup or a newly generated team. Empty or missing attributes stay absent.
export function footballSquadSummary(rows) {
  if (!Array.isArray(rows) || !rows.length) return null;
  const mean = values => values.length && values.every(Number.isFinite)
    ? Math.round(values.reduce((sum, value) => sum + value, 0) / values.length) : null;
  return {
    count: rows.length,
    overall: mean(rows.map(player => player.overall)),
    attributes: FOOTBALL_TEAM_SCOUTING_ATTRIBUTES.map(({ key, label }) => ({
      key, label, value: mean(rows.map(player => player.scouting?.[key])),
    })),
  };
}

/** Compare exactly two currently displayed identities. No synthetic overall,
 * no extrapolation of match performance and no mutation of roster order. */
export function footballCompareSquadPlayers(rows, leftId, rightId) {
  if (!Array.isArray(rows) || !leftId || !rightId || leftId === rightId) return null;
  const left = rows.find(player => player.id === leftId);
  const right = rows.find(player => player.id === rightId);
  if (!left || !right) return null;
  return {
    left, right,
    attributes: FOOTBALL_TEAM_SCOUTING_ATTRIBUTES.map(({key,label}) => {
      const a = left.scouting?.[key], b = right.scouting?.[key];
      const valid = value => Number.isInteger(value) && value >= 1 && value <= 99;
      return { key, label, left: valid(a) ? a : null, right: valid(b) ? b : null,
        difference: valid(a) && valid(b) ? a - b : null };
    }),
  };
}
