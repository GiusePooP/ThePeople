# The People

Simulatore di vita 3D in stile *The Sims 1*, sviluppato con **Godot 4.7**… che a un certo punto smette di essere un simulatore di vita.

All'inizio si gioca come in un normale sim. Poi qualcuno guarda troppo a lungo nel telescopio, parla col proprio riflesso, carica troppo l'orologio o naviga nel deep web… e cominciano le stranezze: luci che tremano, oggetti spostati, qualcuno fermo in giardino a guardare la casa. Se non si smette, arriva **l'evento**, e i tuoi Sim possono morire.
![The People](docs/screenshot.png)

Una famiglia di due Sim vive in una casetta: hanno bisogni da soddisfare, un lavoro da tenere e una casa che puoi arredare e ricostruire come vuoi.

> Progetto personale e amatoriale, ispirato ai simulatori di vita dei primi anni 2000. Non contiene materiale né marchi del gioco originale.

## Come avviarlo

1. Scarica [Godot 4.7](https://godotengine.org/download) (versione standard, non .NET).
2. Apri Godot, scegli **Importa** e seleziona il file `project.godot` di questa cartella.
3. Premi **F5** (oppure il pulsante ▶ in alto a destra).

La partita si salva da sola quando chiudi la finestra. Si salva anche con il pulsante **Salva** o con **F5** durante il gioco.

## Numerazione delle versioni

Le versioni usano tre numeri (es. 0.8.1): l'ultimo cresce a ogni aggiornamento, il secondo per i passi più grandi. La 1.0.0 sarà il gioco completo.

## Novità della versione 0.10.9: si mangia con calma, il ladro, i tecnici a domicilio

**Cibo e piatti**
- **Mangiare:**
  - dura di più, e nel piatto (o nella ciotola) il cibo cala man mano che si mangia;
  - non si interrompe più quando mettete in coda altre azioni: il Sim finisce, poi fa il resto.
- **Colazione:** dal frigo, una ciotola di cereali col latte da mangiare a tavola. Di sua iniziativa il Sim la fa solo la mattina.
- **Piatto lasciato a metà:** il Sim si siede davanti al piatto e lo finisce lì, senza prenderlo e riposarlo.
- **Piatti sporchi:**
  - nessuno si siede più davanti ai piatti sporchi;
  - quando un Sim lava i piatti, raccoglie anche gli altri sparsi per casa e li porta al lavandino in una pila;
  - niente più piatti presi o posati attraverso i muri.
- **Spuntino:** finite le patatine, il sacchetto vuoto va buttato nel cestino.
- **Piatti cucinati:** fuori dal frigo restano buoni 12 ore.

**Ladro**
- Ci mette di più a rubare e cammina accucciato, piano, in punta di piedi.
- Chi lo vede in casa la prima volta si spaventa e scappa.
- Cliccando sul ladro lo si può affrontare: le possibilità di vincere dipendono dal Fisico. Se si vince il ladro scappa, e quello che aveva rubato torna al suo posto.

**Servizi**
- **Idraulico ed elettricista:** arrivano davvero, entrano e riparano tutto quello che c'è da riparare, sempre.
- **Giornale:** si può annullare e riattivare da "Chiama servizio". Il ragazzo dei giornali lo lascia fuori, davanti alla porta, mai dentro casa.
- **Bollette:** niente più addebito automatico ogni tre giorni; arrivano solo nella cassetta della posta.

**Oggetti**
- **Vasca e lavandini:** la vasca da bagno, il lavandino, il lavello e il lavabo col mobile sono cavi, con la conca vera. La vasca ha zampe di leone nuove e non c'è più il pezzo staccato vicino al rubinetto.
- **Frigorifero:** dentro è modellato, con ripiani, cassetto della frutta, la spesa e i balconcini con le bottiglie. Gli adesivi seguono lo sportello.
- **Cavalletto:** spostandolo, il quadro in corso o finito non si cancella più.
- **Libreria:** il Sim prende i libri stando davanti agli scaffali.
- **Pendolo:** il ticchettio e il Signor Mezzanotte solo se in casa c'è un orologio a pendolo.

**Vita del Sim**
- **TV:** "Guarda la TV" fa sedere il Sim su un posto libero da cui si vede lo schermo. Se non ce n'è, la guarda in piedi, davanti.
- **Lavoro:** mentre il Sim è fuori casa si possono mettere azioni in coda; le fa appena torna.
- **Computer:** la sedia scorre fin sotto il Sim.

**Mondo e interfaccia**
- Le macchine vanno veloci quando accelerate il tempo.
- I camion militari hanno il cassone piatto.
- Interfaccia 1: il clic funziona anche appena sopra la parte blu.
- Il tasto "Sfratta" del quartiere apre di nuovo la domanda.

## Novità della versione 0.10.8: 38 oggetti nuovi, modelli rifatti e scacchi animati

**Più di 10 oggetti per categoria: 38 oggetti nuovi**
- **Superfici:** tavolino da salotto, tavolo rotondo da bistrot, tavolo in vetro e acciaio, consolle d'ingresso, isola da cucina, scrivania moderna, tavolo da giardino con l'ombrellone.
- **Sedute:** sgabello da bar, sedia di design, sedia in vimini, sedia a dondolo, poltrona reclinabile, divano Chesterfield in pelle.
- **Camera:**
  - armadio a due ante (ci si può anche nascondere);
  - cassettiera, brandina pieghevole, letto a castello, toeletta con specchio;
  - baule dei ricordi.
- **Cucina:**
  - lavastoviglie, che lava tutti i piatti sporchi di casa;
  - microonde, macchina del caffè, tostapane;
  - lavello da cucina, dove si lavano i piatti;
  - dispensa a vetri.
- **Bagno:** lavabo con mobile e specchio, bidet, portasciugamani riscaldato, cesto della biancheria.
- **Elettronica:** televisore a schermo piatto, cabinato da sala giochi, radio d'epoca, ventilatore.
- **Hobby:** tapis roulant, sacco da boxe, banco col microscopio, macchina da cucire.
- **Decorazioni:** fontana a tre vasche.
- Molti oggetti nuovi sono varianti di quelli che c'erano e funzionano come loro (si siede, si dorme, si guarda la TV, ci si lava). Tutti hanno la loro scheda con nome completo e descrizione.

**Modelli rifatti, molto più dettagliati**
- Lavandino: a colonna, rubinetto a collo di cigno.
- Piano di lavoro: ante, cassetto, granito, alzatina, barattoli.
- Orologio a pendolo: il pendolo ora sta dentro la cassa col vetro, coi pesi; si ferma con il gioco in pausa.
- Libreria: libri di ogni misura, soprammobili.
- Cassetta della posta: con la bandierina.
- Lampioni stradali: d'epoca, con la lanterna.
- Barbecue: a bollitore, rifatto da zero.
- Vasca da bagno: con i piedi a zampa di leone, rifatta da zero.
- Sedia da ufficio: base a cinque razze, schienale sagomato, braccioli.

**Correzioni ai modelli**
- Telefono: la ruota numerica è inclinata dal lato giusto.
- Mobili contro il muro: non ci entrano più dentro.
- Frigorifero: niente più sfarfallio alla base.
- Letti: la coperta non entra più nel materasso.
- Doccia: soffione e tubo sono al loro posto.
- WC: c'è il tubo tra la cassetta e la tazza.
- Scrivania: il cassetto è completo.
- TV: il televisore è centrato sul mobiletto.

**Animazioni**
- Per lavare i piatti il Sim si mette attaccato al lavandino.
- **Cavalletto:** il quadro ora si dipinge dalla tela bianca al quadro finito, e non più al contrario.
- **Scacchi:** il tavolino è nuovo e si gioca in due, uno per lato:
  - seduti, se c'è una sedia rivolta verso il tavolino;
  - in piedi, se non c'è;
  - i pezzi si muovono davvero, a turno.
- **TV:** su una sedia girata male il Sim si siede rivolto verso la TV, di traverso ma mai con le gambe nello schienale. Il braccio col telecomando non entra più nel corpo, e la testa guarda lo schermo senza girarsi come un gufo.

**Interfaccia**
- Le icone di Compra scorrono in orizzontale su due file, come nel primo The Sims.
- Costruendo i muri, un paletto segue il mouse sugli incroci della griglia: verde per costruire, rosso con Ctrl per demolire.
- Il menù Giardino di Costruisci mostra le immagini delle piante, con prezzo al passaggio e scheda col doppio clic.
- L'icona della modalità Vivi è un avatar generico.

**Quartiere**
- Le case sull'isola sono girate verso la strada, col vialetto davanti.
- Sulla mappa si vede il lotto vero: la casa costruita, i suoi oggetti e il tetto, in miniatura.
- Lampioni nuovi e macchine che non si tamponano più.

## Novità della versione 0.10.7: il quartiere sull'isola

**Il quartiere: l'isola come nel primo The Sims**
- **Il menù principale ora è un quartiere:** l'Isola Sant'Elmo, in 3D.
  - Al centro c'è la strada ad anello, con i lampioni e le macchine che girano, e il parco con la fontana, le panchine, le aiuole e il chiosco della musica.
  - Sul promontorio c'è il faro col fascio di luce che gira; poi il pontile con le barche, la spiaggia con palme e ombrelloni, gli scogli, i gabbiani e il ponte verso la terraferma.
  - Tutto intorno ci sono **10 lotti**.
- **I lotti:**
  - **Case delle famiglie:** finestre accese al tramonto, giardino con piscina, altalena, stendino o orto, e la macchina sul vialetto.
  - **In vendita:** lotti vuoti coi picchetti, la casetta arredata, oppure le case lasciate da chi è stato sfrattato.
  - **Case disabitate**, se la famiglia è morta tutta: buie, con le lapidi in giardino e una finestra che ogni tanto si accende da sola.
  - **Lotti con un evento in corso:** nebbia e luci verdi.
- **Comandi sull'isola:** un clic su un lotto apre la sua scheda; tasto destro o Q/E per girare l'isola, rotellina per lo zoom.
- **Scheda della famiglia:** ritratti, soldi, giorno raggiunto, lavori, valore della casa e data dell'ultimo salvataggio, con i bottoni **Gioca** e **Sfratta**.
- **Bottoni fissi:** Nuova famiglia, Famiglie, Continua, Opzioni, Esci.

**Famiglie, sfratti e traslochi**
- **Nuova famiglia:** si crea la famiglia, col nuovo campo per il cognome, e si torna sull'isola per sceglierle la casa. Si parte con §22.000:
  - il lotto vuoto costa §2.000;
  - la casetta arredata costa §16.000.
- **Sfratta:** si sceglie se lasciare la casa in vendita (la famiglia incassa il suo valore) o demolirla (incassa i mobili). La famiglia finisce tra le **Famiglie senza casa**, con soldi, abilità, lavoro e ricordi.
- **Famiglie:** è la lista delle famiglie senza casa. Se ne sceglie una e i lotti che può permettersi si colorano di verde; un clic sul lotto, poi "Trasloca qui".
- **Vicini:** i Sim delle altre famiglie dell'isola diventano vicini, in aggiunta a quelli di sempre.

**Salvataggi**
- Niente più 4 slot: ogni lotto ha il suo salvataggio. "Salva" salva il lotto in gioco, e il salvataggio precedente resta come copia di riserva se il file si rovina.
- Dalla pausa:
  - "Ricarica" riapre l'ultimo salvataggio;
  - "Torna al quartiere" chiede se salvare prima.
- **Vecchi salvataggi:** i salvataggi delle versioni precedenti vengono sistemati su lotti liberi a caso. I file originali restano dove sono.

## Novità della versione 0.10.6: catalogo, visite e personalità come nel primo The Sims

**Catalogo come nel primo The Sims**
- Nel menù Compra ci sono solo le icone.
- **Passandoci sopra** compare il prezzo in una nuvoletta; **un clic** prende l'oggetto.
- Il **doppio clic** apre la scheda dell'oggetto, in basso a destra sopra la barra. Ha l'immagine grande, nome completo e prezzo, la descrizione del venditore con un po' di storia e qualche battuta, e in verde i voti da 1 a 10 (Comfort: 2, Energia: 8…) e le abilità che allena.
- Anche gli strumenti di **Costruisci** (muri, porte, finestre, pavimenti…) hanno la loro scheda con il doppio clic, con descrizione e consigli d'uso.

**Visite**
- **Pizza:** dal telefono, "Chiama servizio… → Ordina una pizza" (§40). Dopo circa un'ora suona il campanello: si paga e le fette finiscono sul tavolo, una per Sim. La pizzeria è aperta dalle 11 alle 23:30.
- **Donna delle pulizie:** si assume (o si disdice) da "Chiama servizio…". Passa ogni mattina alle 9: lava i piatti, asciuga le pozzanghere e butta i giornali. Costa §50 a visita.
- **Ladri:** di notte può entrare un ladro.
  - Se qualcuno è sveglio lo sorprende e lo fa scappare; altrimenti si porta via l'oggetto che vale di più, e al mattino se ne ha la notizia.
  - Il nuovo **Allarme antifurto** (Elettronica, §250) suona appena entra e chiama la polizia, che arriva con la sirena, lo arresta e lascia una ricompensa di §200.
  - Se c'è un ladro in casa, anche chiamare la polizia dal telefono lo fa arrestare.
- **Passanti:** sul marciapiede passa gente. Ogni tanto è un vicino che conosci e saluta chi è in giardino.

**Lavoro e posta**
- **Offerte di lavoro:** "Cerca lavoro" (giornale o computer) mostra un annuncio alla volta, con carriera, paga, orario e abilità che conta: lo si accetta o lo si rifiuta. Chi lavora già può cambiare lavoro.
- **Lettere nella cassetta:** il Comune premia chi arriva al livello 5 e al livello 10 di un'abilità, e la direzione manda un premio a ogni promozione. Le lettere si leggono da "Controlla la posta".

**Personalità**
- In "Crea la tua famiglia" ci sono i cinque tratti del primo The Sims: Ordinato, Socievole, Attivo, Giocherellone e Gentile, con 25 punti da distribuire.
- Ogni tratto cambia qualcosa:
  - i Sim ordinati mettono in ordine da soli e si sporcano meno;
  - i socievoli hanno bisogno di compagnia più spesso;
  - gli attivi hanno più energia;
  - i giocherelloni si annoiano prima;
  - i gentili fanno amicizia più in fretta.
- Il carattere (coraggioso, normale, fifone) resta com'era.

**Interfaccia**
- Il menù a torta ha al centro la testa del Sim che farà l'azione.
- **Consigli a comparsa** nelle prime ore di gioco: all'inizio, in Compra e Costruisci, al primo bisogno basso, al primo lavoro, al giornale, di notte e quando i soldi scarseggiano. Ognuno compare una volta sola; "Basta consigli" li spegne tutti.

**Animazioni e correzioni**
- **Pigiama:** prima di coricarsi il Sim si mette il pigiama (sempre dello stesso colore), e al risveglio si riveste.
- **Panca pesi:**
  - il Sim si siede a cavalcioni, una gamba per lato, girato dalla parte giusta, poi si sdraia;
  - il bilanciere sta nei palmi, non ai polsi.
- La coperta non "respira" più a gioco in pausa.

## Novità della versione 0.10.5: telefono, lavoro, malattia e interfaccia

**Telefono a sottomenù**
- Le voci del telefono sono raccolte in gruppi:
  - **Chiama un amico…**: si sceglie il Sim, poi "Parla con…" o "Invita…";
  - **Chiama emergenza…**: pompieri, polizia, medico;
  - **Chiama servizio…**: idraulico, elettricista, informatico, disinfestazione, spesa;
  - **Chiama il lavoro…**: giorno libero, malattia, dimissioni.
- Ogni sottomenù ha "Indietro".
- "Chiama un numero sconosciuto" ora si chiama **"Chiama per scherzo"**: tre scherzi in pochi giorni fanno arrabbiare qualcuno…

**Lavoro**
- **Giorno libero:** due a settimana sono gratis (non pagati). Al terzo arriva un avviso, si perde rendimento e si prende un richiamo. Al quarto si viene licenziati.
- **Datti malato:** la giornata è pagata, ma nei giorni feriali alle 11 passa il medico a controllare. Se il Sim non è malato (o non è in casa) può essere scoperto: perde rendimento, prende un richiamo e la giornata non viene pagata. Chi è malato davvero può continuare a chiedere giorni.
- **Licenziati:** chiede conferma prima.
- La pagina Lavoro è riassunta su due colonne, senza scorrere:
  - a sinistra carriera, livelli a tacche, paga e orario;
  - a destra promozione, richiami, giorni liberi della settimana e malattia.

**Malattia, medico, elettricista, informatico**
- Una casa sporca o il cibo andato a male possono far ammalare il Sim: stanchezza e meno comfort. Si guarisce da soli in pochi giorni, oppure subito chiamando il **medico** (§150), che porta il Sim in guardia medica per un paio d'ore.
- **Elettricista** (§200): ripara tutti gli elettrodomestici rotti.
- **Deep web:** allena la Logica, diverte e stanca di più, ma riempie il PC di malware. Il computer rallenta, diverte meno e alla fine si rompe. L'**informatico** (§180) toglie malware e hacker.

**Interfaccia**
- **Icone delle azioni** in coda per tutto, nello stile del primo The Sims:
  - le azioni sugli oggetti mostrano l'oggetto;
  - quelle sociali il ritratto dell'altro Sim;
  - le altre un'icona disegnata (cammina, pulisci, lavoro, telefono…).
- **Abilità** su due colonne, tutte visibili senza scorrere. Le statistiche hanno una pagina tutta loro, "Statistiche".
- **Desideri e paure** attorno al ritratto nell'interfaccia ad arco: 3 desideri a sinistra, 3 paure a destra, con icona e descrizione al passaggio del mouse; lampeggiano quando cambiano.
- **Relazioni:**
  - ritratto di ogni Sim;
  - barra dell'amicizia che parte dal centro, verde a destra e rossa a sinistra;
  - l'amicizia va da −100 a +100: le cattiverie la portano sotto zero e i rancori si spengono piano col tempo;
  - chi ti è antipatico non risponde al telefono;
  - con lui puoi provare "Chiedi scusa".

**Correzioni**
- Lo sturalavandini sta dentro la tazza del WC.

## Novità della versione 0.10.4: cucina, letto, bagno, lampade e terreno

**Cucina e tavola**
- **Piatti sul tavolo:** il piatto poggia sul piano, vicino al bordo davanti alla sedia, invece di galleggiare.
- **Prendere i piatti:** se davanti c'è una sedia il Sim la scosta, prende il piatto e la rimette a posto. Può prenderlo anche di sbieco, da una cella in diagonale.
- **Si riprende da dove si era rimasti:** mangiare, tagliare e cucinare interrotti lasciano il piatto mezzo pieno, il tagliere o la padella. Poi si continua da lì ("Continua a mangiare", "Riprendi a cucinare").
- **Cose dimenticate:**
  - la padella lasciata sul fuoco senza nessuno vicino può prendere fuoco;
  - il tagliere fuori dal frigo troppo a lungo marcisce;
  - i piatti sporchi (e quelli lasciati a metà) marciscono e attirano le mosche.
- **Fornello e frigo:** "Cucina un pasto" ora si sceglie dal frigorifero. Sul fornello restano "Pulisci", "Ripara" (quando è rotto) e "Smanetta". "Smanetta" richiede Manualità oltre 5: allena la Manualità ma può far partire un incendio.

**Spazzatura e giornali**
- Il sacco della spazzatura è più grande, e il Sim lo porta più lentamente perché pesa.
- I giornali marciscono entro un giorno. Quando li butta, il Sim li raccoglie e li porta davvero al cestino o al cassonetto.

**Letto**
- Nel sonno il Sim si gira sui fianchi, e la coperta lo segue. I piedi restano sotto la coperta.
- Alzandosi lascia il letto disfatto: "Rifai il letto" è un'azione a parte, e il letto disfatto toglie un po' di Ambiente.
- Ci si alza più in fretta, e la scena segue l'accelerazione del tempo.

**Suoni**
- In pausa si fermano tutti gli effetti, compreso il telefono che squilla.
- Col tempo accelerato gli effetti vanno più veloci e più acuti. Musica e interfaccia restano normali.
- Al telefono il Sim prima si gira verso l'apparecchio, poi prende la cornetta.

**Bagno**
- **WC:** tazza ovale, con tavoletta e coperchio in legno che ne seguono la forma.
- **Specchio:** lo specchio con la mensola non fa più parte del lavandino. Ora è un oggetto a sé ("Specchio da bagno con mensola") da appendere al muro, e ci si guarda dentro come nello specchio da terra.
- **Doccia e vasca:** non entrano più nei muri della casa.
- **Pulizie:** ogni oggetto ha la sua animazione:
  - il WC si pulisce con lo scopino, dopo aver alzato il coperchio;
  - il lavandino e la vasca con la spugna;
  - la doccia strofinando il vetro;
  - il fornello con lo straccio;
  - gli scarichi intasati si sturano con la ventosa;
  - le pozzanghere si asciugano col mocio.

**Lampade**
- Le basi delle lampade non entrano più nel pavimento.
- Il paralume è traslucido, si illumina con la luce della lampada e fa ombra: la luce piena esce sopra e sotto, attraverso il paralume ne passa meno.
- Nuove lampade:
  - **da terra:** lampada ad arco, lanterna di carta;
  - **da appoggiare:** lampada da tavolo, abat-jour colorata, lampada da scrivania;
  - **a soffitto:** lampadario a bracci, plafoniera. Con i muri abbassati spariscono, ma la loro luce resta;
  - **a muro:** applique, tubo al neon.
- Nuovo **comodino** (Camera), su cui appoggiare una lampada.

**Scrivania, computer e sedia**
- Scrivania, computer e sedia da ufficio ora sono tre oggetti separati, ognuno con la sua categoria e il suo prezzo.
- Il computer si appoggia su qualsiasi superficie a cui si può accostare una sedia: tavolo da pranzo, scrivania, banco da lavoro. Non va sul piano della cucina.
- Per usare il computer serve una sedia davanti, rivolta verso di lui. Il Sim scosta la sedia, si siede, la riaccosta e accende il computer.
- Lampade e computer si appoggiano sui mobili. Un mobile con qualcosa sopra non si sposta né si vende finché non lo si libera.

**Pavimenti e terreno**
- Al piano terra i pavimenti non sono più una lastra separata: dipingono direttamente i quadranti del terreno del lotto. Ci sono assi di parquet, fughe tra le piastrelle, cotto sfalsato e venature del marmo. I mobili poggiano a terra senza compenetrarsi.
- Nuovi pavimenti: parquet scuro e piastrelle a scacchi.
- Nuovo strumento **Terreno** in Costruisci. Trascinando si dipinge il terreno con terra battuta, ghiaia, sabbia, lastricato o prato fiorito. Con Ctrl si torna al prato.

**Interfaccia**
- Nuova icona per Costruisci: una casetta con la gru.

## Novità della versione 0.10.3: correzioni dal test generale

**Correzioni dal test generale**
- **Telescopio:** i tre piedi ora si uniscono in alto, sotto il cannocchiale.
- **Mano giusta:** quando tocca un oggetto (manopola del fornello, tasto dello stereo...) il Sim prima si gira verso l'oggetto e usa la mano dal lato giusto, senza incrociare il braccio davanti al petto.
- **Doccia:** il Sim si spoglia davanti alla doccia, poi entra. Quando esce si asciuga e si riveste fuori. Nudo è anche scalzo.
- **WC:** la tavoletta chiusa poggia sulla tazza.
- **Pisolino sul divano:** il Sim si rannicchia con la testa sul bracciolo e le gambe piegate, senza attraversare il divano.
- **Panca pesi:** posa rifatta. Il Sim è sdraiato con i piedi a terra ai lati della panca e il bilanciere sopra il petto, sempre tenuto tra le due mani.
- **Ritratti:** i Sim della famiglia non compaiono più tutti insieme nello stesso ritratto.
- **Spesa col libero arbitrio:** i Sim ordinano la spesa da soli quando il frigo è quasi vuoto e hanno fame, e portano in frigo le buste lasciate davanti alla porta. Prima morivano di fame.
- **Sonno col libero arbitrio:** i Sim vanno a dormire nel letto invece di fare pisolini sul divano e crollare la sera.
- **Pulmino:** se il rientro dal lavoro viene interrotto, il Sim torna alla fermata invece di restare a mezz'aria dentro il pulmino. Lo stesso vale quando si sale e durante la spesa a piedi.
- **Sim sovrapposti:** due Sim fermi nello stesso punto si spostano.
- **Interfaccia:**
  - nella scheda Lavoro "Disoccupato" non compare più due volte;
  - in Compra le schede degli oggetti stanno in due file intere e i nomi lunghi vanno a capo;
  - nell'interfaccia diario il biglietto con ora e soldi non galleggia più sopra la casa, e i tasti Vendi/Sposta non finiscono sotto la telecamera.
- **Convoglio militare:** ora si sente il motore.
- **Prestazioni:** i muri si disegnano con molte meno chiamate, circa il 40% in meno nella casa base.

## Novità della versione 0.10.2: transizioni, quarta parte

**Transizioni, quarta parte**
- **Interazioni tra due Sim sincronizzate:** chi comincia fa un passo verso l'altro, invece di comparirgli davanti. Nell'abbraccio le mani vanno davvero sulla schiena dell'altro, una sopra la spalla e una in vita. Nel batti il cinque le mani si incontrano a metà strada. Lo schiaffo arriva sulla guancia, per consolare si appoggia la mano sulla spalla, il solletico va sui fianchi. Tutto segue l'altro anche se è più alto o più basso.
- **Stringi la mano:** nuova interazione tra le gentilezze. I due Sim si stringono la mano destra e la scuotono un paio di volte.
- **Scale:** i piedi si appoggiano su ogni gradino, un piede sui pari e uno sui dispari. In salita il Sim si piega un po' in avanti, in discesa guarda dove mette i piedi. Una mano scorre sul corrimano.
- **Pulmino del lavoro:** ha un portellone scorrevole sul fianco. Quando arriva il Sim ci va incontro, il portellone si apre, il Sim sale il gradino ed entra. Al ritorno scende dal portellone e torna alla fermata. Il pulmino riparte solo dopo che il portellone si è richiuso.
- **Spesa:** il Sim si incammina lungo il marciapiede finché non esce dalla vista, invece di sparire alla fermata.
- **Cambio dei vestiti:** prima della doccia e del bagno il Sim si sfila la maglia dalla testa, e si riveste allo stesso modo prima di uscire. Al WC si abbassa i pantaloni e poi se li tira su.

## Novità della versione 0.10.1: transizioni, terza parte

**Transizioni, terza parte**
- **Porte di casa:** le porte adesso stanno chiuse. Si aprono quando un Sim ci passa vicino e si richiudono da sole dopo il passaggio. Le porte doppie si aprono tutte e due.
- **Fornello e barbecue:** il Sim gira la manopola per accenderli. Alla fine li spegne.
- **Stereo:** il Sim preme il tasto per accenderlo e alla fine lo spegne.
- **Panca pesi:** il Sim si siede sulla panca e si sdraia. Poi prende il bilanciere dal supporto. Alla fine lo rimette a posto, si tira su e si alza.
- **Pianoforte:** il Sim arriva di fianco alla panchetta e si siede davanti alla tastiera. Alla fine si alza.
- **Pisolino sul divano:** il Sim si siede, alza le gambe e si sdraia. Per alzarsi fa il contrario.
- **Oggetti in mano:** il Sim prende in mano gli attrezzi prima di usarli e li posa alla fine. Il pennello per il cavalletto, il martello per il banco da lavoro, il mangime per l'acquario, la boccetta delle medicine. Dalla cassetta della posta tira fuori la lettera.
- **Toccare le cose:** il Sim allunga la mano verso le cose che usa. Vale per il pendolo da caricare, le foto di famiglia, lo specchio, le bambole e i giocattoli.
- **Telescopio:** il Sim va all'oculare prima di guardare.
- **Lapide:** il Sim si inginocchia davanti alla lapide e alla fine si rialza.
- **Raccogliere da terra:** il Sim si china a prendere il giornale e i libri lasciati per terra, invece di farli sparire.

**Cosa manca ancora**
- Le interazioni tra due Sim sincronizzate (abbracci, strette di mano).
- I piedi appoggiati sui gradini delle scale.
- L'uscita di casa per andare al lavoro.
- Il cambio dei vestiti.

## Novità della versione 0.10.0: transizioni, seconda parte

**Transizioni, seconda parte**
- **Sedie e computer:** il Sim si mette accanto alla sedia, la scosta dal tavolo prendendola per lo schienale, ci si siede e poi si avvicina al tavolo. Alzandosi fa il contrario e rimette a posto la sedia. Al computer, una volta seduto, preme il tasto e lo schermo si accende; alla fine lo spegne. Vale anche per mangiare a tavola e per la TV vista da una sedia.
- **Divano e poltrona:** il Sim si mette davanti alla seduta, si gira e si siede. Alla fine si alza prima di andarsene. Se dopo deve fare un'altra cosa sulla stessa seduta, resta seduto.
- **WC:** il coperchio adesso sta abbassato. Il Sim lo alza, si gira e si siede. Alla fine si alza, tira lo sciacquone e riabbassa il coperchio.
- **Lavandino:** il Sim gira la manopola e l'acqua scorre dal rubinetto. Si lava, chiude e si scrolla le mani bagnate.
- **Vasca:** il Sim si spoglia, scavalca il bordo un piede alla volta e si siede nell'acqua. Per uscire si alza, scavalca di nuovo, si scrolla l'acqua e si riveste.
- **Telefono:** il Sim solleva la cornetta dalla forcella e compone il numero, poi parla. Alla fine riaggancia.
- **Libreria:** il Sim sfila il libro dallo scaffale (prima compariva in mano). Quando lo riporta, lo rimette sullo scaffale.

## Novità della versione 0.9.9: transizioni, prima parte

**Transizioni, prima parte: i Sim fanno davvero le cose**

Prima l'azione partiva di colpo: il Sim compariva dentro la doccia o sul letto. Adesso ogni azione ha un'entrata e un'uscita, e i mobili hanno parti che si muovono.
- **Doccia:** il Sim apre la porta a vetri, entra, si gira e la richiude. Finito, la riapre, esce, si gira e la chiude prima di andarsene.
- **Frigo:** il Sim apre lo sportello. Per lo spuntino prende il sacchetto dal ripiano e richiude, poi mangia. Per le altre azioni del frigo lo sportello resta aperto finché serve, poi lo chiude.
- **TV dal divano o dalla poltrona:** il Sim si siede e tira fuori il telecomando. Lo punta verso la TV e preme: la TV si accende e il telecomando sparisce. Alla fine la spegne allo stesso modo, se nessun altro la sta guardando.
- **TV in piedi:** il Sim preme il tasto sul televisore per accenderla e per spegnerla.
- **A letto:**
  - il Sim arriva accanto al letto, scosta la coperta, si gira e si siede sul bordo;
  - alza le gambe girandosi nel letto, afferra la coperta e si corica tirandosela addosso.
- **Al risveglio:**
  - il Sim si scopre, si tira su a sedere, si gira e mette i piedi a terra;
  - si alza, si stiracchia, si volta e rimette a posto la coperta.
  - Nel letto matrimoniale non tocca la coperta se l'altro sta ancora dormendo.
- Se l'azione viene annullata a metà, porte e sportelli tornano chiusi e la coperta torna stesa. Nelle emergenze (fuoco, fuga, spaventi) il Sim molla tutto subito, senza scenette.

## Novità della versione 0.9.8: animazioni nuove

**Animazioni nuove (prima parte: camminata e azioni di base)**
- **Niente più scatti tra un'azione e l'altra.** Il corpo ricorda sempre dove sono braccia, gambe, busto e testa. Quando cambia azione ci arriva con un movimento morbido, anche se l'azione di prima era a metà. I movimenti grandi durano un po' di più.
- **Sedersi e alzarsi** sono movimenti veri: il Sim si china in avanti, piega le ginocchia e si appoggia, con le mani sulle cosce. Alzandosi fa il contrario.
- **Andare a letto:** prima si siede sul materasso a gambe distese, poi si corica facendo perno sulle anche. Al risveglio si tira su a sedere e poi si alza.
- **Niente più teletrasporti:** quando il gioco mette il Sim sulla sedia, sul letto o davanti a un mobile, il corpo ci scivola in un attimo invece di comparirci. Anche le giravolte di colpo diventano rotazioni morbide.
- **Camminata nuova:**
  - il passo segue la strada fatta davvero, quindi i piedi non scivolano più;
  - il piede d'appoggio resta fermo a terra, quello in volo si stacca di punta e atterra di tallone;
  - il bacino sale e scende e ruota, il busto ruota al contrario, le braccia oscillano in opposizione alle gambe;
  - quattro andature: normale, **corsa** quando scappa, **trascinata e curva** quando è malato, **a braccia tese** da sonnambulo;
  - tra un'andatura e l'altra il passaggio è graduale;
  - quando porta un piatto o un libro lo tiene davanti senza farlo dondolare.
- **In piedi a riposo** respira, sposta il peso da una gamba all'altra, si guarda intorno fermando lo sguardo. Ogni tanto fa un piccolo gesto: mani sui fianchi, braccia conserte, guarda l'orologio, si stiracchia, si gratta la testa.
- **Azioni rifatte** con le mani che vanno davvero dove servono (bocca, orecchio, tastiera, padella, tagliere):
  - parlare: ogni frase un gesto diverso, che sfuma nel successivo;
  - telefonare: cornetta all'orecchio, l'altra mano che accompagna le parole;
  - mangiare in piedi o a tavola: pesca dal sacchetto o dal piatto, porta alla bocca, mastica;
  - leggere: libro tra le mani, ogni tanto gira pagina;
  - lavare, cucinare (il mestolo gira nella padella), tagliare (il coltello batte a ritmo);
  - usare gli oggetti, guardare la TV (ogni tanto ride), lavorare al computer (ogni tanto la mano va al mouse);
  - sonnecchiare seduto (ogni tanto si riprende), dormire (respira e gira la testa).
- **In versione cartone**, apposta:
  - **giocare al computer**: si sporge verso lo schermo e picchia sui tasti; ogni tanto esulta a braccia alzate, si mette le mani nei capelli o si attacca allo schermo;
  - **la doccia**: ancheggia, si strofina la testa, si insapona e canta nel "microfono".
- Le altre pose (abbracci, scherzi, litigi, ballo, eventi horror…) per ora sono come prima, ma anche loro entrano ed escono senza scatti. Le rifaremo nella prossima parte.

## Novità della versione 0.9.7: il sogno del magazzino e l'interfaccia nuova

**Il sogno del magazzino**
- Giocare troppe ore a **Gioca al computer** rovina il sonno. Il contatore è per ogni Sim.
  - Fasi 1-3: il Sim dorme meno bene e si dimena nel letto. Smettendo di giocare per qualche giorno si torna indietro.
  - Fase 4: il sonno disturbato è più frequente e ogni tanto si sveglia di soprassalto.
  - Fase 5: dormendo può partire il sogno. Non si salta.
- **Il sogno:** un supermercato-magazzino in prima persona, sei ondate fino all'alba. Pistola, fucile a pompa, mitra, scaffali da spingere e, dopo 12 abbattuti di fila senza farsi colpire, il bombardamento a chiamata (Q).
- **Chi c'è:** solo i mostri che il Sim ha già incontrato (ombre, alieni, fantasma, l'altro). Chi non ne ha mai visti sogna il negozio: clienti, dipendenti, poliziotti che sparano e, nell'ultima ondata, **il Direttore**, più alto degli altri, con la barra della vita sopra la testa. Ogni volta che lo colpisci te lo dice, in Popolese: non c'è blema.
- **Il magazzino cambia** con le maledizioni in corso: allagato con la fogna, al buio con le ombre, nella nebbia col quadro, vuoto e pieno di facce conosciute alla fine del mondo.
- **Sopravvivere fino all'alba** chiude la maledizione per sempre: quel Sim non sognerà più il magazzino.
- **Morire nel sogno** costa sanità e il sogno può tornare nelle notti successive. Nella fase 5, a volte, non ci si sveglia più.
- Console: `sogno [variante] [nome]` fa partire il sogno subito.

