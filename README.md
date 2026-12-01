# Casetta Sim

Simulatore di vita 3D in stile *The Sims 1*, sviluppato con **Godot 4.7**.
![Casetta Sim](docs/screenshot.png)

Una famiglia di due Sim vive in una casetta: hanno bisogni da soddisfare, un lavoro da tenere e una casa che puoi arredare e ricostruire come vuoi.

> Progetto personale e amatoriale, ispirato ai simulatori di vita dei primi anni 2000. Non contiene materiale né marchi del gioco originale.

## Come avviarlo

1. Scarica [Godot 4.7](https://godotengine.org/download) (versione standard, non .NET).
2. Apri Godot, scegli **Importa** e seleziona il file `project.godot` di questa cartella.
3. Premi **F5** (oppure il pulsante ▶ in alto a destra).

La partita si salva da sola quando chiudi la finestra. Si salva anche con il pulsante **Salva** o con **F5** durante il gioco.

## Cosa c'è nella versione 0.1

**Modalità Vivi**
- Due Sim, Gino e Lucia, con 8 bisogni: Fame, Comfort, Igiene, Vescica, Energia, Divertimento, Sociale, Ambiente.
- Il rombo sopra la testa del Sim selezionato cambia colore con l'umore, dal verde al rosso.
- Clicca un oggetto per aprire il menu a torta delle azioni. Le azioni finiscono in una coda di massimo 6, e cliccandole le annulli.
- Interazioni tra Sim: chiacchierare, raccontare una barzelletta, abbracciarsi.
- **Libero arbitrio**: i Sim senza ordini scelgono da soli cosa fare, in base ai bisogni e alla distanza.
- **Lavoro**: si cerca al computer. Il pulmino passa alle 8:00 dal lunedì al venerdì e riporta il Sim alle 17:00. Ci sono 3 carriere con 4 livelli ciascuna, la promozione arriva dopo 4 giornate buone e il licenziamento dopo 3 note negative.
- Ogni 3 giorni arrivano le bollette. Se la vescica arriva a zero c'è una pozzanghera da pulire. Se l'energia finisce, il Sim crolla sul pavimento.
- Ciclo giorno/notte con sole dinamico e lampade che si accendono la sera.

**Modalità Compra**: 21 oggetti in 8 categorie, con le icone generate in 3D. Gli oggetti si ruotano con **R** e si possono vendere (rendono l'80% del prezzo) o spostare.

**Modalità Costruisci**: muri da trascinare lungo la griglia, porte, finestre, 5 tipi di pavimento, pittura dei muri in 8 colori, demolizione.

Il tempo si ferma nelle modalità Compra e Costruisci, come nel gioco originale.

## Comandi

| Comando | Tasti |
|---|---|
| Sposta la telecamera | WASD / frecce, oppure Maiusc + tasto centrale trascinato |
| Ruota di 45° | Q / E |
| Orbita e inclinazione | tasto centrale del mouse trascinato |
| Zoom | rotella |
| Pausa / velocità | Spazio, 1, 2, 3 |
| Modalità Vivi / Compra / Costruisci | F1 / F2 / F3 |
| Muri tagliati / alti / bassi | Tab |
| Ruota oggetto | R |
| Vendi oggetto selezionato | Canc |
| Annulla | Esc o tasto destro |
| Salva / Carica | F5 / F9 |

## Struttura del progetto

```
scenes/main.tscn            scena principale (tutto il resto è costruito da codice)
scripts/main.gd             assembla mondo, famiglia, telecamera e interfaccia; ciclo di gioco
scripts/autoload/game.gd    stato globale: tempo, soldi, modalità, salvataggi, tasti
scripts/autoload/catalog.gd dati: bisogni, carriere, pavimenti, colori, catalogo oggetti
scripts/world/lot.gd        griglia, muri sugli spigoli, pavimenti, navigazione A*
scripts/world/furniture.gd  oggetto piazzato: impronta, celle d'accesso, modello
scripts/world/car_pool.gd   pulmino del lavoro
scripts/sim/sim.gd          Sim: bisogni, coda azioni, movimento, lavoro
scripts/sim/sim_body.gd     corpo articolato e animazioni procedurali
scripts/sim/sim_action.gd   azione in coda
scripts/sim/autonomy.gd     libero arbitrio
scripts/modes/*.gd          input delle modalità Vivi, Compra, Costruisci
scripts/ui/*.gd             interfaccia, tema, icone del catalogo
scripts/camera/camera_rig.gd telecamera orbitale
shaders/ground.gdshader     prato procedurale con griglia
tests/                      test automatico e scatti di controllo
```

### Scelte principali

- **Oggetti data-driven.** Ogni oggetto del catalogo è un dizionario che contiene prezzo, impronta, azioni, celle d'accesso e modello. Il modello è un elenco di primitive 3D. Per aggiungere un oggetto basta una voce in `catalog.gd`, e più avanti i modelli potranno essere sostituiti con file `.glb`.
- **Muri sugli spigoli** della griglia, come in The Sims. La navigazione usa `AStar2D` con mosse diagonali che non tagliano gli angoli dei muri.
- **Simulazione a passi fissi** di mezzo minuto di gioco, così resta stabile anche alla velocità 3x.

## Test

```bash
# test automatico: casa, percorsi, azioni, lavoro, costruzione, salvataggio, 3 giorni simulati
godot --headless --path . res://tests/smoke_test.tscn

# scatti di controllo (richiede una finestra o xvfb)
godot --path . res://tests/screenshot.tscn -- /percorso/cartella
```

## Prossimi passi

- [ ] Modelli 3D veri (.glb) al posto delle primitive e animazioni con scheletro
- [ ] Abilità (cucina, meccanica, carisma…) richieste per le promozioni
- [ ] Relazioni tra Sim con punteggio di amicizia
- [ ] Creazione della famiglia (nomi, aspetto, personalità)
- [ ] Più piani, scale e tetti
- [ ] Oggetti che si sporcano e si rompono, il tecnico da chiamare
- [ ] Musica ed effetti sonori
- [ ] Esportazione per Windows, Linux e macOS
