# Il Popolese

La lingua dei Sim di The People. Ogni parola ha un significato fisso; le frasi si costruiscono come in italiano, senza articoli né coniugazioni.

Le parole qui sotto sono generate da `data/lingua.json`: è lì che si aggiungono parole e frasi. Dopo aver aggiunto sillabe nuove, rilancia `python3 tools/genera_audio.py` per crearne la voce.

## Regole

- Ogni parola ha un solo significato e non cambia mai forma.
- L'ordine è quello dell'italiano: *mi nub tema* = "io non paura" = "non ho paura".
- Le domande salgono di tono (`?`), le esclamazioni scendono (`!` o `.`). I puntini fanno una pausa lunga.
- Il sosia dell'evento "Il Sim sbagliato" parla al contrario: *mi... ti.* diventa *.it ...im*.

## Vocabolario

| Popolese | Sillabe | Significato |
|---|---|---|
| **aa** | a-a-a | (urlo) |
| **amu** | a-mu | amore / ti voglio bene |
| **bela** | be-la | bello / bene |
| **bonu** | bo-nu | buono (da mangiare) |
| **bradun** | bra-dun | coraggio / forte |
| **bume** | bu-me | noia |
| **da** | da | sì |
| **dina** | di-na | oggi |
| **duma** | du-ma | casa |
| **fuga** | fu-ga | scappa |
| **fush** | fush | puzza |
| **gradi** | gra-di | grazie |
| **grok** | grok | brutto / male |
| **haha** | ha-ha | (risata) |
| **joku** | jo-ku | scherzo |
| **kami** | ka-mi | amico |
| **ke** | ke | qui |
| **kesh** | kesh | che cosa |
| **ki** | ki | chi |
| **kome** | ko-me | come |
| **lala** | la-la | (canticchiare) |
| **lavoka** | la-vo-ka | lavoro |
| **loz** | loz | là / fuori |
| **lumi** | lu-mi | luce |
| **mi** | mi | io / me |
| **mm** | mm | (mugugno) |
| **mora** | mo-ra | solo / triste |
| **nam** | nam | cibo |
| **namo** | na-mo | fame |
| **nebu** | ne-bu | ombra / figura |
| **nisha** | ni-sha | niente / nessuno |
| **nos** | nos | noi |
| **nosh** | nosh | buio / notte |
| **nub** | nub | no / non |
| **pisu** | pi-su | bagno / pipì |
| **pron** | pron | pronto (al telefono) |
| **simo** | si-mo | soldi |
| **speko** | spe-ko | fantasma |
| **stila** | sti-la | stelle |
| **sula** | su-la | ciao |
| **sulabo** | su-la-bo | arrivederci |
| **tema** | te-ma | paura |
| **ti** | ti | tu / te |
| **uf** | uf | uffa |
| **valo** | va-lo | aiuto |
| **vidi** | vi-di | guarda |
| **vo** | vo | andiamo / vai |
| **zirgo** | zir-go | alieno |
| **zozo** | zo-zo | sonno |

## Frasi

| Situazione | Popolese | Italiano |
|---|---|---|
| intro_coraggioso | *mi bradun! nub tema!* | Sono forte! Niente paura! |
| intro_coraggioso | *vo! nisha tema!* | Andiamo! Nessuna paura! |
| intro_normale | *sula! kome ti?* | Ciao! Come stai? |
| intro_normale | *sula! mi bela.* | Ciao! Sto bene. |
| intro_fifone | *ki... ki loz?* | Chi... chi c'è là? |
| intro_fifone | *valo... nosh...* | Aiuto... è buio... |
| greet | *sula!* | Ciao! |
| fame | *namo...* | Ho fame... |
| fame | *nam? nam?* | Cibo? Cibo? |
| energia | *zozo...* | Che sonno... |
| vescica | *pisu! pisu!* | Bagno! Bagno! |
| igiene | *mi fush...* | Puzzo... |
| divertimento | *bume... uf.* | Che noia... uffa. |
| sociale | *mi mora...* | Mi sento solo... |
| comfort | *grok... uf.* | Che scomodità... uffa. |
| ambiente | *duma grok...* | Che casa brutta... |
| chat | *kome ti?* | Come stai? |
| chat | *mi bela, gradi!* | Bene, grazie! |
| chat | *lavoka grok!* | Il lavoro va male! |
| chat | *duma bela.* | Bella casa. |
| chat | *nam bonu!* | Il cibo era buono! |
| chat | *kami!* | Amico mio! |
| chat | *simo... nisha simo.* | Soldi... niente soldi. |
| chat | *dina bela.* | Bella giornata. |
| chat | *da, da!* | Sì, sì! |
| chat | *nub!* | No! |
| chat | *kesh?* | Cosa? |
| chat | *vidi stila!* | Guarda le stelle! |
| joke | *joku! haha!* | Uno scherzo! Ah ah! |
| joke | *kesh? haha!* | Cosa? Ah ah! |
| hug | *amu...* | Ti voglio bene... |
| hug | *kami bela.* | Caro amico. |
| phone | *pron? sula! kome ti?* | Pronto? Ciao! Come stai? |
| phone | *da... da... sulabo!* | Sì... sì... ciao ciao! |
| phone_unknown | *pron? ...ki?* | Pronto? ...chi parla? |
| phone_unknown | *pron...? ki ke?* | Pronto...? Chi c'è? |
| dance | *lala! lala!* | La la! La la! |
| tv | *haha!* | Ah ah! |
| tv | *vidi!* | Guarda! |
| scream | *aa!* | AAAH! |
| who_there | *ki loz?!* | Chi c'è là fuori?! |
| what_is | *kesh?!* | Cos'è quello?! |
| ghost | *speko!* | Un fantasma! |
| alien | *zirgo!* | Un alieno! |
| shadow | *nebu! nebu!* | Le ombre! Le ombre! |
| no | *nub! nub!* | No! No! |
| help | *valo!* | Aiuto! |
| flee | *fuga!* | Scappa! |
| thanks | *gradi...* | Grazie... |
| hold | *mi ke! valo!* | Sono qui! Ti aiuto! |
| stunned | *mm... mm...* | Mmh... mmh... |
| work_leave | *lavoka... sulabo!* | Al lavoro... arrivederci! |
| home | *duma!* | A casa! |
| fake | *mi... ti.* | Io... sono te. |