**Interfaccia nuova: tre vesti a scelta**
- Niente più barra in alto: lo schermo è della casa. La coda delle azioni sta in alto a sinistra, il resto in basso.
- Si sceglie la veste nelle opzioni del Menù («interfaccia»); cambia subito. Stesse informazioni e stessi comandi, aspetto diverso:
  - **Plancia ad arco** (predefinita): una plancia blu che sale in curva verso il medaglione col ritratto del Sim. Umore e sanità mentale riempiono due solchi attorno al ritratto; sotto ci sono ora, giorno, soldi e velocità. Le modalità sono bottoni rotondi sull'arco, la telecamera una rosa di bottoni. La coda delle azioni è una fila di bolle con l'oggetto da usare.
  - **Salotto anni '70**: un mobile radio di legno e ottone. L'ora su un quadrante, le velocità su tasti di pianoforte, i soldi su un display arancione. Il Sim è un cammeo ovale; umore, mente e bisogni sono termometri di vetro.
  - **Diario di notte**: niente pannello, solo cose appoggiate sullo schermo. Il Sim è una polaroid col nastro adesivo, l'umore una candela che si consuma, la mente un battito cardiaco. I bisogni sono scritti a penna su un foglio a righe, l'ora su un biglietto, le modalità sono timbri, la coda sono post-it.
