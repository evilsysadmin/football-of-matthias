import { describe, it, expect } from 'vitest';
import { readFileSync } from 'node:fs';
import { FOOTBALL_MANAGER_CLUBS } from './footballManagerClubs.js';
import { getFootballClubRoster } from './footballManagerRoster.js';
import { getFootballElevenMatchStarters } from './footballElevenRoster.js';
import { FOOTBALL_MATCH_VISION, FOOTBALL_TEAM_SCOUTING_ATTRIBUTES, footballSquadScouting, footballSquadSummary, footballCompareSquadPlayers } from './footballSquadScouting.js';

describe('Football · visible squad scouting', () => {
  it('mirrors exactly the 72 authoritative Godot vision ratings without changing career stats', () => {
    const source = readFileSync(new URL('../../games/chess-football-godot/scripts/football_match_scouting.gd', import.meta.url), 'utf8');
    const block = source.split('const BASE_VISION_BY_PLAYER_ID := {')[1].split('\n}')[0];
    const expected = Object.fromEntries([...block.matchAll(/"([^"]+)":\s*(\d+)/g)].map(m => [m[1], Number(m[2])]));
    expect(Object.keys(expected)).toHaveLength(72);
    expect(FOOTBALL_MATCH_VISION).toEqual(expected);
    expect(FOOTBALL_TEAM_SCOUTING_ATTRIBUTES).toHaveLength(8);
    for (const club of FOOTBALL_MANAGER_CLUBS) {
      const roster = getFootballClubRoster(club);
      for (const players of [roster, getFootballElevenMatchStarters(club)]) {
        const original = JSON.stringify(players);
        const rows = footballSquadScouting(players, 'vision');
        expect(rows.map(p => p.scouting.vision)).toEqual([...players].map(p => expected[p.id]).sort((a,b) => b-a));
        expect(rows.every(p => Number.isInteger(p.overall))).toBe(true);
        expect(JSON.stringify(players)).toBe(original);
        expect(footballSquadScouting(players).map(p => p.id)).toEqual(players.map(p => p.id));
      }
    }
  });
  it('summarizes the actual displayed career roster and XI, independent of sorting', () => {
    for (const club of FOOTBALL_MANAGER_CLUBS) {
      for (const roster of [getFootballClubRoster(club), getFootballElevenMatchStarters(club)]) {
        const rows = footballSquadScouting(roster);
        const snapshot = JSON.stringify(rows);
        const result = footballSquadSummary(rows);
        expect(result.count).toBe(rows.length);
        expect(result.overall).toBe(Math.round(rows.reduce((sum, p) => sum + p.overall, 0) / rows.length));
        expect(result.attributes).toHaveLength(8);
        for (const {key, value} of result.attributes) {
          expect(value).toBe(Math.round(rows.reduce((sum, p) => sum + p.scouting[key], 0) / rows.length));
        }
        expect(footballSquadSummary(footballSquadScouting(roster, 'vision'))).toEqual(result);
        expect(JSON.stringify(rows)).toBe(snapshot);
      }
    }
    expect(footballSquadSummary([])).toBeNull();
    expect(footballSquadSummary([{overall: 80, scouting: {vision: 90}}, {overall: 70, scouting: {}}]).attributes.find(a => a.key === 'vision').value).toBeNull();
  });
  it('sorts pace and retains neutral vision for legacy custom identities', () => {
    const players = getFootballClubRoster({id:'custom-legacy',level:3});
    expect(footballSquadScouting(players,'pace').map(p => p.scouting.pace)).toEqual(players.map(p => p.scouting.pace).sort((a,b)=>b-a));
    expect(footballSquadScouting(players).every(p => p.scouting.vision === 75)).toBe(true);
  });
});

describe('Football · direct squad comparison', () => {
  it('compares eight real attributes and preserves the source rows', () => {
    const rows = footballSquadScouting(getFootballClubRoster(FOOTBALL_MANAGER_CLUBS[0]));
    const before = JSON.stringify(rows);
    const a = rows.find(p => p.id.endsWith('-med-1'));
    const b = rows.find(p => p.id.endsWith('-del-1'));
    const result = footballCompareSquadPlayers(rows,a.id,b.id);
    expect(result.attributes).toHaveLength(8);
    expect(result.attributes.find(x=>x.key==='vision')).toMatchObject({left:93,right:65,difference:28});
    expect(result.attributes.find(x=>x.key==='pace')).toMatchObject({left:71,right:90,difference:-19});
    expect(footballCompareSquadPlayers(rows,b.id,a.id).attributes.find(x=>x.key==='vision').difference).toBe(-28);
    expect(JSON.stringify(rows)).toBe(before);
    expect(footballCompareSquadPlayers(rows,a.id,a.id)).toBeNull();
    expect(footballCompareSquadPlayers(rows,a.id,'missing')).toBeNull();
    expect(footballCompareSquadPlayers(rows,'',b.id)).toBeNull();
  });
});
