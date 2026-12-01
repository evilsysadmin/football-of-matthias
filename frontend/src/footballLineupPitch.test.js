import { describe,it,expect } from 'vitest';
import { FOOTBALL_MANAGER_CLUBS } from './footballManagerClubs.js';
import { getFootballClubRoster,getDefaultFootballLineup } from './footballManagerRoster.js';
import { footballLineupPitchRows } from './footballLineupPitch.js';
describe('Manager · tactical starting five view',()=>{
  it('reflects actual selected identities, roles and fatigue for every club',()=>{
    for(const club of FOOTBALL_MANAGER_CLUBS){
      const roster=getFootballClubRoster(club),lineup=getDefaultFootballLineup(roster);
      const backup=roster.find(p=>p.role==='DEL'&&p.id!==lineup[4]);
      const rotated=[...lineup.slice(0,4),backup.id];
      const rows=footballLineupPitchRows(roster,rotated,{[backup.id]:36});
      expect(rows.map(p=>p.id)).toEqual(rotated);
      expect(rows.map(p=>p.role)).toEqual(['POR','DEF','MED','MED','DEL']);
      expect(rows[4]).toMatchObject({name:backup.name,fatigue:36,x:50,y:16});
      expect(rows[2].x).toBeLessThan(rows[3].x);
      expect(rows[0].y).toBeGreaterThan(rows[4].y);
      expect(footballLineupPitchRows(roster,[...lineup.slice(0,4),lineup[0]])).toEqual([]);
      expect(footballLineupPitchRows(roster,[...lineup.slice(0,4),'missing'])).toEqual([]);
    }
  });
});