- Il **ritratto** del Sim è una foto del volto fatta dal gioco; quelli della famiglia stanno accanto, un clic e passi a lui.
- **Quando la sanità mentale crolla l'interfaccia si rovina**, ogni veste a modo suo (sotto il 40% i primi segni, sotto il 15% tutto): la plancia perde colore, il vetro del medaglione si crepa, il ritratto ha gli occhi neri e i nomi dei bisogni si sfaldano; nel salotto il frontale ingiallisce e si macchia, l'orologio sbaglia i numeri e il cammeo si spacca; nel diario colano macchie d'inchiostro, i bisogni vengono cancellati a penna, la polaroid si spegne e qualcuno scrive a margine.
- Le **notizie importanti** (lavoro, morti, incendi, rapimenti, bollette…) arrivano in una finestrella al centro e il gioco si ferma finché non premi OK. Le altre sono una riga che sparisce da sola.
- L'elenco dei tasti ora sta nelle opzioni del Menù.
- Nelle opzioni c'è anche la **dimensione dell'interfaccia**, da 75% a 150%: rimpicciolisce o ingrandisce l'HUD e il menù di pausa. Se a una certa grandezza il pannello non sta più nello schermo, si ferma da solo alla misura più grande che ci sta.

**Correzioni**
- I muri tagliati e bassi tornano a funzionare: nelle case senza specchi restavano sempre alti.
- Nella pagina Relazioni «Conoscente», «Amico» e simili non si scrivono più in verticale.

