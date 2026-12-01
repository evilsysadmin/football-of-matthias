import { useState } from 'react';
import { footballCompareSquadPlayers } from '../footballSquadScouting.js';
import './FootballSquadCompare.css';

// The component is keyed by club and scope: an XI-only identity must never
// remain selected when returning to the manager's five-a-side roster.
export default function FootballSquadCompare({ rows }) {
  const [leftId, setLeftId] = useState('');
  const [rightId, setRightId] = useState('');
  const comparison = footballCompareSquadPlayers(rows, leftId, rightId);
  if (rows.length < 2) return null;
  return (
    <details className="football-squad-compare" aria-label="Comparar futbolistas">
      <summary>Comparar futbolistas</summary>
      <div className="chess-football-entry__lineup-slots football-squad-compare__selectors">
        {[['Jugador A',leftId,setLeftId,rightId],['Jugador B',rightId,setRightId,leftId]].map(([label,value,setValue,other]) => (
          <label key={label}><span>{label}</span>
            <select aria-label={label} value={value} onChange={event => setValue(event.target.value)}>
              <option value="">Selecciona un jugador</option>
              {rows.map(player => <option key={player.id} value={player.id} disabled={player.id === other}>{player.name} · {player.role}</option>)}
            </select>
          </label>
        ))}
      </div>
      {comparison ? (
        <table className="football-squad-compare__table" aria-label="Comparación de atributos">
          <thead><tr><th scope="col">Atributo</th><th scope="col">{comparison.left.name}</th><th scope="col">{comparison.right.name}</th></tr></thead>
          <tbody>{comparison.attributes.map(attribute => (
            <tr key={attribute.key}>
              <th scope="row">{attribute.label}</th>
              <td className={attribute.difference > 0 ? 'is-higher' : ''}>{attribute.left ?? '—'}</td>
              <td className={attribute.difference < 0 ? 'is-higher' : ''}>{attribute.right ?? '—'}</td>
            </tr>
          ))}</tbody>
        </table>
      ) : <p>Selecciona dos futbolistas distintos de esta plantilla.</p>}
      <p>La comparación usa los perfiles visibles, no predice el resultado de un partido.</p>
    </details>
  );
}
