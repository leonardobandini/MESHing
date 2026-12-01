"""Update the bilingual long-line guide for the 3.0.18 general diagnostic controls."""
from pathlib import Path

root = Path(__file__).resolve().parent.parent / 'docs' / 'help-gmsh-v2'
for language in ('it', 'en'):
    page = root / f'index-{language}.html'
    text = page.read_text(encoding='utf-8')
    if '3.0.18' in text:
        if language == 'en' and 'General options options' in text:
            page.write_text(text.replace('General options options', 'General options'), encoding='utf-8')
        continue  # The Italian page may already have been written when the English page needs correction.

    def replace_once(old, new):
        global text
        if text.count(old) != 1:
            raise ValueError(f'Expected exactly one {old!r} in {page}: {text.count(old)}')
        text = text.replace(old, new)

    if text.count('3.0.17') < 4 or '3.0.18' in text:
        raise ValueError(f'Unexpected guide version in {page}')
    text = text.replace('3.0.17', '3.0.18')
    if language == 'it':
        text = text.replace('Opzioni aggiuntive', 'Opzioni aggiuntive di meshatura')
        replace_once('Backup e trasferimento', 'Opzioni generali')
        replace_once("In 3.0.18 questa scheda contiene solo il backup.",
                     "Nella 3.0.18 la scheda Opzioni generali comprende il backup e i controlli preliminari.")
        replace_once('<section id="trasferimento"><h2>Opzioni di backup e trasferimento proprietà</h2>',
                     '<section id="trasferimento"><h2>Opzioni generali</h2>'
                     '<figure><a href="assets/interface-v318-it-general.png">'
                     '<img src="assets/interface-v318-it-general.png" alt="Scheda Opzioni generali MESHing 3.0.18">'
                     '</a><figcaption>Scheda Opzioni generali: backup numerato e diagnostica della geometria selezionata. '
                     'Schermata locale senza modello aperto.</figcaption></figure>')
        replace_once('La scheda Opzioni di backup contiene una sola casella, attiva per impostazione predefinita:',
                     'La scheda Opzioni generali contiene il backup numerato, attivo per impostazione predefinita:')
        replace_once('<p>L\'inserimento FAST è sempre attivo',
                     '<p><strong>Controlla gli oggetti selezionati prima della meshatura</strong> è la seconda casella, '
                     'attiva per impostazione predefinita e consigliata. Alla pressione di Genera legge la selezione '
                     'corrente: elenca le aree con vertici non complanari (distanza perpendicolare dal piano '
                     'oltre 10⁻⁷ nelle unità correnti del modello) e le coppie di nodi selezionati più vicine '
                     'della percentuale impostata rispetto alla dimensione massima di mesh. La soglia iniziale '
                     'è <strong>5%</strong>: con passo massimo 600 mm elenca le coppie distanti meno di 30 mm. '
                     'La percentuale è regolabile fra 0,1 e 100, viene ricordata con la casella e torna al 5% '
                     'con Ripristina default. Le due tabelle, quando entrambe presenti, sono in schede separate '
                     'e consentono di copiare le righe o di selezionare nel modello le aree oppure i nodi. '
                     'Il controllo è solo diagnostico: non muove, unisce o raffina automaticamente i nodi. '
                     'Per selezioni molto grandi può richiedere tempo, ma aiuta a individuare in anticipo '
                     'geometria incoerente o nodi eccessivamente vicini.</p>'
                     '<p>Disattivando la casella si saltano <em>entrambi</em> i controlli preliminari, non si '
                     'disattivano i controlli di sicurezza della generazione: il backend continua a rifiutare '
                     'i triangoli quasi allineati prodotti da Gmsh <strong>prima dell’importazione FAST</strong>. '
                     'Inoltre le aree realmente non piane non diventano meshabili: la costruzione della superficie '
                     'piana necessaria alla mesh può comunque fallire. Si consiglia di lasciare la casella selezionata, '
                     'correggere la geometria originale e usare la disattivazione solo per indagini controllate.</p>'
                     '<p>L\'inserimento FAST è sempre attivo')
    else:
        text = text.replace('Additional options', 'Additional meshing options')
        text = text.replace('Backup and transfer', 'General options')
        replace_once('3.0.18 shows only the backup option in this tab.',
                     'In 3.0.18 General options includes backup and preliminary geometry checks.')
        replace_once('<section id="trasferimento"><h2>Backup options and property transfer</h2>',
                     '<section id="trasferimento"><h2>General options</h2>'
                     '<figure><a href="assets/interface-v318-en-general.png">'
                     '<img src="assets/interface-v318-en-general.png" alt="MESHing 3.0.18 General options tab">'
                     '</a><figcaption>General options: numbered backup and selected-geometry diagnostics. '
                     'Local screenshot without an open model.</figcaption></figure>')
        replace_once('The Backup options tab has one checkbox, enabled by default:',
                     'The General options tab includes a numbered backup checkbox, enabled by default:')
        replace_once('<p>FAST insertion is always enabled',
                     '<p><strong>Check selected objects before meshing</strong> is the second checkbox; it is '
                     'enabled and recommended by default. On Generate it reads the current selection and lists '
                     'areas with non-coplanar vertices (perpendicular distance from the reference plane above '
                     '10⁻⁷ in the current model length unit), and selected joint pairs closer than the '
                     'configured percentage of the maximum mesh size. The default is <strong>5%</strong>: '
                     'with a maximum size of 600 mm, pairs closer than 30 mm are reported. The percentage '
                     'can be set from 0.1 to 100, is saved with the checkbox, and Reset defaults restores 5%. '
                     'When both issues are present their copyable tables appear in separate tabs, with actions '
                     'to select the listed areas or joints in the model. The diagnostic never moves, merges '
                     'or automatically refines joints. Large selections can take longer, but the check exposes '
                     'inconsistent geometry before meshing.</p>'
                     '<p>Clearing the checkbox skips <em>both</em> preliminary checks, but does not disable '
                     'mesh safety: the backend still rejects near-collinear Gmsh triangles '
                     '<strong>before FAST import</strong>. Genuinely non-planar areas do not become meshable: '
                     'construction of the required plane surface can still fail. Keep the check enabled; '
                     'correct the original geometry, and disable it only for a controlled investigation.</p>'
                     '<p>FAST insertion is always enabled')
    page.write_text(text, encoding='utf-8')
