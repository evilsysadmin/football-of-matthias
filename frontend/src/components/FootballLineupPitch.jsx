import { footballLineupPitchRows } from '../footballLineupPitch.js';
import './FootballLineupPitch.css';

export default function FootballLineupPitch({ roster, lineup, fatigue, onSlot }) {
  const rows = footballLineupPitchRows(roster,lineup,fatigue);
  if (!rows.length) return null;
  return (
    <figure className="football-lineup-pitch">
      <figcaption>Quinteto titular · 1-2-1</figcaption>
      <div className="football-lineup-pitch__field" aria-label="Campo táctico del quinteto titular">
        <svg viewBox="0 0 320 300" preserveAspectRatio="none" aria-hidden="true">
          <rect x="7" y="7" width="306" height="286" rx="3" />
          <path d="M7 150H313M107 7V53H213V7M107 293V247H213V293" />
          <circle cx="160" cy="150" r="31" />
        </svg>
        {rows.map((p,i)=><button type="button" className="football-lineup-pitch__player" key={p.id}
          style={{left:p.x+'%',top:p.y+'%'}} onClick={()=>onSlot(i)}
          aria-label={'Editar '+p.position+': '+p.name+', fatiga '+p.fatigue+'%'}
        ><b>{p.role}</b><span>{p.name}</span><small>F {p.fatigue}%</small></button>)}
      </div>
      <small>Toca un futbolista para cambiar su titularidad. La formación y la simulación no cambian.</small>
    </figure>
  );
}
