# MESHing — stato di consegna (5 novembre 2026)

## Aggiornamento locale: candidata 3.0.21 e regressione completata

- Richiesta utente: eliminare la normalizzazione globale delle unita' e il
  recupero automatico delle intestazioni vuote; conservare le altre protezioni.
  Le chiavi vuote ora bloccano il preflight, senza inventare i campi.
- Poiche' su SAP2000 28.0 beta la tabella temperatura puo' usare l'unita' del
  database mentre `AreaObj.SetMatTemp` usa l'unita' corrente, il ripristino
  mantiene una conversione mirata. Sulla DLL del pacchetto, prova reale con
  unita' correnti Fahrenheit/database Celsius **PASS sia su SAP 27.1 sia su
  SAP 28.0**: 26,5 °F ripristinati. Prove isolate: import array triangoli
  e poligoni continua a segnalare errori per celle vuote; padding e CSV
  rimangono necessari. La V28 puo' ignorare la riassegnazione della procedura
  di progetto pur segnalando zero errori.
- Candidata locale `artifacts/candidate-v3.0.21/` con dieci asset; ZIP
  `MESHing-3.0.21.zip` SHA-256
  `a991718aea23f397a9331330296a33373e1be61f534ad886bb5f9456b35eeac9`;
  DLL del pacchetto/installata SHA-256
  `23c61320ea948bdcf76c8a6a7756ed202372565b60c37e2f27f8331789d19bc0`.
  Pacchetto, ZIP, help, upgrade simulato, conversione e menu host verificati;
  test Python 35 PASS/1 skip. La 3.0.21 e' installata localmente; rollback
  3.0.20 in `%TEMP%\opencode\meshing-before-3.0.21-7647788867194f67a5c5e4ec9b83cf76`.
- Completata la regressione con **barriera di nove host**
  (3 SAP2000 27.1, 3 SAP2000 28.0 beta, 3 CSiBridge 27.1): **36/36 Apply
  e 36/36 Undo per ciascun host, 216/216 PASS**. Coordinatore e risultati:
  `%TEMP%\opencode\meshing-3021-nine-host-matrix\run-nine-hosts.ps1`.
  I log registrano `NINE_HOSTS_READY` in entrambe le fasi e `FULL_MATRIX_PASS`.
  Riepiloghi SAP, conteggi Bridge e 10 checksum verificati anche separatamente.
  La fase Undo era gia' iniziata quando l'utente ha chiarito che, nelle
  successive regressioni, e' sufficiente verificarla con pochi casi mirati.
- La pubblicazione non e' stata eseguita. L'utente intende decidere domani
  dopo esito verde, senza ripetere prove: preservare esattamente gli asset
  testati e segnalare eventuali lacune/fallimenti anziche' pubblicare.

Leggere questo file all'inizio della prossima sessione; verificare sempre lo
stato corrente di Git/GitHub prima di agire, perché può essere cambiato.

## Stato corrente: MESHing 3.0.18 pubblicata come Latest

- Release: https://github.com/leonardobandini/MESHing/releases/tag/v3.0.18
- Tag annotato `v3.0.18` sul commit
  `c07a5b023c1ccfeac94ab7814c3fd2ebf5464c2e`; autore, committer e
  tagger con identita' GitHub richiesta. Dieci asset GitHub con digest SHA-256
  identici ai dieci asset locali in `artifacts/candidate-v3.0.18/`.
  Installer e alias Latest identici:
  `31df249ae82e5f2527285a6eee82b581e3cba30fd35848d7e7dc6df33fd27587`;
  ZIP sorgenti `00a0955448e6ebbf291871bfbeaee744e986ff98b91d9d57c94f6c7af88905bc`.
- Sulla DLL del pacchetto finale: **36/36 SAP + 36/36 Bridge PASS** (matrice
  completata riprendendo i casi non conclusi al primo tentativo); suite Python
  36 test, 1 skip; help IT/EN PASS, asset ZIP PASS. La prova Undo mirata
  3/3 per host appartiene alla precedente DLL della stessa candidata 3.0.18.
  GitHub API Latest conferma tag 3.0.18, release non draft e non prerelease.

## Stato storico: MESHing 3.0.15

