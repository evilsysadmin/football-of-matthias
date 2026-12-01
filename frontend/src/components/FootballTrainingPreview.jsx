import { footballTrainingFatiguePreview } from '../footballManagerTraining.js';

export default function FootballTrainingPreview({ roster, lineup, fatigue, training }) {
  const rows = footballTrainingFatiguePreview(roster,lineup,fatigue,training);
  return (
    <details className="chess-football-entry__development" aria-label="Previsión de fatiga">
      <summary>Previsión de fatiga · Próxima jornada</summary>
      <p>Fatiga prevista si mantienes la alineación y el entrenamiento elegidos. No es una predicción del resultado.</p>
      <ul>{[...rows.filter(p=>p.starting),...rows.filter(p=>!p.starting)].map(p=>(
        <li key={p.id} data-training-preview-player={p.id}>
          <div className="chess-football-entry__player-card">
            <p><strong>{p.name}</strong> · {p.starting?'Titular':'Suplente'}</p>
            <dl className="chess-football-entry__scouting">
              <div><dt>Ahora</dt><dd>{p.current}%</dd></div>
              <div><dt>Al inicio</dt><dd>{p.kickoff}%</dd></div>
              <div><dt>Tras el partido</dt><dd>{p.after}%</dd></div>
            </dl>
          </div>
        </li>
      ))}</ul>
    </details>
  );
}
