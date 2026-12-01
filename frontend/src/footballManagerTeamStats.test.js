import { describe, expect, it } from 'vitest';
import { getFootballManagerClub } from './footballManagerClubs.js';
import { getFootballClubRoster } from './footballManagerRoster.js';
import { createFootballCareer, editFootballCareer, playFootballCareerRound, replayFootballCareer, startNextFootballSeason } from './footballManagerCareer.js';
import { footballStandings } from './footballManagerSeason.js';
import { getFootballManagerTeamStats } from './footballManagerTeamStats.js';

const club = getFootballManagerClub('fc-matthias');
describe('Manager · replay-derived team statistics', () => {
  it('shows no fabricated activity before the first match', () => {
    const { season } = replayFootballCareer(createFootballCareer(club.id));
    const stats = getFootballManagerTeamStats(club, season);
    expect(stats).toMatchObject({played:0,won:0,drawn:0,lost:0,points:0,scored:0,conceded:0,cleanSheets:0,difference:0,winRate:null,recentForm:[]});
    expect(stats.home).toMatchObject({played:0,points:0,winRate:null});
    expect(stats.away).toEqual(stats.home);
    expect(stats.players).toHaveLength(9);
    expect(stats.players.every(p => p.starts === 0 && p.fatigue === 0 && p.progression.xp === 0)).toBe(true);
  });
  it('matches actual team results and counts only recorded starting lineups', () => {
    let journal = createFootballCareer(club.id, 43);
    const roster = getFootballClubRoster(club);
    const first = journal.nextLineup[4];
    const sub = roster.find(p => p.role === 'DEL' && p.id !== first).id;
    journal = playFootballCareerRound(journal).journal;
    journal = editFootballCareer(journal, {lineup:journal.nextLineup.map(id => id === first ? sub : id),training:'shooting'}).journal;
    const {season} = playFootballCareerRound(journal);
    const before = JSON.stringify(season);
    const stats = getFootballManagerTeamStats(club, season);
    const row = footballStandings(season).find(r=>r.id===club.id);
    for(const key of ['played','won','drawn','lost','points','scored','conceded','difference']) expect(stats[key]).toBe(row[key]);
    expect(stats.players.reduce((sum,p)=>sum+p.starts,0)).toBe(10);
    expect(stats.players.find(p=>p.id===first).starts).toBe(1);
    expect(stats.players.find(p=>p.id===sub).progression.xp).toBe(125);
    expect(stats.recentForm).toHaveLength(2);
    expect(stats.winRate).toBe(Math.round(row.won * 100 / row.played));
    expect(stats.cleanSheets).toBe(season.results.filter(r =>
      (r.homeId === club.id && r.awayGoals === 0) || (r.awayId === club.id && r.homeGoals === 0)).length);
    expect(JSON.stringify(season)).toBe(before);
    expect(Object.isFrozen(stats.players)).toBe(true);
  });
  it('splits the complete season by venue using actual scores from the club perspective', () => {
    let journal = createFootballCareer(club.id, 43);
    for(let i=0;i<10;i++) journal=playFootballCareerRound(journal).journal;
    const {season} = replayFootballCareer(journal);
    const original = JSON.stringify(season);
    const stats = getFootballManagerTeamStats(club,season);
    for(const [key, home] of [['home',true],['away',false]]) {
      const results = season.results.filter(r => (home ? r.homeId : r.awayId) === club.id);
      const scores = results.map(r => home ? [r.homeGoals,r.awayGoals] : [r.awayGoals,r.homeGoals]);
      expect(scores).toHaveLength(5);
      const won = scores.filter(([gf,ga]) => gf > ga).length;
      const drawn = scores.filter(([gf,ga]) => gf === ga).length;
      expect(stats[key]).toMatchObject({
        played:5,won,drawn,lost:5-won-drawn,points:won*3+drawn,
        scored:scores.reduce((sum,[gf]) => sum+gf,0),
        conceded:scores.reduce((sum,[,ga]) => sum+ga,0),
        cleanSheets:scores.filter(([,ga])=>ga===0).length,
        winRate:Math.round(won*100/5),
      });
      expect(Object.isFrozen(stats[key])).toBe(true);
    }
    for(const key of ['played','won','drawn','lost','points','scored','conceded','difference','cleanSheets']) {
      expect(stats.home[key]+stats.away[key]).toBe(stats[key]);
    }
    expect(JSON.stringify(season)).toBe(original);
  });
  it('shows only earned, capped scouting gains for actual trainees', () => {
    let journal = createFootballCareer(club.id);
    const roster = getFootballClubRoster(club);
    const forward = roster.find(p => p.id === journal.nextLineup[4]);
    const substitute = roster.find(p => p.role === 'DEL' && p.id !== forward.id);
    expect(getFootballManagerTeamStats(club,replayFootballCareer(journal).season).players.every(p => p.scoutingGrowth.length === 0)).toBe(true);
    journal = editFootballCareer(journal,{training:'shooting'}).journal;
    journal = playFootballCareerRound(journal).journal;
    const {season} = playFootballCareerRound(journal);
    const stats = getFootballManagerTeamStats(club,season);
    expect(stats.players.find(p=>p.id===forward.id).scoutingGrowth).toEqual([{key:'shooting',label:'Remate',base:forward.scouting.shooting,value:forward.scouting.shooting+1,gain:1}]);
    expect(stats.players.find(p=>p.id===substitute.id).scoutingGrowth).toEqual([]);
    expect(Object.isFrozen(stats.players.find(p=>p.id===forward.id).scoutingGrowth)).toBe(true);
  });
  it('resets season appearances but retains earned career XP after renewal', () => {
    let journal = createFootballCareer(club.id);
    const starter = journal.nextLineup[0];
    for(let i=0;i<10;i++) journal=playFootballCareerRound(journal).journal;
    const {season} = startNextFootballSeason(journal);
    const stats = getFootballManagerTeamStats(club, season);
    expect(stats.played).toBe(0);
    expect(stats.home.played+stats.away.played).toBe(0);
    expect(stats.players.find(p=>p.id===starter)).toMatchObject({starts:0,fatigue:0,progression:{xp:1000,level:3}});
  });
});