## Novità della versione 0.9.6: il banco da lavoro e la bambola

**Il banco da lavoro costruisce**
- Nuova azione **Costruisci qualcosa** al banco da lavoro (Manualità): dopo un paio d'ore esce un oggetto a caso, che compare accanto al banco. Sedia, lampada, cavallino di legno, casetta per uccelli, scultura... o una bambola. Se in casa non c'è posto, l'oggetto si vende da solo.

**La bambola**
- Con la bambola si gioca ("Gioca con la bambola", "Pettinala"): Sociale e Divertimento. Quasi sempre è una bambola qualunque.
- **Raramente è maledetta.** Sale tenendola in casa e, di più, giocandoci. È fastidiosa, non assassina: è la sanità mentale che fa il resto.
  - Fase 1: si gira tra un'occhiata e l'altra.
  - Fase 2: cambia stanza; di notte ride.
  - Fase 3: la mattina è accanto al cuscino di qualcuno; le cose spariscono.
  - Fasi 4-5: dispetti continui (nasconde gli oggetti, apre il frigo, scrive sui muri, sveglia chi dorme). Se la si butta, la mattina dopo è di nuovo in casa.
  - Nelle fasi 1-3 basta venderla.
- **Rarissimamente è un bambolotto vestito da marinaio.** Dalla seconda notte, alle 22, si alza e cammina piano verso un Sim. Se lo raggiunge c'è una lotta: vincere dipende dal Fisico. Chi perde quasi sempre se la cava con graffi, paura ed energia a terra, ma può anche morire. Chi vince ogni tanto lo distrugge.
- **Come se ne esce:** bruciarla di giorno, quando non si muove. Di notte scappa dalle fiamme: il fuoco va quasi sempre a vuoto.

## Novità della versione 0.9.5: il quadro senza nome

**Il quadro senza nome**
- Sul cavalletto c'è una nuova voce: **Dipingi il quadro senza nome**. È il dipinto più lungo del gioco (tre volte un quadro normale) e mentre lo si dipinge si sveglia **Vael-Ghur, Colui che Dorme sotto il Mare**.
- È un evento **globale**. Le fasi 1-3 seguono la percentuale del quadro: nebbia che sale dal mare, la famiglia (e tutta la città) che fa lo stesso sogno, sette sul giornale. Quando il quadro è finito si salta alla **fase 4**: il mondo fuori comincia a crollare, fino alla fine del mondo al culmine.
- Non si può vendere né togliere dal cavalletto.
- Come si risolve:
  - nelle fasi 1-3 basta **distruggerlo**;
  - finito, non si lascia più distruggere: bisogna **dipingerci sopra** (serve Creatività alta) oppure **bruciarlo col rito** scritto nelle ultime pagine del **vecchio diario** (va letto mentre l'evento è in assedio).

**Altro**
- I test che dipendevano dal caso (il fuoco che si allarga, il contagio, il rifiuto di obbedire) ora sono affidabili: la 0.9.3 non era stata pubblicata per uno di questi.

## Novità della versione 0.9.4: la Morte agli scacchi e la paralisi del sonno

**La Morte agli scacchi**
- Chi gioca troppo spesso **da solo** a una scacchiera con **due sedie vicine** prima o poi trova un avversario. Gli indizi arrivano prima: il re nero girato verso la sedia vuota, un pezzo mosso di notte, un respiro dall'altra parte del tavolo.
- Dalla fase 3, mentre un Sim gioca, la sedia vuota si sposta e si siede **la Morte**. Il Sim non può alzarsi: cinque domande di logica, ne servono tre giuste. Con più **Logica** si scartano subito le risposte sbagliate (una con Logica 4, due con Logica 7).
- Chi vince la manda via. Chi perde ha **due giorni** per la rivincita: alla scadenza va alla scacchiera da solo, che lo voglia o no. Se perde anche quella, muore (solo lui).

**Paralisi del sonno**
- Raramente, verso le tre di notte, un Sim che dorme "si sveglia" ma non riesce a muoversi. Ai piedi del letto c'è una figura altissima e magrissima (o, a volte, solo un'ombra). Resta lì per un po', poi sparisce. Lascia meno sanità mentale ed energia. Più la mente è fragile, più capita.

## Novità della versione 0.9.3: pianoforte, fuoco e canale notturno

**Il pianoforte infestato**
- Al pianoforte ora si sceglie il genere: **classica, jazz, pop, moderna, antica**. Ogni genere suona in modo diverso (jazz in swing, pop ad arpeggi, moderna dissonante, antica lentissima in una scala strana).
- Suonare troppa **musica antica** sveglia il pianoforte. Nelle fasi 1-3, di notte, suona qualche nota da solo, sempre più spesso; si torna indietro cambiando genere e lasciando stare la musica antica per qualche giorno.
- Nelle fasi 4-5 non smette più di suonare, giorno e notte: non si può usare e sveglia chi dorme.
- Si risolve distruggendolo: **Smonta il pianoforte** (Manualità) o **Brucia il pianoforte**.

**Il fuoco**
- Un oggetto in fiamme si consuma in una quarantina di minuti e il fuoco passa agli oggetti vicini. Chi gli sta troppo vicino rischia di morire; il fumo sveglia chi dorme.
- **Spegni il fuoco** sull'oggetto in fiamme: si può fare a mano, ma si rischia di restare avvolti dalle fiamme (meno con Fisico e Manualità).
- **Chiama i pompieri** dal telefono: arrivano in una ventina di minuti e spengono tutto. Chiamarli senza motivo costa una multa.
- Un fuoco appiccato apposta (bruciare il pianoforte) resta sotto controllo e non si allarga.
- Incendi per caso: dal fornello (meno con la Cucina alta), dal barbecue, da un cortocircuito quando l'hacker si è preso la casa.

**Il canale notturno**
- Tra le 23 e le 4 la TV ha un canale in più: **Guarda il canale notturno**. Chi lo guarda troppo cambia, ognuno per conto suo:
  - fasi 1-2: fissa la TV spenta, mormora slogan, disegna simboli sui vetri;
  - fase 3: ogni tanto si rifiuta di obbedire, si gira verso di te e scuote la testa;
  - fasi 4-5: se ne va di casa per qualche giorno, come quando è al lavoro, e torna sfinito senza ricordare niente.
- Il giorno dopo il giornale racconta un fatto grave fatto da "un uomo" o "una donna" senza nome, e il canale sparisce per qualche giorno.

**Il canale d'emergenza**
- Nelle fasi finali di un evento globale la TV ha un solo canale: il segnale d'emergenza.

## Novità della versione 0.9.2: infestazione, fogna e acquario

**Infestazione**
- I piatti sporchi lasciati in giro dalla famiglia (6 o più per più di un giorno) attirano animali, uno nuovo per fase: mosche, formiche, scarafaggi, topi, ratti. Girano per casa e mangiano il cibo del frigo.
- Fino alla fase 3 basta pulire: smettendo, l'infestazione cala. La disinfestazione (dal telefono, §300) la fa scendere di due fasi.
- Dalla fase 4 arriva una **malattia** che si attacca a tutta la famiglia: chi è malato si muove e fa tutto più lentamente. Si guarisce prendendo le medicine dall'armadietto **ogni giorno per 7 giorni**; un giorno saltato fa ricominciare. Al culmine, senza medicine per tre giorni, si muore.
- Per uscirne nelle fasi 4-5 servono tutte e tre le cose: casa pulita, disinfestazione e nessun malato.
- I piatti lasciati dallo skinwalker non contano.

