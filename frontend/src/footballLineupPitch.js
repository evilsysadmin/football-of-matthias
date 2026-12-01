import { getFootballFatigue, FOOTBALL_FIVE_POSITIONS } from './footballManagerRoster.js';

// Presentation only: canonical positions, not a second tactical authority.
// Keep actual draft slot order and never guess a player for a missing ID.
const slots = Object.freeze([
  Object.freeze({role:'POR',x:50,y:84}),
  Object.freeze({role:'DEF',x:50,y:63}),
  Object.freeze({role:'MED',x:25,y:40}),
  Object.freeze({role:'MED',x:75,y:40}),
  Object.freeze({role:'DEL',x:50,y:16}),
]);
export function footballLineupPitchRows(roster, lineup, fatigue = {}) {
  if (!Array.isArray(roster) || !Array.isArray(lineup) || lineup.length !== slots.length || new Set(lineup).size !== slots.length) return [];
  const players = lineup.map(id => roster.find(p => p.id === id));
  if (players.some((p,i) => !p || p.role !== slots[i].role)) return [];
  return players.map((player,i) => ({
    ...slots[i], id:player.id, name:player.name, position:FOOTBALL_FIVE_POSITIONS[player.role],
    fatigue:getFootballFatigue(fatigue,player.id),
  }));
}
