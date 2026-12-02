import './FootballManagerDesk.css';
import { getFootballManagerTeamStats } from '../footballManagerTeamStats.js';

// Pure presentation: the journal remains the sole authority for the season.
export default function FootballManagerDesk({ club, season, seasonNumber, standings, onNavigate }) {
  if (!club || !season) return null;
  const stats = getFootballManagerTeamStats(club, season);
  const position = standings.findIndex((row) => row.id === club.id);
  const ownRow = standings[position];
  const finished = season.currentRound >= season.rounds.length;
  const fixture = finished ? null : season.rounds[season.currentRound]?.find(
    (match) => match.homeId === club.id || match.awayId === club.id,
  );
  const atHome = fixture?.homeId === club.id;
  const opponentId = atHome ? fixture?.awayId : fixture?.homeId;
  const opponent = season.clubs.find((row) => row.id === opponentId);

  return (
    <section className="football-manager-desk" aria-label="Panel del despacho">
      <header className="football-manager-desk__identity">
        <span className="football-manager-desk__crest" aria-hidden="true">{club.initials}</span>
        <div>
          <small>Despacho del míster · Liga</small>
          <strong>{club.name}</strong>
          <span>Temporada {seasonNumber} · Jornada {season.currentRound} de {season.rounds.length} · {finished ? 'Completada' : 'En curso'}</span>
        </div>
      </header>
      <div className="football-manager-desk__overview">
        <div className="football-manager-desk__fixture" aria-label="Próximo partido del club">
          <small>{finished ? 'Final de temporada' : 'Próximo partido'}</small>
          {fixture && opponent ? (
            <>
              <div className="football-manager-desk__versus">
                <strong>{atHome ? club.name : opponent.name}</strong>
                <b aria-hidden="true">VS</b>
                <strong>{atHome ? opponent.name : club.name}</strong>
              </div>
              <p>Jornada {season.currentRound + 1} de {season.rounds.length} · {atHome ? 'En casa' : 'A domicilio'}</p>
            </>
          ) : <p>{finished ? 'Liga completada. Consulta el balance.' : 'Calendario no disponible.'}</p>}
        </div>
        <dl className="football-manager-desk__metrics" aria-label="Situación en liga">
          <div><dt>Posición</dt><dd>{position < 0 ? '—' : String(position + 1) + 'º'}</dd></div>
          <div><dt>Puntos</dt><dd>{ownRow?.points ?? '—'}</dd></div>
          <div><dt>Jugados</dt><dd>{ownRow?.played ?? '—'}</dd></div>
        </dl>
      </div>
      <nav className="football-manager-desk__navigation" aria-label="Secciones del despacho">
        <button type="button" onClick={() => onNavigate(finished ? 'objective' : 'plan')}>Jornada</button>
        <button type="button" onClick={() => onNavigate('squad')}>Plantilla</button>
        <button type="button" onClick={() => onNavigate('table')}>Clasificación</button>
        <button type="button" onClick={() => onNavigate('results')}>Resultados</button>
        <button type="button" onClick={() => onNavigate('stats')} aria-controls="football-manager-team-stats">Estadísticas</button>
      </nav>
      <details id="football-manager-team-stats" className="football-manager-desk__stats" aria-label="Estadísticas del equipo" data-manager-section="stats">
        <summary>Estadísticas del equipo</summary>
        <dl className="football-manager-desk__stats-grid">
          {[
            ['Victorias', stats.won], ['Empates', stats.drawn], ['Derrotas', stats.lost],
            ['Goles a favor', stats.scored], ['Goles en contra', stats.conceded],
            ['Porterías a cero', stats.cleanSheets],
            ['Diferencia', stats.difference > 0 ? '+' + stats.difference : stats.difference],
            ['Victorias %', stats.winRate === null ? '—' : stats.winRate + '%'],
          ].map(([label, value]) => <div key={label}><dt>{label}</dt><dd>{value}</dd></div>)}
        </dl>
        <p>Últimos cinco partidos: {stats.recentForm.length ? stats.recentForm.map(value => ({V:'Victoria', E:'Empate', D:'Derrota'})[value]).join(' · ') : 'Sin partidos todavía'}</p>
        <h3>En casa y a domicilio</h3>
        <div className="football-manager-desk__venue-stats" aria-label="Balance por sede">
          {[['En casa', stats.home], ['A domicilio', stats.away]].map(([label, record]) => (
            <section key={label} aria-label={label}>
              <strong>{label}</strong>
              {record.played ? <>
                <p>{record.played} {record.played === 1 ? 'partido' : 'partidos'} · {record.points} {record.points === 1 ? 'punto' : 'puntos'}</p>
                <p>V {record.won} · E {record.drawn} · D {record.lost}</p>
                <p>Goles a favor {record.scored} · En contra {record.conceded}</p>
              </> : <p>Aún no hay partidos.</p>}
            </section>
          ))}
        </div>
        <h3>Participación y evolución</h3>
        <p>Titularidades de esta temporada; nivel, XP y mejoras de scouting acumulados. Las mejoras de scouting se calculan para una futura integración con Godot; la liga actual usa ATQ, DEF y fatiga.</p>
        <ul className="football-manager-desk__stats-players">
          {stats.players.map(player => <li key={player.id}>
            <strong>{player.name} · {player.role}</strong>
            <span>{player.starts} {player.starts === 1 ? 'titularidad' : 'titularidades'} · Fatiga {player.fatigue}%</span>
            <span>Nivel {player.progression.level} · XP {player.progression.xp}</span>
            <progress aria-label={'Progreso al siguiente nivel de ' + player.name} value={player.progression.xpIntoLevel} max={player.progression.xpIntoLevel + player.progression.xpToNextLevel} />
            {player.scoutingGrowth.length > 0 ? <span data-earned-scouting>Mejoras: {player.scoutingGrowth.map(({label,base,value,gain}) => label + ' ' + base + ' → ' + value + ' (+' + gain + ')').join(' · ')}</span> : null}
          </li>)}
        </ul>
        <small>Resultados de la liga estadística. No se registran goleadores, asistencias ni minutos individuales.</small>
      </details>
      <small className="football-manager-desk__scope">Simulación estadística · Partidos Godot independientes.</small>
    </section>
  );
}