**La fogna**
- WC, lavandini, docce e vasche si sporcano a ogni uso e, sporchi, a volte si intasano. Nuove azioni **Pulisci** e **Sturalo** (Manualità). Il menù avverte quando un sanitario è sporco o intasato, e i Sim da soli non usano quelli intasati.
- Usarli intasati fa risalire l'**acqua nera**: trabocca, poi allaga la casa cella dopo cella (si ferma ai muri, passa dalle porte) e rovina gli oggetti che tocca, che vanno riparati.
- Si risolve chiamando **l'idraulico** (§250). Il pavimento poi va pulito.

**Acquario**
- I pesci vanno nutriti: dopo tre giorni senza cibo muoiono e galleggiano a pancia in su. Si ricomprano ("Compra pesci nuovi", §60).
- Ogni tanto tra i pesci nuovi ce n'è uno sbagliato: più grosso, verdastro, coi denti. Per ora si guarda e basta.

## Novità della versione 0.9.1: gli eventi li provochi tu

**Gli eventi non arrivano più col calendario: li provochi tu**
- Finché non fai la cosa sbagliata, The People è un normale simulatore di vita. Niente più declino a giorni: il mondo fuori resta normale anche dopo settimane.
- Ogni evento ha un suo **contatore**. Sale se continui a fare la cosa che lo provoca, e cala se smetti per qualche giorno:
  - **Invasione aliena**: il telescopio di notte, la frequenza vuota della radio.
  - **Notte eterna**: restare svegli di notte in una casa senza lampade, o con le luci saltate.
  - **Lo skinwalker**: guardarsi allo specchio e parlare con il riflesso.
  - **Il Signor Mezzanotte**: caricare troppo l'orologio a pendolo ("Carica l'orologio").
  - **Casa infestata**: un Sim che muore in casa (il vecchio diario e i numeri sconosciuti la accelerano).
  - **L'hacker** (nuovo): il deep web.
- Ogni evento passa per **cinque fasi**: segnali, presenza, manifestazioni, assedio, culmine. Con le fasi gli episodi diventano più frequenti, più lunghi e più gravi: nelle prime si fanno solo vedere, all'assedio cominciano a uccidere.
- **Fino alla fase 3 si torna indietro** smettendo di provocarlo. **Dalla fase 4 non si torna più indietro**: l'evento cresce da solo finché non lo risolvi. Intanto gli altri eventi restano fermi alla loro fase (oltre la fase 3, uno alla volta).
- Le stranezze di prima (passi, sussurri, telefonate mute, oggetti spostati, figure in giardino) adesso sono **indizi**: dicono, sempre meno velati, cosa sta provocando l'evento e come se ne esce. In una casa tranquilla non succedono.
- **Eventi globali** (alieni, notte eterna): fanno crollare il mondo fuori, con sirene, convogli militari e vicini che spariscono. Quello che succede nelle fasi finali resta anche dopo. **Eventi locali** (tutti gli altri): cambiano solo la casa, i suoni e la musica.

**Come si risolvono**
- Casa infestata: la **preghiera di liberazione** mentre lei è in casa (nelle prime fasi la allontana di una fase).
- Skinwalker: affrontare l'altro con abilità alte.
- Signor Mezzanotte: **fermare le lancette** mentre è fuori dall'orologio.
- Notte eterna: arrivare all'alba di una notte d'assedio **senza perdere nessuno**.
- Invasione aliena: **"Rispondi al segnale"** col telescopio, durante l'assedio (serve Logica).

**L'hacker**
- Addebiti sconosciuti sul conto, sempre con lo stesso codice. Poi mail strane, il computer che rallenta, il computer bloccato e il conto che si svuota ogni ora.
- All'assedio la casa obbedisce a lui: la TV si accende di notte e lampeggia un numero, saltano le luci, il frigo si spegne, lo stereo parte a tutto volume, gli elettrodomestici si guastano ("Ripara il guasto", con la Manualità).
- Al culmine, di notte, arrivano **due sicari**. Puoi affrontarli (conta il Fisico) o pagare (e torneranno). Chi perde muore o viene **rapito**.
- Se il rapito ha ancora qualcuno a casa, ogni sera l'hacker chiama per il **riscatto**: pagando torna a casa e l'hacker scende di una fase. Il rapito può anche scappare da solo, sempre più facilmente col passare dei giorni.
- Se il rapito era l'ultimo della famiglia, la partita continua nella casa vuota: per tre giorni c'è una scena di fuga al giorno, con prove sulle abilità, e poi è finita.
- Nelle prime fasi **"Installa un antivirus"** (con molta Logica) lo fa tornare indietro di una fase.
- Per fermarlo: **ripara il computer** (Manualità), **traccia la connessione** (Logica, e ricordarsi il codice degli addebiti), **chiama la polizia**. La banca restituisce metà di quello che ha rubato.
- Indizio: il codice degli addebiti è lo stesso che una voce legge dopo il fischio del modem, nelle telefonate mute.

**Altro**
- Nuova finestra di scelta per sicari, riscatto, fuga e tracciamento (il gioco va in pausa finché non scegli).
- Console: `maledizioni` mostra le fasi, `fase <evento> <0-5>` e `risolvi <evento>` le cambiano, `evento sicari` manda i sicari.

## Novità della versione 0.8.4: piani, scale e tetti

**Piani, scale e tetti**
- La casa può avere uno **scantinato** e **due piani** sopra il piano terra. Pulsanti per cambiare piano accanto a "Muri" (o **PagSu / PagGiù**); i piani sopra quello che guardi spariscono, quelli sotto restano coi muri alti.
- Nuovo strumento **Scale** in Costruisci: salgono verso il retro e si arriva nella cella dietro l'ultimo gradino. Sopra le scale il pavimento si apre (tromba delle scale).
- I Sim prendono le scale da soli: per usare un oggetto, parlare con qualcuno o andare in un punto di un altro piano, prima salgono o scendono. Anche il libero arbitrio considera gli oggetti di tutti i piani.
- Anche **vicini, ospiti, traslocatori e presenze** si muovono tra i piani: il Sim sbagliato ti segue su e giù per le scale, il Signor Mezzanotte e la donna pallida attraversano i solai, il pignoramento sale a prendere anche i mobili di sopra (le scale restano).
- **Tetti automatici** che seguono i muri esterni: a due falde, a padiglione o piano, con pendenza, lato del colmo e colore delle tegole scelti dallo strumento **Tetto**. Si vedono nell'ultima vista, sopra il piano più alto.
- Ai piani si arreda e si mettono muri solo sul pavimento; il solaio fa da soffitto al piano di sotto.

**Costruisci**
- **Ctrl + strumento demolisce**: Ctrl + Muro toglie i muri (con le loro porte e finestre), Ctrl + Porta o Finestra toglie solo l'apertura, Ctrl + Pavimento toglie il pavimento. Il pulsante Demolisci non c'è più.
- Strumenti con **icone a pixel** e descrizione al passaggio del mouse.
- **Porte e finestre nuove**: porta in legno, a vetri, a due ante, rustica; finestra piccola, grande, alta, con persiane. Si mettono solo su un muro che c'è già, e il muro tiene i colori di tutti e due i lati.
- Gli incroci dei muri non si compenetrano più e non hanno facce grigie. I pavimenti non sembrano più sepolti sotto il prato.

**Mondo e oggetti**
- Rimodellati vasca, WC, lavandino, frigorifero, tavolo, TV, stereo, pianoforte, lampada, telefono e telescopio. Il cavalletto ha le gambe giuste e non entra più nei muri.
- Convogli militari con jeep e camion telonati molto più dettagliati.
- **Pignoramento**: gli oggetti appoggiati su un mobile portato via vanno via con lui (i piatti sporchi non valgono niente). Niente più cose a mezz'aria.
- La pioggia copre tutta la mappa visibile, resta da vicino ed è più trasparente; in pausa si ferma a mezz'aria e riparte da lì. In Compra e Costruisci pioggia e suono sono fermi.
- La bara non si può comprare ed è in fondo alle Decorazioni. Cambiando categoria in Compra gli oggetti non lampeggiano più. Le musiche di Compra e Costruisci non hanno più il salto nel loop.

**Vita del Sim**
- **Conversazioni**: chi parla si avvicina e si guarda in faccia; l'altro interrompe quello che stava facendo (se non se ne sta andando) e aspetta. "Chiedi di…" e "Parla di…" usano il menù a torta.
- **Telefonate vere**: il telefono squilla e si risponde; chiamano vicini conosciuti per chiacchierare, numeri sbagliati, sondaggi... e altro. Il Sim alza la cornetta e la tiene all'orecchio; il telefono si usa solo da davanti.
- **Letto**: il Sim va sotto la coperta con la testa sul cuscino. **Vasca**: il Sim sta a un'estremità. **Doccia**: niente cintura e la censura si vede. "Usa il WC".
- **Libri**: per studiare, leggere un libro o il diario il Sim prende un libro vero, si siede se può (altrimenti legge in piedi) e alla fine lo rimette nella libreria. Se viene interrotto lo lascia per terra e la volta dopo va a riprenderlo (si può anche cliccare il libro e rimetterlo a posto). "Leggi il vecchio diario".
- **Giornale**: mette in pausa il gioco finché non lo chiudi, molte più notizie, annunci e oroscopi senza ripetizioni, carattere a pixel. Il Sim lo legge seduto se c'è una sedia libera.
- **Imprevisti del lavoro**: a fine turno capita qualcosa (diverso per ogni carriera e per ogni fase del declino) e si sceglie se rischiare, oppure il capo fa un quiz. Premi, giornate buone o storte, e quando il mondo crolla anche la mente vacilla.
- Il piatto lasciato alla scrivania del computer finisce sul piano della scrivania e si può cliccare. Quando le ombre sono fuori, il Sim scappa dentro casa, non fuori.

**Orrore**
- Il fantasma, prima del jumpscare, si ferma e si gira lentamente verso la telecamera. Se non è inquadrato non succede niente e torna a vagare.
- La barra della **sanità mentale** è sempre visibile.

**Salvataggi**
- Si possono **eliminare i salvataggi** da Carica e da Salva (con conferma).
- Nella schermata di fine partita c'è **"Carica partita"**.

## Novità della versione 0.8.3: debiti, meteo, relazioni e specchi veri

**Casa: muri, pavimenti e luce**
- Le texture di muri e finestre hanno la stessa grana (coordinate del mondo, niente più stacchi).
- **Ogni muro ha due lati** e si dipingono separatamente. Con **Shift** si dipingono tutti i muri della stanza da quel lato, e si riempie di pavimento tutta la stanza; in entrambi i casi c'è l'anteprima.
- Pulsante **"Luce: giorno/reale"** in Compra e Costruisci: si vede la casa come a mezzogiorno anche di notte.
- La **foto di famiglia** e l'**armadietto dei medicinali** ora si appendono al muro (lo specchio resta da terra).
- Le lampade non fanno più ombra sotto di sé. Passando col mouse su un oggetto compare un **sottile contorno**.
- Passare da una porta fa il suono della porta che si apre e si chiude.

**Specchio**
- Riflesso vero, da molto più lontano, con i muri interi anche quando sono tagliati. Quello che sta dietro lo specchio (muri, porte, finestre) non finisce più nel riflesso.

**Vita del Sim**
- Doccia e vasca: il Sim si spoglia e viene **censurato a pixel**; al WC solo le gambe.
- **Pianoforte**: il Sim si siede e suona brani veri (Fra Martino, Ah vous dirai-je maman, Inno alla gioia, Per Elisa), con più o meno errori in base alla Creatività.
- **Panca pesi**: il Sim si sdraia e solleva davvero il bilanciere. È molto faticosa, mette fame, è scomoda e fa sudare.
- **Abilità più lente**: servono circa 50 ore di attività per arrivare a 10 (vale per tutte).
- **Sonno**: letto singolo 8 ore per un ciclo completo, matrimoniale circa 7, di lusso circa 6. Coperta nuova, che ricade sui lati e respira col Sim. Il sonnambulismo capita al massimo una volta per notte.
- **Attività continue**: TV, PC, deep web, libro, radio, piano, cavalletto, scacchi, acquario e sonno vanno avanti anche oltre il 100 finché non c'è altro in coda.
- **Deep web**: restando collegati a lungo si rischia di essere derubati, poche centinaia la prima volta e sempre di più.
- Guardare la TV quando si è già seduti non fa più alzare il Sim per un attimo. Il fornello: il Sim sta più vicino e il mestolo entra nella padella. Annaffiare usa un **annaffiatoio** vero.
- La libreria è in Hobby; "Studia meccanica" diventa **"Studia manualità"**.

