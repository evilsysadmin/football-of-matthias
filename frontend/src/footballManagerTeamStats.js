import { getFootballClubRoster, getFootballFatigue } from './footballManagerRoster.js';
import { getDevelopedFootballRoster } from './footballManagerDevelopment.js';
import { getFootballEarnedScouting } from './footballManagerMatchRatings.js';
import { FOOTBALL_SCOUTING_ATTRIBUTES } from './footballPlayerProfiles.js';

function summarizeMatches(matches) {
  const won = matches.filter(m => m.outcome === 'V').length;
  const drawn = matches.filter(m => m.outcome === 'E').length;
  const lost = matches.length - won - drawn;
  const scored = matches.reduce((sum,m) => sum + m.scored, 0);
  const conceded = matches.reduce((sum,m) => sum + m.conceded, 0);
  return Object.freeze({
    played: matches.length, won, drawn, lost, points: won * 3 + drawn,
    scored, conceded, difference: scored - conceded,
    winRate: matches.length ? Math.round(won * 100 / matches.length) : null,
    cleanSheets: matches.filter(m => m.conceded === 0).length,
  });
}

// Read-only view of the existing replayed season, never a second journal.
// Goals belong to the team: the statistical simulator does not record scorers,
// assists, minutes, substitutions or individual match ratings.
export function getFootballManagerTeamStats(club, season) {
  const roster = getDevelopedFootballRoster(getFootballClubRoster(club), season.managerDevelopment);
  const ownResults = season.results.filter(r => r.homeId === club.id || r.awayId === club.id);
  const matches = ownResults.map(r => {
    const home = r.homeId === club.id;
    const scored = home ? r.homeGoals : r.awayGoals;
    const conceded = home ? r.awayGoals : r.homeGoals;
    return { home, scored, conceded, outcome: scored > conceded ? 'V' : scored === conceded ? 'E' : 'D',
      lineup: r.managerLineup || [] };
  });
  return Object.freeze({
    ...summarizeMatches(matches),
    home: summarizeMatches(matches.filter(m => m.home)),
    away: summarizeMatches(matches.filter(m => !m.home)),
    recentForm: Object.freeze(matches.slice(-5).map(m => m.outcome)),
    players: Object.freeze(roster.map(player => {
      const starts = matches.filter(m => m.lineup.includes(player.id)).length;
      const earned = getFootballEarnedScouting(player, season.managerDevelopment?.[player.id]);
      const scoutingGrowth = Object.freeze(FOOTBALL_SCOUTING_ATTRIBUTES
        .filter(({key}) => earned[key] > player.scouting[key])
        .map(({key,label}) => Object.freeze({key,label,base:player.scouting[key],value:earned[key],gain:earned[key]-player.scouting[key]})));
      return Object.freeze({ id: player.id, name: player.name, role: player.role,
        starts, fatigue: getFootballFatigue(season.managerFatigue, player.id),
        progression: player.progression, scoutingGrowth });
    })),
  });
}