- Release: https://github.com/leonardobandini/MESHing/releases/tag/v3.0.15
- Tag annotato `v3.0.15` sul commit `a4109191793ef0d6e937ada03691a0b74fc42a6a`,
  pubblicato su `origin/main`. Autore, committer e tagger verificati con
  l'identità GitHub richiesta.
- Dieci asset pubblicati: tutti i digest SHA-256 GitHub coincidono con i file
  locali in `artifacts/candidate-v3.0.15/`. Installer e alias Latest identici:
  `e269d9abd8f27e506ca31a881524d5f3453267a4aedada813e5937f1ac52aff5`.
  Sorgenti: `d0ad617225a719c3ae08bd84af77a014aefa78771ec9bc2661babb55e5029947`.
- Controlli ripetuti: 35 test Python PASS, 1 skip; help IT/EN PASS; ZIP estratto,
  verifica installer e due test-install consecutivi PASS. I 468 file di progetto
  nello ZIP sorgenti coincidono con quelli del tag; nessun file non tracciato incluso.
- API GitHub Latest conferma `v3.0.15`, non draft e non prerelease. Download
  `/releases/latest/download/MESHing-latest.zip` verificato con richiesta parziale
  HTTP 206. La candidata 3.0.15 era già installata localmente.
- Tentata sincronizzazione dei sorgenti pubblicati sul NAS: chiamata terminata
  senza esito verificabile. Ripetere `python tools/SyncMESHingNasArchives.py published`
  quando il NAS è disponibile; la copia candidata era già stata verificata.

## Stato storico: MESHing 3.0.7

- **MESHing 3.0.7 è pubblicata come Latest**:
  https://github.com/leonardobandini/MESHing/releases/tag/v3.0.7
- `origin/main` e il tag annotato `v3.0.7` puntano al commit
  `404743963c2a8f65a3e64b2c0c68adfde1452bda`. Autore, committer e
  tagger: `leonardobandini <86308008+leonardobandini@users.noreply.github.com>`.
- Dieci asset pubblicati con SHA-256 GitHub verificati contro i file in
  `artifacts/candidate-v3.0.7/`. Installer e alias Latest identici:
  `4a14a7efb565500f3858344f2942cfcf754fe942c20218a80d19d458bad5cf99`;
  ZIP sorgenti: `c3bb4f6864b1044bf16581a6c0ad16aeb775ba23ed47d7475dac0c6954f98333`.
  Il link `/releases/latest/download/MESHing-latest.zip` risponde HTTP 200.
- Installazione 3.0.7 sul PC verificata; test 36/36 SAP2000 e 36/36
  CSiBridge sulla DLL dello ZIP, senza Undo. Solo `AGENTS.md` e riferimenti
  storici/report/strumenti non tracciati rimangono fuori dal commit/release.

## Stato storico precedente: MESHing 3.0.6

- **MESHing 3.0.6** era pubblicata e contrassegnata **Latest**:
  https://github.com/leonardobandini/MESHing/releases/tag/v3.0.6
- Download mobile:
  https://github.com/leonardobandini/MESHing/releases/latest/download/MESHing-latest.zip
- Commit `232a0a7ec9d2a1029d375f783538dedff9118583` su `origin/main`;
  il tag `v3.0.6` punta al medesimo commit. Autore e committer verificati:
  `leonardobandini <86308008+leonardobandini@users.noreply.github.com>`.
- La release ha **10 asset**: ZIP installabile 3.0.6, alias
  `MESHing-latest.zip` identico, ZIP sorgenti, sorgenti Gmsh/MMG e i cinque
  rispettivi checksum. I digest GitHub coincidevano con tutti i file locali.
  Il link `/releases/latest/download/MESHing-latest.zip` rispondeva con
  redirect alla 3.0.6 e HTTP 200. La versione era installata anche localmente.

## Comportamento della 3.0.6

- **Genera** completa anche l'applicazione in memoria; il pulsante non cambia
  più in Applica. FAST è automatico quando supportato; il tab **Opzioni di
  backup** contiene la sola opzione backup numerato, inizialmente attiva.