**Piatti**
- Un piatto lasciato sulla scrivania resta cliccabile. I piatti sporchi si **impilano** (fino a 5) e "Lava i piatti" lava tutta la pila.
- I tavoli sono raggiungibili da tutti i lati: il Sim prende il piatto dal lato più vicino.

**Spesa**
- Tornando dalla spesa a piedi, il Sim **mette per prima cosa la spesa in frigo**.
- La spesa ordinata arriva come **pacco davanti alla porta**: va portato in frigo. Se si interrompe il Sim mentre la porta, posa le buste a terra lì dove si trova: non si perdono.

**Vicini e relazioni**
- I vicini (e non solo) **non entrano finché non li inviti**. Nuove opzioni: Invita a entrare, Chiacchiera, Manda via, Congeda, Offri da mangiare, Mostra la casa.
- Quando conosci un vicino hai subito il suo numero di telefono.
- **Abbraccio** rifatto (vicini, con tutte e due le braccia); chi non ti è abbastanza amico rifiuta. Sopra le teste compare **+ o −** dopo ogni interazione.
- Nuove interazioni divise per tipo: **Parla di…, Chiedi di…, Gioca, Gentilezze, Scherzi e litigi** (complimenti, consolare, sasso-carta-forbice, braccio di ferro, scherzi, schiaffi...). I vicini hanno interessi e argomenti che non sopportano.
- Nuova pagina **Relazioni**: lo stato di ogni amicizia; chi è morto resta, in grigio con la croce.
- Nuova pagina **Lavoro**: posizione in carriera, requisiti per la promozione, orario e giorni.
- **Voci**: banche diverse per maschi e femmine, stessa velocità per tutti, un timbro personale (roca, nasale, dolce); con la mente a pezzi la voce si incrina.

**Debiti e pignoramento**
- Le bollette **non si pagano più da sole**. Dal secondo giorno di ritardo arriva la mora, ogni giorno.
- Poi chiama l'**agenzia di recupero crediti** (la mora si ferma): se non si risponde richiamano sempre più spesso; chi risponde viene avvisato che il pignoramento è imminente.
- Uno o due giorni dopo (se non c'è un altro evento) un **furgone** si ferma davanti a casa e **due traslocatori** portano via oggetti fino a coprire la bolletta. Se non basta e il Sim è in casa, si portano via anche i suoi vestiti (resta in mutande fino al mattino dopo); se non c'è nessuno, tornano il giorno dopo.
- Finché c'è il debito umore, socialità, divertimento e mente calano. Compra e Costruisci restano sempre usabili.
- Ogni pagamento fa il suono del **registratore di cassa**, ogni entrata quello delle monete.

**Strada e auto**
- La macchina per il lavoro **suona il clacson** all'arrivo e al ritorno, e di nuovo se nessuno esce.
- Le altre auto **si mettono in coda** dietro di lei (e dietro il furgone) e dopo pochi secondi suonano spazientite.
- Tutti i veicoli hanno **modelli più dettagliati** e **due fari**; le auto che passano hanno il **rumore del motore con effetto Doppler**.
- Marciapiede anche dall'altro lato, lampioni lungo tutta la via (anche fuori dal lotto, ma meno), linea tratteggiata dentro la strada.

**Meteo e stagioni**
- Ogni stagione dura una settimana e si comincia sempre d'**estate**. Le ore di luce cambiano con la stagione.
- Sereno, nuvoloso, pioggia, temporale (con lampi), nebbia, neve. La pioggia annaffia le piante all'aperto. Le previsioni sono sul giornale.
- Suoni ambientali: vento, uccelli (sempre più rari, spariscono nelle fasi finali), grilli, cicale, gufi, un cane lontano, le campane la domenica.

**Interfaccia**
- Orologio su tre righe, senza sovrapposizioni. Sotto la data non c'è più il nome dell'evento, solo un avviso vago: «Qualcosa non va.»
- Le notifiche di inizio evento non svelano di che evento si tratta.
- **Menu a torta** senza voci sovrapposte o sopra il centro.
- **Giornale** impaginato meglio: titolo centrato, colonne, foto, carta invecchiata, necrologi che crescono col declino.
- **Ultra automatica**: ora si può interrompere o rallentare (anche mentre il Sim è al lavoro) scegliendo una velocità o la pausa; con ">>>" riparte.

**Horror**
- **Skinwalker**: se entra da solo non dice più le frasi da dietro la porta; "Uccidi" c'è sempre quando è in casa, con le abilità che mancano; nelle notifiche è "l'altro"/"l'altra" + nome; niente notifiche di abilità o desideri per lui; le sue comparse finiscono nei ricordi dei Sim.
- Il rumore statico all'inizio degli eventi è molto più basso.
- Le **figure nere** compaiono solo nel menu di pausa, e sono molto più spaventose.
- **Rapimento alieno**: chi viene preso dal raggio senza essere paralizzato può divincolarsi (più facile se forte e lucido). Chi viene rapito di solito torna: non torna più solo nel 5% dei casi, di più con la mente fragile.

## Novità della versione 0.8.2: cibo vero, orto e inquietudini

**Cibo, spesa e rifiuti**
- Il **frigo è una dispensa vera**: ogni scorta ha quantità e scadenza e marcisce per conto suo (la spesa dura circa 5 giorni, frutta e verdura dell'orto un po' meno). "Controlla le provviste" mostra cosa c'è, quanto manca alla scadenza e cosa è andato a male (in rosso). Si usa sempre prima quello che scade prima.
- Mangiare consuma le provviste: spuntino 1 porzione, pasto veloce 2, pasto completo 3. Col frigo vuoto non si mangia.
- **Cucinare come in The Sims**: si prendono gli ingredienti dal frigo, si tagliano sul tagliere del piano di lavoro, si cuociono in padella sul fornello (mestolo che gira nella padella), si impiatta e si mangia. Il fornello non funziona più "da solo". Senza piano di lavoro si salta il tagliere, ma il pasto sazia meno (con un avviso).
- **Dove si mangia**: prima le sedie al tavolo da pranzo (il piatto va sul tavolo), poi le sedie a una scrivania o la sedia del computer, poi qualsiasi posto a sedere, infine in piedi.
- **Spesa**: al telefono o al computer (arriva dopo un paio d'ore) oppure a piedi, "Comprare provviste": il Sim esce per circa un'ora. Durante l'apocalisse diventa "Cercare provviste": è gratis, ma si torna con poco o niente, e c'è una piccola probabilità (meno dell'1% all'inizio, fino al 5%, di più con la mente fragile) di non tornare. Alla fine telefono e computer non servono più.
- Il cibo marcio fa **puzzare il frigo** (fili verdastri e mosche) e abbassa l'ambiente: "Butta il cibo andato a male" lo porta nella nuova **pattumiera da cucina** o nel **cassonetto** in strada (c'è sempre, come in The Sims). La pattumiera si riempie a ogni pasto e va svuotata nel cassonetto; piena, puzza.
- Fantasma e Signor Mezzanotte fanno andare a male il cibo; lo skinwalker apre il frigo e mangia con le mani.
- Piatti e pozzanghere non sfarfallano più col pavimento.

**Orto e giardino** (Costruisci → Giardino)
- Alberi da frutto (melo, ciliegio) e decorativi (quercia, abete): solo all'aperto, non si annaffiano e non muoiono.
- Ortaggi (pomodori, zucchine, lattuga), piante (cespuglio, felce) e fiori (rose, girasoli, tulipani): vanno annaffiati spesso, altrimenti seccano; una pianta secca si sostituisce pagando.
- Dopo circa una settimana alberi da frutto e ortaggi danno il primo raccolto, poi a intervalli. Il raccolto si porta in frigo (il Sim lo porta nel cesto) oppure si vende.
- Piante e fiori trascinati su un pavimento diventano **piante in vaso**; sul prato tornano normali (tenendo premuto Shift restano in vaso anche fuori).
- Nuova abilità **Giardinaggio**: raccolti più abbondanti.

**Inquietudini**
- Con la mente a pezzi, passando sui pulsanti della pausa il Sim parla: «Salvami, ti prego.» «Non spegnere. Fa buio.»
- Alle 3 di notte (quelle vere) i Sim se ne accorgono, e il fantasma è più probabile.
- Lasciando il gioco in pausa troppo a lungo, i Sim si girano lentamente verso di te. Quando riprendi, tornano come se niente fosse.
- Per un solo fotogramma: figure nere, o il mostro dell'ultimo evento.
- Le barre dei bisogni mentono, quando la mente cede (e si vede che qualcosa non va).
- Nella lista della famiglia il nome di chi è morto si sfalda.
- Notifiche di nessuno, che spariscono subito.
- Nel catalogo c'è una **bara**: §0, già pagata. Alla fine dell'apocalisse non si compra più niente.
- La **foto di famiglia** ritrae proprio la tua famiglia; quando qualcuno muore, la sua faccia viene graffiata via.
- Sonnambulismo, passi in casa quando tutti sono fermi, il telefono che squilla da solo con la voce di un vicino che non risponde più da giorni.
- Lo **specchio riflette davvero**; con la mente fragile, a volte il riflesso resta fermo e gira solo la testa per seguirti.
- La musica di Compra e Costruisci si guasta col declino: rallenta, si stona, salta.
- La **radio** dello stereo: chiacchiere, poi notizie sempre più strane, poi il segnale d'emergenza. Dopo, i **lampioni** della strada si spengono per sempre.
- Ricaricando dopo una morte, a volte c'è un dettaglio in più che prima non c'era.

**Altro**: mestolo orientato bene, scarpe più arrotondate.

## Novità della versione 0.8.1: il mondo che crolla, skinwalker, quadri e Signor Mezzanotte

- **Casa infestata** più breve: arriva solo di notte (se capita di giorno aspetta la mezzanotte), dura al massimo 3 ore e se ne va prima dell'alba; la donna pallida logora meno chi le sta vicino.
- **Fine partita**: quando muoiono tutti il gioco resta in pausa e ogni suono si ferma; tornando al menù principale non si sente più niente della partita.
- **Sonno** più rapido (letto singolo circa 5 ore, matrimoniale 4) e nuovo **letto a baldacchino** che ricarica in circa 3 ore.
- In Compra una **freccia gialla** indica il lato frontale dell'oggetto mentre lo si piazza o lo si sposta.
- **Pittura**: nuovo cavalletto con tela vera. Un quadro richiede molte ore e si fa in più sessioni (continua, ricomincia da capo); sulla tela compare davvero il dipinto, uno di 10 quadri inquietanti dipinti a pennellate (setole visibili, rilievo dell'olio e trama della tela). Il valore dipende da Creatività e Manualità; si vende dal cavalletto.
- **Orologio a pendolo**: il pendolo oscilla e a mezzanotte batte dodici rintocchi gravi e stonati.
- **Il Signor Mezzanotte** (evento raro e breve): dopo i rintocchi esce dall'orologio una figura altissima e ingobbita, con le ginocchia al contrario, un cilindro ammaccato, un quadrante crepato al posto della faccia (da una crepa guarda un occhio iniettato di sangue), un sorriso cucito e dita come lancette; si muove a scatti a tempo col ticchettio. Fa dispetti che tolgono parte dei bisogni. Se ne va all'una e mezza, oppure prima se un Sim "ferma le lancette".
- Con i **muri tagliati** la luce delle lampade non esce più in giardino.
- **Il mondo fuori crolla**: dopo circa una settimana si sentono in lontananza (a volume basso) sirene, allarmi, incidenti e urla, sempre più spesso. Per qualche giorno passano convogli militari, poi mai più. Le macchine passano sempre più veloci e sempre più rare, finché non passa più nessuno. Il giornale ne parla, poi smette di arrivare.
- **Vicini e amicizia**: i vicini sono sempre gli stessi e chiacchierandoci cresce l'amicizia. Al telefono si possono chiamare solo gli amici (e solo se rispondono) o invitarli a casa, ma non di notte, non mentre lavorano e non durante un evento. Col passare dei giorni rispondono sempre meno, a volte rifiutano di uscire, poi non rispondono più, a prescindere dall'amicizia.
- **Specchio, sonno e medicine**: parlare col proprio riflesso dà socialità ma toglie sanità mentale; dormire la fa recuperare. Nuovo **armadietto dei medicinali**: ridà sanità mentale ma toglie fame, energia e socialità, e troppe dosi ravvicinate possono uccidere. La barra della sanità mentale compare durante gli eventi e quando la mente del Sim è già scossa.
- **Lo skinwalker** (al posto del Sim sbagliato): se un Sim con la mente fragile parla troppo a lungo con lo specchio, il riflesso esce con la sua faccia (può anche bussare di notte o "tornare" dopo un rapimento alieno). Non si controlla ma vive come un Sim (mangia, dorme...), perseguita chi copia, lo deride con la sua voce e sporca la casa; stare nella sua stanza logora la mente. Se ne va dopo un paio di giorni, oppure lo si può uccidere con Fisico, Creatività, Logica e Manualità alti; se non basta, si infuria.
- **Musiche di Compra e Costruisci**, con dissolvenze incrociate tra una modalità e l'altra (mai due brani insieme).
- **Lingua**: nelle opzioni si sceglie italiano o inglese.
- **Menù**: le apparizioni sullo sfondo ora compaiono davvero (prima restavano invisibili per un errore) e, nella creazione della famiglia, il Sim sta nella stessa scena dello sfondo, tra nebbia, lampi e apparizioni.
- **Versione per Mac** (Intel e Apple Silicon): nella release c'è anche `ThePeople-vX-macos.zip`. L'app non è firmata da Apple: al primo avvio fai clic destro sull'app → **Apri** (oppure Impostazioni di Sistema → Privacy e sicurezza → "Apri comunque"). Se macOS dice che l'app è danneggiata, apri il Terminale ed esegui `xattr -cr "/Applications/The People.app"`.

## Novità della versione 0.8: sanità mentale, quartiere e vita del Sim

**Eventi più chiari e più paurosi**
- Ogni evento finisce da solo (casa infestata: una notte; notte eterna: 12 ore; alieni: 5 ore; sosia: fino all'alba) e c'è sempre una pausa di 2-3 giorni prima del successivo. Due eventi non si sovrappongono mai.
- Sotto l'orologio compare in rosso l'evento in corso; durante un evento Compra e Costruisci sono bloccati.
- **Sanità mentale**: durante gli eventi compare una barra viola accanto all'umore. È la vita del Sim: scende con gli spaventi e stando vicino alle presenze, sale stando insieme agli altri. A zero il Sim muore. Le morti istantanee sono rare (infarto per il fantasma, rapimento senza ritorno, portati via o trasformati dalle figure nere, ucciso dal sosia). Quando un Sim muore, un riquadro dice chi e perché.
- **Fantasma**: lamenti, urla, porte che sbattono, sussurri, luci che tremolano, apparizioni davanti alla telecamera e jumpscare (disattivabili nelle opzioni).
- **Alieni**: l'astronave passa bassa sul lotto col faro, si ferma oltre la casa, ha il suo ronzio; gli alieni scendono in un fascio di luce.
- **Il Sim sbagliato** non si controlla più: di notte bussa con la voce di un familiare (se gli apri entra), oppure "torna" dopo un rapimento alieno. Si caccia con "Caccia via".

**Vita di tutti i giorni**
- Gli ordini del giocatore annullano sempre le azioni che il Sim ha scelto da solo.
- Velocità come in The Sims (normale, veloce, ultra) + ultra automatica quando tutti dormono o sono fuori.
- Postino il lunedì con le bollette (si pagano alla cassetta; dopo 5 giorni c'è la mora), ragazzo dei giornali nei giorni feriali con la **Gazzetta del Popolo** da leggere, vicini che passano a salutare, macchine sulla strada.
- Pannello del Sim con **Abilità** (Cucina, Manualità, Carisma, Fisico, Logica, Creatività, Pulizia), statistiche, **Desideri e paure** e **Ricordi**. Le promozioni richiedono l'abilità giusta.
- Nuovi oggetti (categoria Hobby): scacchi, panca per pesi, cavalletto (i quadri si vendono), banco da lavoro, pianoforte, barbecue, acquario, orologio a pendolo; nuove azioni per libreria e specchio.
- Si può iniziare con il **lotto vuoto** e 20.000 simoleon.
- La telefonata interrotta interrompe anche il parlato; corretti il prato che si vedeva attraverso il pavimento e lo sfarfallio con lo zoom lontano.

## Novità della versione 0.7: menù principale, slot e vita quotidiana

- **Menù principale** all'avvio (continua, nuova partita, carica, opzioni, crediti, esci) con le apparizioni sullo sfondo; dal menù di pausa si può tornare al menù principale scegliendo se salvare o no.
- **4 slot di salvataggio**: "Salva" e "Carica" chiedono lo slot (con riepilogo famiglia/giorno/soldi e conferma di sovrascrittura). I vecchi salvataggi finiscono nello slot 1.
- **Velocità** x1, x3, x6.
- **TV dal divano** (se è nella stessa stanza), anche in due; **computer con sedia** (ora occupa 2x2); **pisolino** sdraiati sul divano; **a letto sotto le coperte**.
- **Cucinare**: compare la padella sul fornello e il Sim gira il mestolo; poi mangia col **piatto in mano**, seduto se c'è una sedia/divano libero. Lo spuntino si mangia dal **pacco di patatine**.
- **Piatti sporchi**: restano dove vengono lasciati, abbassano l'ambiente e vanno lavati al lavandino (clic sul piatto, o in autonomia); lavati spariscono.
- **Cassetta della posta** interagibile: una volta al giorno lettere, bollette, rimborsi... e qualcosa di peggio.
- **Ombre dinamiche** delle lampade su Sim e oggetti.
- **Nuovo fantasma** (donna pallida con abito lacero e capelli lunghi).
- Corretta la modalità "non PS1", in cui sparivano quasi tutti i modelli.

## Novità della versione 0.6: aggiornamento automatico

All'avvio il gioco controlla su GitHub se c'è una versione più recente. Se c'è, la propone: scarica solo il pacchetto dei contenuti (`ThePeople-update.pck`, pochi MB), si riavvia e la nuova versione è installata. La partita viene salvata prima del riavvio. Il controllo si può disattivare dalle **Opzioni**, che hanno anche il pulsante "cerca aggiornamenti adesso"; dalla console si usa `aggiorna`.

### Come pubblicare un aggiornamento

È automatico: basta aumentare `config/version` in `project.godot` (per esempio `0.6.1`) e fare il push su `main`. Facoltativamente si scrivono le note in `docs/release/v0.6.1.md`. Il flusso `.github/workflows/release.yml` gira su GitHub, lancia i test, esporta Windows e Linux, crea `ThePeople-update.pck` e pubblica la release `v0.6.1`.

Per farlo a mano: `tools/prepara_release.sh` crea gli stessi file in `build/release-<versione>/`, da allegare a una release con tag `v<versione>`. Il nome `ThePeople-update.pck` non va cambiato.

Note:
- Il gioco legge le release senza credenziali, quindi **il repository delle release deve essere pubblico**. Se vuoi tenere privato il codice, crea un repository pubblico solo per le release e cambia `REPO` in `scripts/ui/updater.gd`.
- Un aggiornamento `.pck` sostituisce script, scene e risorse. Non può cambiare `project.godot` (nuovi autoload, impostazioni del motore) né la versione di Godot: in quei casi i giocatori devono riscaricare il gioco completo.
- Per provare l'aggiornamento con un server locale: `THEPEOPLE_UPDATE_API=http://127.0.0.1:8765/latest.json godot --headless --path . res://tests/update_test.tscn`.

## Novità della versione 0.5: menù, console e strumenti

- **Menù di pausa** (Esc o pulsante **Menù**), sostituisce il vecchio tasto "Nuova": Riprendi, Salva, Carica, **Opzioni** (volume di musica, effetti e voci, grafica PS1, schermo intero, traduzione nei fumetti), **Crediti** ed **Esci dal gioco**. Uscendo, anche dalla X della finestra, il gioco chiede se vuoi salvare.
- **Console** (tasto `\` oppure F12) per provare il gioco: `soldi 5000`, `evento notte|alieni|fantasma|sosia`, `fine_evento`, `stranezza`, `tensione 80`, `ora 3:00`, `bisogni 10`, `dio`, `lavoro Gino`, `uccidi Gino`, `svela`, `parla chat`, `traduci sula`… Scrivi `aiuto` per l'elenco completo.
- **Compra**: tieni premuto su un oggetto e trascina per spostarlo. Con un oggetto selezionato, tieni premuto fuori da esso per ruotarlo di 90°, oppure trascina attorno per orientarlo. Anche gli oggetti nuovi si orientano trascinando prima di rilasciare.
- **Costruisci**: nuovo strumento **Demolisci**. Un clic su un muro, una porta o una finestra la abbatte; trascinando un rettangolo demolisci muri e pavimenti. Rende metà del prezzo.
- **Ctrl+Z** annulla l'ultima modifica in Compra e Costruisci, soldi compresi.
- **Chi è al lavoro non nota niente**: se tutta la famiglia è fuori casa le stranezze avvengono senza avvisi. Gli eventi grandi e pericolosi aspettano che qualcuno sia in casa.

## Novità della versione 0.4: audio e Popolese

- **Musica del menù**: carillon tranquillo leggermente stonato, archi lontani, nastro che ondeggia, qualche nota sbagliata e un sussurro nascosto. È in loop senza stacchi.
- **Lo sfondo del menù è vivo**: se resti fermo qualche secondo, in lontananza compare per una frazione di secondo qualcosa. Una figura nera, una folla, un fantasma, un alieno… oppure il Sim che stai creando.
- **Suoni dell'interfaccia** al passaggio del mouse e al clic, sia nel menù sia in gioco.
- **Il carattere si vede e si sente**: nell'anteprima il Coraggioso si mette in posa e mostra il bicipite, il Normale saluta, il Fifone si rannicchia tremando. Ognuno dice la sua frase.
- **Il Popolese**, la lingua dei Sim: una vera lingua inventata con [vocabolario e frasi](docs/popolese.md). Ogni frase corrisponde a quello che il Sim sta facendo o provando: fame, sonno, chiacchiere, telefonate, barzellette, spaventi, alieni, fantasmi. La voce è sintetizzata sillaba per sillaba con l'intonazione giusta, grave o acuta a seconda del Sim e più tremula per i fifoni. Nel fumetto compare anche la traduzione. **Il sosia parla al contrario.**
- Tutto l'audio è generato da `tools/genera_audio.py` (Python con numpy, scipy e ffmpeg), senza campioni esterni.

## Novità della versione 0.3: stile PS1 e "Crea la tua famiglia"

![Crea la tua famiglia](docs/crea_famiglia.png)

- **Crea la tua famiglia**: prima di iniziare crei da 1 a 4 Sim, ognuno con nome, sesso, corporatura, carnagione, acconciatura (corti, lunghi, coda, caschetto, ricci, rasati, calvo), colore di capelli e occhi, barba, vestiti (maglietta, camicia, felpa, canottiera; pantaloni, pantaloncini, gonna) e scarpe. C'è un'anteprima 3D che puoi girare trascinandola e un pulsante "tutto a caso". La schermata si riapre con **Nuova**.
- **Carattere**: **Coraggioso** (si spaventa la metà degli altri), **Normale** o **Fifone** (salta per ogni ombra e muore di paura più facilmente).
- **Sim più realistici, in stile PS1**: modelli low-poly con proporzioni umane, gomiti e ginocchia che si piegano, volti, capelli e vestiti dipinti in pixel-art. Le texture sono generate al volo dall'aspetto scelto.
- **Look da PlayStation 1**, ispirato agli horror di 616 GAMES: immagine a pixel grossi, colori ridotti con retinatura, vertici che "tremano" e texture senza filtro. Si attiva e disattiva col pulsante **PS1** o con **F4**, e la scelta resta salvata.

![Sim in stile PS1](docs/sim_ps1.png)

## L'orrore (versione 0.2)

Un **regista dell'orrore** tiene un livello di tensione nascosto, che sale ogni giorno e ogni volta che un Sim fa qualcosa che non dovrebbe fare. Il ritmo è un crescendo lento:

1. **Piccole stranezze**, più frequenti con la tensione e di notte: luci che tremolano, TV e computer che si accendono da soli, mobili girati, il telefono che squilla alle tre, un'ondata di gelo, una figura immobile in giardino, messaggi inquietanti.
2. **Eventi maggiori**: nessuno arriva da solo prima del giorno 3. Poi uno dei quattro viene programmato, e ognuno ha le sue regole per sopravvivere.
3. Durante gli eventi la nebbia sale, i colori si spengono e un ronzio grave riempie il silenzio.

### Gli eventi

| | |
|---|---|
| ![Notte eterna](docs/notte_eterna.png) | ![Invasione aliena](docs/invasione_aliena.png) |
| ![Casa infestata](docs/casa_infestata.png) | ![Il Sim sbagliato](docs/sim_sbagliato.png) |

| Evento | Cosa succede |
|---|---|
| **Notte eterna** | Il sole non sorge per 24 ore e l'orologio impazzisce. Una folla di figure nere circonda la casa e cresce col passare delle ore. |
| **Invasione aliena** | Luci nel cielo, poi l'astronave scende sopra la casa e sbarca gli alieni. Chi viene toccato resta paralizzato e il raggio traente lo solleva. |
| **Casa infestata** | Per due notti un fantasma attraversa i muri e gli oggetti impazziscono. Alle 3 cerca chi dorme. |
| **Il Sim sbagliato** | Compare un Sim identico a uno della famiglia, con lo stesso nome. Entro mezzanotte bisogna capire quale dei due cacciare di casa. |

<details>
<summary>Come sopravvivere (spoiler)</summary>

- **Notte eterna**: le figure si muovono solo quando non le inquadri, e non entrano nella luce di lampade, TV e computer accesi. Ogni tanto la corrente salta.
- **Invasione aliena**: tieni i Sim lontani dagli alieni. Se uno viene sollevato, clicca su di lui con un altro Sim e scegli **Tira giù!** prima che sia troppo tardi. I rapiti tornano all'alba… a volte.
- **Casa infestata**: non lasciare nessuno addormentato alle 3. Per liberarsi del fantasma, alla libreria c'è **Recita una preghiera di liberazione**.
- **Il Sim sbagliato**: il sosia non ha ombra, i suoi bisogni non cambiano mai e quando non fa niente fissa la telecamera. Con un altro Sim scegli **Caccia via di casa** sul sosia. Se sbagli, quello vero se ne va per sempre. Se non fai niente, a mezzanotte l'originale muore.
</details>

### Azioni proibite

Fanno salire la tensione e possono richiamare un evento:

| Oggetto | Azione | Richiama |
|---|---|---|
| Telefono | Chiama un numero sconosciuto | Casa infestata |
| Libreria | Leggi il diario del vecchio inquilino | Casa infestata |
| Computer | Naviga nel deep web | Il Sim sbagliato |
| Specchio da terra | Guardati allo specchio (alle 3 di notte: sicuro) | Il Sim sbagliato |
| Telescopio | Guarda le stelle (di notte) | Invasione aliena |
| Stereo | Sintonizza una frequenza vuota (di notte) | Notte eterna |

### Paura e morte

- I Sim spaventati urlano, perdono comfort, divertimento ed energia, se la fanno quasi addosso e **scappano**. Con l'umore a pezzi possono **morire di paura**.
- Ogni morto lascia una **lapide** col suo nome, dove i Sim possono andare a piangere.
- Se non resta nessuno della famiglia, la partita finisce.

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
| Piano di sopra / di sotto | PagSu / PagGiù |
| Demolisci (in Costruisci) | Ctrl + strumento |
| Ruota oggetto | R |
| Vendi oggetto selezionato | Canc |
| Grafica PS1 sì/no | F4 |
| Annulla | Esc o tasto destro |
| Salva / Carica | F5 / F9 |
| Menù di pausa | Esc |
| Console | \\ o F12 |
| Annulla (Compra, Costruisci) | Ctrl+Z |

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
scripts/sim/sim_body.gd     corpo low-poly articolato: fonde le pose e segue il Sim senza scatti
scripts/sim/sim_poses.gd    il catalogo delle pose (camminata, azioni) con mani e piedi messi a punto
scripts/sim/body_pose.gd    una posa del corpo come dato, e come si fondono due pose
scripts/sim/sequenza.gd     le scenette: passi con posa, spostamento, mano verso un punto, parti dei mobili
scripts/sim/transizioni.gd  le scenette di entrata e uscita di ogni azione
scripts/sim/sim_look.gd     opzioni di aspetto e carattere, valori casuali
scripts/sim/sim_textures.gd texture pixel-art di volto, vestiti e capelli
scripts/sim/mesh_util.gd    mesh a tornio low-poly
scripts/ui/create_family.gd schermata "Crea la tua famiglia"
scripts/ui/pause_menu.gd    menù di pausa, opzioni, crediti, uscita
scripts/ui/console.gd       console dei comandi
scripts/ui/choice_ui.gd     finestra di scelta (sicari, riscatto, fuga, tracciamento)
scripts/ui/updater.gd       controllo e download degli aggiornamenti
scripts/autoload/boot.gd    monta l'aggiornamento scaricato prima di tutto il resto
tools/prepara_release.sh    prepara zip e pacchetto di aggiornamento
scripts/modes/edit_history.gd  Ctrl+Z di Compra e Costruisci
scripts/render/ps1.gd       materiali in stile PS1
shaders/ps1*.gdshader       vertici tremolanti e filtro schermo
scripts/autoload/audio.gd   bus audio, musica, effetti
scripts/audio/lingua.gd     il Popolese: frasi e voce sillaba per sillaba
data/lingua.json            vocabolario e frasi del Popolese
tools/genera_audio.py       genera voce, effetti e musica
assets/audio/               audio generato
scripts/sim/sim_action.gd   azione in coda
scripts/sim/autonomy.gd     libero arbitrio
scripts/modes/*.gd          input delle modalità Vivi, Compra, Costruisci
scripts/ui/*.gd             interfaccia, tema, icone del catalogo
scripts/camera/camera_rig.gd telecamera orbitale
scripts/horror/horror_director.gd  regista dell'orrore: maledizioni, indizi, episodi, risoluzioni
scripts/horror/maledizioni.gd      contatori e fasi degli eventi (locali e globali)
scripts/horror/hacker.gd           l'hacker: furti, computer, casa, sicari, rapimento
scripts/horror/event_sicari.gd     i sicari dell'hacker
scripts/horror/infestazione.gd     piatti sporchi, animali, malattia e cura
scripts/horror/fogna.gd            sanitari sporchi e intasati, acqua nera, idraulico
scripts/horror/acquario.gd         pesci da nutrire (e qualche pesce sbagliato)
scripts/horror/pianoforte.gd       il pianoforte infestato (musica antica)
scripts/horror/fuoco.gd            incendi, spegnimento, pompieri
scripts/horror/fiamme.gd           le fiamme sopra un oggetto che brucia
scripts/horror/propaganda.gd       il canale notturno e il canale d'emergenza
scripts/horror/morte_scacchi.gd    la Morte alla scacchiera (domande di logica, rivincita)
scripts/horror/paralisi.gd         la paralisi del sonno
scripts/horror/quadro.gd           il quadro senza nome (evento globale)
scripts/horror/bambola.gd          il banco da lavoro che costruisce, la bambola e il bambolotto
scripts/horror/incubo.gd           il sogno del magazzino: sonno disturbato dai videogiochi, mostri incontrati
scripts/ui/sim_portraits.gd        i ritratti dei Sim, fotografati dal gioco
scripts/ui/hud_skins.gd            le tre vesti dell'interfaccia (plancia ad arco, salotto, diario)
scripts/ui/hud_art.gd              i pezzi disegnati delle vesti: plancia, archi, termometri, candela, battito
scripts/sogno/                     il sogno in prima persona (magazzino, armi, nemici, il Direttore)
scripts/horror/inquietudini.gd     dettagli inquietanti: lampi di un fotogramma, telefono, radio, lampioni
scripts/sim/cucina.gd              frigo come dispensa, catena di cucina, spesa, rifiuti
scripts/world/giardino.gd          orto e giardino: crescita, acqua, raccolto, vasi
scripts/world/mirror_view.gd       specchi che riflettono (e riflessi che smettono di imitare)
scripts/world/foto_famiglia.gd     la foto di famiglia disegnata a pixel
scripts/world/meteo.gd             stagioni, meteo, suoni ambientali
scripts/world/veicoli.gd           modelli dei veicoli, fari e motore (Doppler)
scripts/sim/socialita.gd           interazioni sociali, amicizie, interessi dei vicini
scripts/audio/pianista.gd          i brani suonati al pianoforte
scripts/horror/event_*.gd    i quattro eventi maggiori
scripts/horror/entities.gd   modelli di figure nere, alieni, fantasma, astronave
scripts/horror/horror_entity.gd  movimento delle presenze
scripts/horror/drone_audio.gd    suono d'atmosfera generato al volo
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

# test degli eventi paranormali (morti, salvataggi, sosia, rapimenti, fantasma)
godot --headless --path . res://tests/horror_test.tscn

# scatti di controllo (richiede una finestra o xvfb)
godot --path . res://tests/screenshot.tscn -- /percorso/cartella
godot --path . res://tests/horror_screens.tscn -- /percorso/cartella
```

## Prossimi passi

- [ ] Effetti sonori veri: passi, porte, urla, sussurri
- [ ] Altri eventi: la casa che cambia pianta, il vicino che non se ne va, la nebbia che mangia il lotto
- [ ] Indizi e diario di gioco per ricostruire cosa sta succedendo

- [ ] Modelli 3D veri (.glb) al posto delle primitive e animazioni con scheletro
- [ ] Abilità (cucina, meccanica, carisma…) richieste per le promozioni
- [ ] Relazioni tra Sim con punteggio di amicizia
- [ ] Creazione della famiglia (nomi, aspetto, personalità)
- [ ] Più piani, scale e tetti
- [ ] Oggetti che si sporcano e si rompono, il tecnico da chiamare
- [ ] Musica ed effetti sonori
- [ ] Esportazione per Windows, Linux e macOS

## Crediti

- Font [VT323](https://fonts.google.com/specimen/VT323) di Peter Hull, licenza SIL Open Font License (`assets/fonts/OFL-VT323.txt`).
- Tutti i modelli, le texture, la musica, gli effetti e le voci sono generati dal codice del gioco.