- **Annulla mesh** riapre il modello salvato subito prima dell'ultimo Genera.
  Una nuova generazione dopo selezione di un'area chiede OK/Annulla e può
  sopprimere l'avviso nella sessione; il nuovo salvataggio sostituisce il
  precedente punto di Undo. Chiudere il plugin avvisa che l'Undo non sarà più
  disponibile; la mesh non viene salvata nell'host automaticamente.
- Corretto il falso avviso di sblocco dopo Undo causato dal reload gestito dal
  plugin. Il riepilogo di elementi creati e tempo impiegato rimane visibile
  fino alla selezione di una nuova area. Help IT/EN aggiornato.

## Verifiche della release

- Matrice ridotta **solo Genera**, tre SAP2000 27 e tre CSiBridge 27
  contemporanei, due casi per host: `nTEST006`, `020`, `024`, `025`, `028`,
  `033`. **6/6 SAP + 6/6 Bridge, 12/12 PASS**; originale SDB invariato.
  Script `tools/RunMESHingV306ReducedMatrix.ps1`, risultati locali in
  `%TEMP%\opencode\meshing-v306-reduced-six-host-20261030\`.
- Prova di due Genera consecutivi nello stesso modello SAP2000: PASS, risultati
  in `%TEMP%\opencode\meshing-v306-same-model-next-generate-final2\`.
- Test UI del riepilogo, verifica help e prova mirata del riblocco dopo
  `OpenFile` passati. Non è stata ripetuta l'ondata Annulla nella matrice
  ridotta: era stata verificata separatamente nella matrice completa precedente.
- Dettagli in `docs/MESHING_3_0_6_RELEASE.md` e `CHANGELOG.md`.

## Workspace e prossimo passo

- Al termine della pubblicazione `main` era sincronizzato con `origin/main`;
  rimangono file **non tracciati preesistenti** (documenti storici V2, modelli,
  strumenti/report locali). Non aggiungerli automaticamente a Git né agli ZIP.
- Questo handoff e il riferimento in `AGENTS.md` sono modifiche locali della
  sessione corrente, **non ancora committate né pubblicate**.
- Non ci sono ulteriori azioni richieste sulla release 3.0.6: attendere il
  prossimo riscontro/richiesta dell'utente prima di cambiare codice o release.

## Aggiornamento: MESHing 3.0.7 (30 ottobre 2026)

- La versione 3.0.7 è pronta nei dieci asset di
  `artifacts/candidate-v3.0.7/`. ZIP installabile e alias Latest identici:
  SHA-256 `4a14a7efb565500f3858344f2942cfcf754fe942c20218a80d19d458bad5cf99`.
  Archivio sorgenti corrispondenti:
  SHA-256 definitivo `c3bb4f6864b1044bf16581a6c0ad16aeb775ba23ed47d7475dac0c6954f98333`.
  Lo ZIP installabile è stato estratto, verificato e installato in prova;
  passaggio 3.0.6→3.0.7 verificato.
- Audit FAST→Standard in `docs/MESHING_3_0_7_RELEASE.md`: eliminati i
  fallback automatici; FAST usa CSV verificato per la riga di continuazione
  di un poligono sorgente su SAP2000/CSiBridge 27.1. Standard rimane soltanto
  nei due casi atomici che lo richiedono esplicitamente. La fixture completa
  madre→figlie ha passato 50/50 shell per ciascun host; la procedura di
  progetto esplicita non è verificabile nel fixture perché l'API SAP restituisce
  zero righe già prima di chiamare il plugin.
- Matrice **36/36 SAP + 36/36 CSiBridge, 72/72 PASS, senza Undo** ripetuta
  sulla DLL distribuita nello ZIP. Log sotto
  `%TEMP%\opencode\meshing-v307-package-full-apply-20261030\`; 34 FAST con
  commit diretto e 2 Standard espliciti per host, zero fallback. Eseguita
  anche sulla DLL di preparazione con esito 72/72. Originali atomici invariati.
- Commit, tag, push e release GitHub 3.0.7 eseguiti; 3.0.7 è Latest.
  I riferimenti storici V2 non tracciati e gli script relativi ai modelli
  privati 37 non appartengono alla release.
- La build 3.0.7 è stata installata da `artifacts/candidate-v3.0.7/MESHing-3.0.7.zip`
  in `%LOCALAPPDATA%\Programs\SAP2000QuadMesher`: installer `verify` PASS,
  DLL installata identica a quella del pacchetto, backend `--version` 3.0.7,
  COM e menu SAP2000/CSiBridge aggiornati. Copia precedente verificata in
  `%TEMP%\opencode\meshing-before-307-install-7f29e916dcd14e6d9a44835d5c675239`.

## Aggiornamento locale: candidata 3.0.12 e NAS (3 novembre 2026)

- La candidata **3.0.12 non è pubblicata**: dieci asset con checksum sotto
  `artifacts/candidate-v3.0.12/`; installer ZIP SHA-256
  `81595848ace09c027fbb7a7507ff495b34ff57320a02f372ad69a671599d52f3`.
  Default: 12 corde minime e O-grid larga 0,5 diametri. Il modello 40 su copia,
  ZIP estratto e test standalone hanno passato le prove. Aggiornamento locale:
  la 3.0.12 è stata installata dallo ZIP della candidata dopo verifica SHA-256;
  DLL, script Gmsh e backend installati coincidono con lo ZIP. Installer
  `verify` PASS, backend `--version` 3.0.12, COM e menu SAP2000/CSiBridge aggiornati.
- NAS confermato: `\\satoshi.b2\csi\MESHing`. Le sette versioni MESHing
  pubblicate (3.0.0, 3.0.1, 3.0.2, 3.0.4–3.0.7) sono ora archiviate con
  sorgenti Gmsh/MMG e checksum; la bozza 3.0.3 è esclusa. La cartella
  `candidate\3.0.12` è separata e periodicamente eliminabile. Dettagli e
  procedura di aggiornamento in `docs/NAS_BACKUP.md` e
  `tools/SyncMESHingNasArchives.py`. Nessun file della vecchia cartella NAS
  FEMesh è stato modificato.

## Aggiornamento locale: candidata 3.0.13 (3 novembre 2026)

- Corretto il conteggio O-grid: le corde della circonferenza interna crescono
  solo se la dimensione massima richiede corde più corte *sul foro* o per
  allineare giunti/simmetria; il bordo esterno può superare la dimensione
  nominale. Sul modello 40 su copie: 8 richieste → **8 su tutti gli otto fori**,
  default 12 → **12 su tutti**, con importazione FAST riuscita in entrambe le
  prove. Test Python 35 PASS, 1 skip; ZIP estratto/test-install PASS.
- `artifacts/candidate-v3.0.13/` contiene dieci asset locali non pubblicati,
  copiati e riverificati anche in `\\satoshi.b2\csi\MESHing\candidate\3.0.13`.
  Installer/alias SHA-256
  `e5a4087947dfec72ad74b9a3a2dc8f788a3873976d155338cf8ebd27edac6995`.
  La 3.0.12 resta sul NAS come candidata superata, non pubblicata.
- La sessione SAP2000 aperta dall'utente sul modello originale 40 è stata
  chiusa **senza salvare** tramite `ApplicationExit(false)` (codice 0) dopo
  test eseguiti in istanze isolate su copie. La candidata 3.0.13 è stata
  installata dallo ZIP locale: installer `verify` PASS; DLL, script Gmsh e
  backend identici allo ZIP; backend `--version` 3.0.13, COM e menu aggiornati.

## Aggiornamento locale: candidata 3.0.14 (3 novembre 2026)

- Minimo accettato e default del numero di corde portati entrambi a 8 in UI
  e backend; la larghezza O-grid default rimane 0,5 diametri. Sul modello 40
  su copia: **8 corde su tutti gli otto fori** e importazione FAST riuscita.
  Test Python 35 PASS, 1 skip, ZIP estratto/test-install PASS.
- `artifacts/candidate-v3.0.14/` contiene dieci asset locali non pubblicati;
  ZIP installer/alias SHA-256
  `72081d1d7cbff69952f5d7cc486101c2659acd9dba470f05bbb3fe772967e3b5`.
  Copia verificata sul NAS in `\\satoshi.b2\csi\MESHing\candidate\3.0.14`.
  Le candidate precedenti restano separate dall'archivio pubblico.
- La 3.0.14 è installata dallo ZIP della candidata: installer `verify` PASS,
  DLL/script Gmsh/backend identici allo ZIP, backend `--version` 3.0.14,
  COM e menu SAP2000/CSiBridge aggiornati. Non sono stati eseguiti commit né
  pubblicazioni GitHub.

## Aggiornamento locale: candidata 3.0.15 (4 novembre 2026)

- Z-order: riprodotta la regressione con finestre normali (non TopMost), in cui
  SAP2000 saliva sopra impostazioni e MESHing. `ShowHostModalFromPanel` mantiene
  ora SAP direttamente dietro al proprietario. Test sintetico sulla DLL
  installata: 3 finestre modali per oltre un secondo, PASS con proprietario
  normale e TopMost, ordine impostazioni → MESHing → host → altre applicazioni.
- Modello 41: prima mesh con 10 mm, foro BOLTS O-grid 20 mm e gruppo SHAFT
  applicata su copia. Durante il primo tentativo GUI/Excel nella stessa
  sessione, l'errore osservato era **JSON di tracing già esistente**, perché
  SAP aveva ereditato il percorso di tracing fisso dal processo di test; non
  dimostrava una corruzione delle tabelle. Il tracing ora conserva il primo
  JSON e assegna un nome univoco al successivo. Nella prova manuale successiva
  su una sessione pulita, l'utente ha completato un secondo Genera dopo la
  tabella GUI ed Excel, senza errore tabellare. Prova separata su DLL 3.0.15:
  due Genera in un unico processo SAP su due copie, lettura tabellare OAPI fra
  i due, 2/2 PASS e due JSON distinti. Non è stato modificato il protocollo
  FAST in assenza di un errore di sincronizzazione riprodotto.
- I tentativi manuali hanno provocato un salvataggio pre-mesh nel file originale
  `41\Steel_Plate.sdb`; esso è stato ripristinato dai backup verificati,
  SHA-256 originale `99D25BDA9AF2BDE2B366DCE65FFD877003F796A20A506E8F64195063637244A1`.
  I due stati modificati sono conservati sotto `%TEMP%\opencode\meshing41-...`
  come copie diagnostiche; i backup numerati creati in `41` non sono stati
  eliminati. Bitdefender ha bloccato la DLL temporanea `UIProbeInterop.dll`:
  non reiterare test GUI basati su DLL P/Invoke generate al volo.
- `artifacts/candidate-v3.0.15/` e
  `\\satoshi.b2\csi\MESHing\candidate\3.0.15` contengono i dieci asset
  non pubblicati, ZIP installer/alias SHA-256
  `e269d9abd8f27e506ca31a881524d5f3453267a4aedada813e5937f1ac52aff5`.
  La candidata 3.0.15 è installata localmente; `verify` PASS, DLL/script/backend
  identici allo ZIP, backend `--version` 3.0.15 e COM verificata. La release
  GitHub Latest resta 3.0.7.

## MCP del repository gemello (sessione successiva)

- L'utente chiede che MESHing usi il MCP versionato nel repository fratello
  `../csi-fem-assistant`. Il file locale e Git-ignored `opencode.json` punta
  alla sua `.venv` e imposta `PYTHONPATH` al repository sorgente; non e' stata
  copiata alcuna implementazione MCP in MESHing. `AGENTS.md` contiene la regola.
- Verificati `opencode mcp list` (server connesso) e un vero client MCP stdio
  da MESHing: `csi_get_system_status()` risponde versione **0.14.0**, 20 tool.
  Il wrapper `comtypes.gen.CSiAPIv1` del venv era obsoleto rispetto alla
  typelib CSI installata: rigenerato puntualmente tramite `GetModule` sul file
  `SAP2000 27/NativeAPI/x64/CSiAPIv1.tlb`, senza modificare i sorgenti gemelli.
  Riavviare OpenCode prima di aspettarsi i tool MCP nella sessione: la
  configurazione non viene ricaricata a caldo.

## Candidata locale MESHing 3.0.18 (9 novembre 2026)

- Le diagnostiche prima di Genera (aree non complanari e nodi vicini) sono
  riunite in un'unica opzione nella terza scheda **General options / Opzioni
  generali**, inizialmente attiva. La percentuale sui nodi e' configurabile,
  default 5% del passo massimo, e viene ricordata. La seconda scheda si chiama
  **Additional meshing options / Opzioni aggiuntive di meshatura**.
  Disattivare la diagnostica non disattiva il controllo Gmsh dei triangoli
  quasi allineati, ancora obbligatorio prima di FAST. Help IT/EN e screenshot
  della nuova scheda aggiornati.
- Pacchetto locale `artifacts/candidate-v3.0.18/` con dieci asset e checksum:
  ZIP installabile e alias Latest identici, SHA-256
  `5b3da022d6e1b255e6c0bb7acbd2bda243d8720210c13709b237782451294b9c`.
  Sorgenti ZIP SHA-256
  `609b1037005587695edf8c630f925fe8fa52eb8ed8155dee971bc8a0cf6e92cb`.
  Questa era la situazione precedente alla pubblicazione.
- Candidata installata localmente dallo ZIP versionato e verificata contro
  DLL, backend binario/script, help e registrazione COM. Il backend installato
  dichiara 3.0.18. Copia di rollback 3.0.17 in
  `%TEMP%\opencode\meshing-before-3.0.18-fa3598e976d74133a91ac9d7e443e643`.
- Check eseguiti: 36 test Python PASS, 1 skip; test UI delle opzioni default
  on/5%, persistenza off/12,5%, ripristino default PASS; help IT/EN PASS;
  backend congelato del pacchetto respinge il triangolo quasi allineato
  Cernavoda **prima** di FAST; installer verify e prove di installazione
  temporanea del pacchetto PASS. L'utente eseguira' le prove interattive
  con diagnostica attiva/disattiva prima di decidere sulla pubblicazione.

## Regressione sei host della 3.0.18 (9 novembre 2026)

- Eseguita la matrice completa sulla DLL del pacchetto con **tre SAP2000 e tre
  CSiBridge simultanei**: 36/36 Genera/Applica per ciascun prodotto, 72/72
  PASS. 34 FAST con commit diretto e due Standard espliciti per prodotto.
  Seconda verifica -VerifyOnly PASS. Undo mirato in sei nuove istanze
  simultanee, un caso per ciascuna delle tre sessioni di ogni prodotto:
  **SAP 3/3 + Bridge 3/3 PASS** (`nTEST001`, `013`, `025`).
- Sulla copia diagnostica di Cernavoda, diagnostica attiva e disattiva
  hanno entrambe bloccato il triangolo quasi allineato prima di FAST,
  come atteso. La mesh di quel modello non e' stata importata.
- Risultati, limitazioni e percorsi delle tracce in
  `docs/MESHING_3_0_18_REGRESSION_LOCAL.md`. Queste prove si riferiscono
  alla prima DLL della candidata, precedente al pacchetto finale.

## Preparazione rilascio 3.0.18 (9 novembre 2026)

- L'utente ha chiesto di pubblicare la nuova release. I 36/36 SAP e 36/36
  Bridge sopra si riferiscono al primo ZIP (SHA-256 `5b3da022...`). La
  candidata attuale e' stata ricostruita: installer/alias SHA-256
  `31df249ae82e5f2527285a6eee82b581e3cba30fd35848d7e7dc6df33fd27587`,
  ZIP sorgenti riallineato dopo l'aggiornamento del changelog.
  `tools/VerifyMESHingV318ReleaseAssets.py` PASS su tutti e dieci gli asset.
- Ripetizione della matrice sulla DLL attuale interrotta dal timeout esterno;
  ripresi e completati i casi mancanti in istanze isolate. Sommari e log
  complessivi: **36/36 SAP + 36/36 Bridge PASS** sulla DLL finale. Dettagli
  in `docs/MESHING_3_0_18_REGRESSION_LOCAL.md`.
- Commit, tag, push e release GitHub eseguiti. La release 3.0.18 e' Latest
  con dieci asset verificati; ZIP sorgenti SHA-256 definitivo
  `00a0955448e6ebbf291871bfbeaee744e986ff98b91d9d57c94f6c7af88905bc`.
