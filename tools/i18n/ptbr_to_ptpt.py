#!/usr/bin/env python3
"""Portugais du Brésil → portugais du Portugal : le moteur de règles.

L'app n'a écrit qu'UN portugais, d'esprit brésilien. Ce module en tire la variante européenne par règles :

  - lexique (usuário → utilizador, arquivo → ficheiro, aparelho → dispositivo, salvar → guardar…) ;
  - genre qui change avec le mot (a tela → o ecrã, o app → a app, os ajustes → as definições) ;
  - possessif avec article (sua partida → a sua partida ; em sua conta → na sua conta) ;
  - « você » : sujet supprimé (Você venceu → Venceu), après préposition (para você → para si) ;
  - progressif (está jogando → está a jogar) et libellés en gérondif (Carregando… → A carregar…) ;
  - orthographe d'usage au Portugal (seção → secção, cronômetro → cronómetro, detectar → detetar…) ;
  - nombres (1.142 → 1142 ; 130.000 → 130 000), ordinaux (6ª → 6.ª), em um → num, aceito → aceite…

Deux jeux de règles : « ui » (interface, aide) et « cours » (explications des cours : un peu de lexique en moins — « salvar »,
« segurar », « ajustes » y gardent leur sens d'échecs).

CONVERSION EN DEUX TEMPS : `convert(text, kind, "pre")` fait tout SAUF supprimer « você » ; LanguageTool (voir `pt_pt_lt.py`) passe
ensuite ; `convert(text, kind, "post")` supprime « você ». Sinon « se você vencer » deviendrait « se vencer », que LanguageTool lirait
comme un réfléchi (« vencer-se »). `convert(text, kind)` fait les deux d'un coup (sans LanguageTool).

    from ptbr_to_ptpt import convert
    convert("Sua partida foi salva no aparelho.", "ui")   # → "A sua partida foi guardada no dispositivo."

C'est un premier jet MÉCANIQUE : il ne remplace pas un natif. Les emplacements (%@, %lld, %1$d…), les retours à la ligne et le
balisage (**gras**) sont protégés. Voir `tools/i18n/pt_pt_build.py` pour les fichiers qu'il écrit.
"""
import re

# ── protection ───────────────────────────────────────────────────────────────────────────────────
PROT = re.compile(r"%\d*\$?[-+#0]*\d*(?:\.\d+)?(?:ll|l)?[@dsfuxXc]|%%|\\n|\n|\*\*|`[^`]*`|https?://\S+")


def _protect(text):
    saved = []

    def sub(m):
        saved.append(m.group(0))
        return f"{len(saved) - 1}"

    return PROT.sub(sub, text), saved


def _restore(text, saved):
    return re.sub("(\\d+)", lambda m: saved[int(m.group(1))], text)


def _case(src, dst):
    if len(src) > 1 and src.isupper(): return dst.upper()
    if src[:1].isupper(): return dst[:1].upper() + dst[1:]
    return dst


def _word_map(mapping):
    """Un dictionnaire mot → mot appliqué sur les mots entiers, en gardant la casse (un clitique après le trait d'union est permis)."""
    rx = re.compile(r"(?<![\w-])(" + "|".join(sorted(map(re.escape, mapping), key=len, reverse=True)) + r")(?!\w)", re.I)
    return lambda t: rx.sub(lambda m: _case(m.group(1), mapping[m.group(1).lower()]), t)


# ── lexique commun (interface ET cours) ──────────────────────────────────────────────────────────
COMMUN = {
    # orthographe en usage au Portugal
    "contato": "contacto", "contatos": "contactos", "espectador": "espetador", "espectadores": "espetadores", "espectadora": "espetadora",
    "detector": "detetor", "detectar": "detetar", "detecta": "deteta", "detectam": "detetam", "detecte": "detete", "detectou": "detetou",
    "detectado": "detetado", "detectada": "detetada", "detectados": "detetados", "detectadas": "detetadas", "detecção": "deteção",
    "recepção": "receção", "perspectiva": "perspetiva", "aspecto": "aspeto", "aspectos": "aspetos", "respectivamente": "respetivamente",
    "excepcional": "excecional", "cronômetro": "cronómetro", "cronômetros": "cronómetros", "atômico": "atómico", "atômica": "atómica",
    "econômico": "económico", "anônimo": "anónimo", "gênero": "género", "bebê": "bebé", "moscou": "moscovo",
    "seção": "secção", "seções": "secções", "porcentagem": "percentagem", "porcentagens": "percentagens",
    "registro": "registo", "registros": "registos", "registrar": "registar", "registrado": "registado", "registrados": "registados",
    "registrada": "registada", "registradas": "registadas", "câmera": "câmara", "câmeras": "câmaras",
    "bilíngue": "bilingue", "bilíngues": "bilingues", "multilíngue": "multilingue", "multilíngues": "multilingues",
    "intermediário": "intermédio", "intermediária": "intermédia", "intermediários": "intermédios", "equipe": "equipa", "equipes": "equipas",
    "pular": "saltar", "pule": "salte", "ruim": "mau", "ruins": "maus", "ruptura": "rutura", "rupturas": "ruturas",
    "revanche": "desforra", "mouse": "rato", "ônibus": "autocarro", "fato": "facto",
    "revisar": "rever", "revise": "reveja", "revisada": "revista", "revisadas": "revistas", "revisado": "revisto", "revisados": "revistos",
    "barganha": "troca", "revidam": "respondem", "frear": "travar", "destrincha": "destrinça",
    "contata": "contacta", "contatar": "contactar", "contate": "contacte", "malformado": "mal formado",
    "incômodo": "incómodo", "incômoda": "incómoda", "incômodos": "incómodos", "gêmea": "gémea", "gêmeo": "gémeo", "gêmeas": "gémeas",
    "gêmeos": "gémeos", "amsterdã": "amesterdão", "compartilhamento": "partilha", "em andamento": "em curso", "no começo": "no início",
}
# ── lexique interface (pas les cours) ────────────────────────────────────────────────────────────
UI = {
    "usuário": "utilizador", "usuários": "utilizadores", "arquivo": "ficheiro", "arquivos": "ficheiros",
    "aparelho": "dispositivo", "aparelhos": "dispositivos", "celular": "telemóvel", "celulares": "telemóveis",
    "excluir": "eliminar", "exclua": "elimine", "exclui": "elimina", "excluído": "eliminado",
    "excluída": "eliminada", "excluídos": "eliminados", "excluídas": "eliminadas", "configurações": "definições", "configuração": "definição",
    "pressionado": "premido", "pressionada": "premida", "pressionar": "premir", "pressione": "prima",
    "digitar": "escrever", "digitado": "escrito", "digite": "escreva", "exibir": "mostrar", "exibido": "mostrado", "exibida": "mostrada",
    "exibidos": "mostrados", "exibidas": "mostradas", "exibição": "apresentação", "redefinir": "repor", "baixar": "descarregar",
    "baixe": "descarregue", "buscar": "procurar", "salvar": "guardar", "salve": "guarde", "salvamento": "gravação",
    "mescla": "intercala", "mesclar": "intercalar", "retrabalhar": "rever", "acessar": "aceder", "acesse": "aceda", "acessa": "acede",
    "escanear": "digitalizar", "escaneie": "digitalize", "escaneia": "digitaliza", "escaneando": "digitalizando", "escaneado": "digitalizado",
}

_lex_comum = _word_map(COMMUN)
_lex_ui = _word_map(UI)


def _familles(t):
    t = _swap_noun(t, {"compartilhamento": "partilha"}, M2F)   # o compartilhamento (m.) → a partilha (f.)
    t = re.sub(r"(?<![\w-])(compartilh)(\w*)", lambda m: _case(m.group(1), "partilh") + m.group(2).upper() if m.group(1).isupper() else _case(m.group(1), "partilh") + m.group(2), t, flags=re.I)
    # ê / ô fermés du Brésil devant m ou n + voyelle : gêmea → gémea, fenômeno → fenómeno, gênero → género (têm, vêm : pas touchés)
    t = re.sub(r"ê(?=[mn][aeiouáéíóúâêô])", "é", t)
    t = re.sub(r"ô(?=[mn][aeiouáéíóúâêô])", "ó", t)
    return re.sub(r"\b(o|um|do|no|ao|pelo|seu|sem|este|esse|todo|outro|retoma o|perde o|tem o|manter o)(\s+)controle\b",
                  lambda m: m.group(1) + m.group(2) + "controlo", t, flags=re.I)


# ── genre qui change avec le mot ─────────────────────────────────────────────────────────────────
F2M = {"a": "o", "as": "os", "da": "do", "das": "dos", "na": "no", "nas": "nos", "à": "ao", "às": "aos", "pela": "pelo", "pelas": "pelos",
       "uma": "um", "numa": "num", "umas": "uns", "esta": "este", "essa": "esse", "aquela": "aquele", "desta": "deste", "dessa": "desse",
       "daquela": "daquele", "nesta": "neste", "nessa": "nesse", "naquela": "naquele", "toda": "todo", "todas": "todos", "outra": "outro",
       "mesma": "mesmo", "mesmas": "mesmos", "própria": "próprio", "próprias": "próprios", "primeira": "primeiro", "última": "último",
       "nenhuma": "nenhum", "cada": "cada", "essas": "esses", "estas": "estes", "dessas": "desses", "destas": "destes", "nessas": "nesses",
       "nestas": "nestes", "duas": "dois", "sua": "seu", "suas": "seus", "minha": "meu", "nossa": "nosso"}
M2F = {"o": "a", "os": "as", "do": "da", "dos": "das", "no": "na", "nos": "nas", "ao": "à", "aos": "às", "pelo": "pela", "pelos": "pelas",
       "um": "uma", "num": "numa", "uns": "umas", "este": "esta", "esse": "essa", "aquele": "aquela", "deste": "desta", "desse": "dessa",
       "daquele": "daquela", "neste": "nesta", "nesse": "nessa", "naquele": "naquela", "todo": "toda", "todos": "todas", "outro": "outra",
       "mesmo": "mesma", "mesmos": "mesmas", "próprio": "própria", "próprios": "próprias", "primeiro": "primeira", "último": "última",
       "nenhum": "nenhuma", "esses": "essas", "estes": "estas", "desses": "dessas", "destes": "destas", "nesses": "nessas", "nestes": "nestas",
       "dois": "duas", "seus": "suas", "seu": "sua", "nosso": "nossa"}


def _swap_noun(text, br_words, det_map):
    """Remplace un nom dont le genre change ; le déterminant qui le précède (et un mot comme « própria », « sua » entre les deux)
    s'accorde. `br_words` : {forme brésilienne: forme portugaise} ; `det_map` : F2M (féminin → masculin) ou M2F."""
    forms = "|".join(sorted(map(re.escape, br_words), key=len, reverse=True))
    dets = "|".join(sorted(map(re.escape, det_map), key=len, reverse=True))
    mids = "própria|próprias|mesma|mesmas|outra|outras|primeira|última|duas|dois|sua|suas|seu|seus|minha|nossa|nosso"
    rx = re.compile(r"(?<![\w-])(?:(?P<pre>todos|todas)\s+)?(?:(?P<det>" + dets + r")\s+)?(?:(?P<mid>" + mids + r")\s+)?(?P<n>"
                    + forms + r")(?![\w-])", re.I)

    def sub(m):
        out = ""
        if m.group("pre"): out += _case(m.group("pre"), det_map.get(m.group("pre").lower(), m.group("pre"))) + " "
        if m.group("det"): out += _case(m.group("det"), det_map.get(m.group("det").lower(), m.group("det"))) + " "
        if m.group("mid"): out += _case(m.group("mid"), det_map.get(m.group("mid").lower(), m.group("mid"))) + " "
        return out + _case(m.group("n"), br_words[m.group("n").lower()])

    return rx.sub(sub, text)


def _tela(t):
    t = re.sub(r"\bcaptura(s)? de tela(s)?\b", lambda m: "captura" + (m.group(1) or "") + " de ecrã" + ("s" if m.group(2) else ""), t, flags=re.I)
    t = re.sub(r"\btela cheia\b", "ecrã inteiro", t, flags=re.I)
    t = re.sub(r"\ba tela fica acesa\b", "o ecrã fica ligado", t, flags=re.I)
    t = re.sub(r"\bmanter a tela acesa\b", "manter o ecrã ligado", t, flags=re.I)
    t = re.sub(r"\btela(s)? acesa(s)?\b", lambda m: "ecrã" + ("s" if m.group(1) else "") + " ligado" + ("s" if m.group(2) else ""), t, flags=re.I)
    return _swap_noun(t, {"tela": "ecrã", "telas": "ecrãs"}, F2M)


def _app(t):
    # « o app » (BR, masculin) → « a app » (PT, féminin) ; l'adjectif qui suit s'accorde (« app atualizado » → « app atualizada »)
    t = _swap_noun(t, {"app": "app", "apps": "apps"}, M2F)
    return re.sub(r"\b(app) atualizado\b", r"\1 atualizada", t, flags=re.I)


def _ajustes(t):
    # nom « ajuste(s) » → « definição(ões) » (féminin) ; le verbe « ajuste » (impératif) n'est PAS touché
    t = re.sub(r"\b(o|este|esse|seu|um) último ajuste\b",
               lambda m: _case(m.group(1), {"o": "a", "este": "esta", "esse": "essa", "seu": "sua", "um": "uma"}[m.group(1).lower()]) + " última definição", t, flags=re.I)
    t = re.sub(r"\b(o|um|último|seu|este|esse|cada|do|no|ao|pelo)\s+ajuste\b",
               lambda m: _case(m.group(1), {"o": "a", "um": "uma", "último": "última", "seu": "sua", "este": "esta", "esse": "essa", "cada": "cada",
                          "do": "da", "no": "na", "ao": "à", "pelo": "pela"}[m.group(1).lower()]) + " definição", t, flags=re.I)
    t = _swap_noun(t, {"ajustes": "definições"}, M2F)
    return re.sub(r"\b(definições) (avançados|próximos|ligados|desligados)\b",
                  lambda m: m.group(1) + " " + {"avançados": "avançadas", "próximos": "próximas", "ligados": "ligadas", "desligados": "desligadas"}[m.group(2).lower()],
                  t, flags=re.I)


# ── « você » ─────────────────────────────────────────────────────────────────────────────────────
PREP_PRON = {"para": "para si", "por": "por si", "com": "consigo", "sem": "sem si", "de": "de si", "em": "em si", "a": "a si",
             "contra": "contra si", "sobre": "sobre si", "entre": "entre si", "até": "até si"}


def _voce(t):
    t = re.sub(r"«Você»", "«Tu»", t)   # le nom du joueur par défaut (« Deixe vazio para «Você» »)
    t = re.sub(r"\b(para|por|com|sem|de|em|a|contra|sobre|entre|até)\s+você\s+mesmo\b",
               lambda m: "consigo mesmo" if m.group(1).lower() == "com" else _case(m.group(1), PREP_PRON[m.group(1).lower()]) + " mesmo", t, flags=re.I)
    t = re.sub(r"\b(para|por|com|sem|de|em|a|contra|sobre|entre|até)\s+você\b", lambda m: _case(m.group(1), PREP_PRON[m.group(1).lower()]), t, flags=re.I)
    t = re.sub(r"(?<![\w-])([Vv])ocê mesmo(?![\w-])", lambda m: "O próprio" if m.group(1) == "V" else "o próprio", t)

    # « você(s) » sujet : supprimé, le verbe à la 3e personne suffit (« Você venceu » → « Venceu ») ; la majuscule passe au mot suivant
    def drop(m):
        return m.group(2).upper() if m.group(1) == "V" else m.group(2)

    t = re.sub(r"(?<![\w-])([Vv])ocês?\s+(\S)", drop, t)
    return re.sub(r"(?<![\w-])[Vv]ocês?(?![\w-])", "si", t)


# ── possessifs ───────────────────────────────────────────────────────────────────────────────────
ART = {"seu": "o", "sua": "a", "seus": "os", "suas": "as"}
SKIP_BEFORE = {"o", "a", "os", "as", "um", "uma", "uns", "umas", "do", "da", "dos", "das", "no", "na", "nos", "nas", "ao", "à", "aos", "às",
               "pelo", "pela", "pelos", "pelas", "num", "numa", "este", "esta", "esse", "essa", "aquele", "aquela", "estes", "estas", "esses",
               "essas", "deste", "desta", "desse", "dessa", "neste", "nesta", "nesse", "nessa", "todo", "toda", "todos", "todas", "cada",
               "outro", "outra", "outros", "outras", "é", "são", "foi", "foram", "era", "eram", "ser", "será", "serão", "sejam", "seja",
               "fica", "ficam", "parece", "pareça", "mesmo", "mesma", "nosso", "nossa", "meu", "minha", "qual", "quais", "cujo", "cuja",
               "dele", "dela", "dois", "duas", "três", "ambos", "ambas", "nenhum", "nenhuma", "tanto", "tantos", "mais", "menos", "muito",
               "muitos", "algum", "alguma", "alguns", "algumas", "vosso", "vossa"}
CONTRACT = {"em": {"seu": "no", "sua": "na", "seus": "nos", "suas": "nas"}, "de": {"seu": "do", "sua": "da", "seus": "dos", "suas": "das"},
            "por": {"seu": "pelo", "sua": "pela", "seus": "pelos", "suas": "pelas"}}


def _possessivos(t):
    rx = re.compile(r"(?<![\w-])(seu|sua|seus|suas)(?![\w-])", re.I)
    out = []
    pos = 0
    for m in rx.finditer(t):
        poss = m.group(1)
        low = poss.lower()
        mm = re.search(r"([\wà-úÀ-Ú]+)(\s+)$", t[:m.start()])
        prev = mm.group(1).lower() if mm else ""
        if prev in SKIP_BEFORE and not (prev == "a" and low in ("seu", "seus")):
            continue
        if prev == "a" and low in ("seu", "seus"):           # « a seu lado » : préposition + masculin → « ao seu lado »
            out.append(t[pos:mm.start(1)]); out.append(_case(mm.group(1), "ao" if low == "seu" else "aos") + mm.group(2) + poss); pos = m.end()
            continue
        nxt = re.match(r"\s*(\w+)", t[m.end():])
        if prev == "por" and nxt and nxt.group(1).lower() in ("vez", "conta"):   # « por sua vez », « por sua conta » : locutions
            continue
        if prev in CONTRACT:
            out.append(t[pos:mm.start(1)]); out.append(_case(mm.group(1), CONTRACT[prev][low]) + mm.group(2) + poss); pos = m.end()
            continue
        out.append(t[pos:m.start()])
        art = ART[low]
        if poss.isupper() and len(poss) > 1:
            out.append(art.upper() + " " + poss)
        else:   # « Sua partida » → « A sua partida » : la majuscule passe à l'article
            out.append(_case(poss, art) + " " + (poss.lower() if poss[0].isupper() else poss))
        pos = m.end()
    out.append(t[pos:])
    return "".join(out)


# ── gérondif ─────────────────────────────────────────────────────────────────────────────────────
NOT_GERUND = {"quando", "segundo", "fundo", "mundo", "profundo", "redondo", "comando", "bando", "mando", "demando", "grande", "brando"}
AUX = (r"(?:segu(?:e|em|iu|ir)|continu(?:e|em|a|am|ou|ar)|est(?:á|ão|ou|ás|amos|ava|avam|eve|iveram|ive|ar|ando|iver|iverem)"
       r"|fic(?:a|am|ou|ar|ando)|and(?:a|am|ou|ar))")


def _inf(g):
    g = g.lower()
    if g == "pondo": return "pôr"
    if g == "sendo": return "ser"
    if g.endswith("ando"): return g[:-4] + "ar"
    if g.endswith("endo"): return g[:-4] + "er"
    if g.endswith("indo"): return g[:-4] + "ir"
    if g.endswith("ondo"): return g[:-4] + "or"
    return g


def _gerundio(t, kind):
    def prog(m):
        g = m.group(2)
        if g.lower() in NOT_GERUND: return m.group(0)
        return m.group(1) + " a " + _inf(g)

    t = re.sub(r"\bnão (est(?:á|ão|ou|amos|ava|avam)) mais\b", lambda m: "já não " + m.group(1), t, flags=re.I)
    t = re.sub(r"(?<![\w-])(" + AUX + r")\s+(?:(?:já|ainda|sempre|também|agora)\s+)?(\w+(?:ando|endo|indo|ondo))\b", prog, t, flags=re.I)
    t = re.sub(r"(?<![\w-])(acab(?:a|am|ou|ar|e|em))\s+(\w+(?:ando|endo|indo|ondo))\b",
               lambda m: m.group(1) + " por " + _inf(m.group(2)) if m.group(2).lower() not in NOT_GERUND else m.group(0), t, flags=re.I)
    if kind != "ui": return t
    # libellé de chargement : « Carregando… » → « A carregar… » (seulement en tête d'un texte d'interface)
    m = re.match(r"^(\w+(?:ando|endo|indo|ondo))(?=…|\.\.\.|\s|$)", t)
    if m and m.group(1).lower() not in NOT_GERUND:
        return "A " + _inf(m.group(1)) + t[m.end():]
    return t


# ── divers ───────────────────────────────────────────────────────────────────────────────────────
def _nombres(t):
    def sub(m):
        digits = m.group(0).replace(".", "")
        if len(digits) <= 4: return digits
        return re.sub(r"(?<=\d)(?=(?:\d{3})+$)", " ", digits)

    t = re.sub(r"(?<![\w.,])\d{1,3}(?:\.\d{3})+(?![\w.,]\d)(?![\d])", sub, t)
    t = re.sub(r"(\d)\s?([ºª])", lambda m: m.group(1) + "." + m.group(2), t)
    return re.sub(r"\bnº\b", "n.º", t)


def _salvar(t):
    # « partida salva » / « foi salva » (participe) → guardada ; « salva(s) » → guardada(s) ; sinon verbe (« o app salva » → « guarda »)
    t = re.sub(r"\bsalv(a|as|o|os)\(s\)", lambda m: "guardad" + ("a" if m.group(1).startswith("a") else "o") + "(s)", t, flags=re.I)
    t = re.sub(r"\b(foi|é|está|são|estão|foram|sido|ser|estar|(?:partida|coleção|posição|conta|ficha)s?)\s+((?:\w+\s+)?)salv(a|as|o|os)\b",
               lambda m: m.group(1) + " " + m.group(2) + "guardad" + m.group(3), t, flags=re.I)
    t = re.sub(r"\bsalv(os|as)\b", lambda m: "guardad" + m.group(1), t, flags=re.I)
    t = re.sub(r"(?<![\w-])(se|que|o app|a app|ele|ela) salva\b", lambda m: m.group(1) + " guarda", t, flags=re.I)
    return re.sub(r"(?<![\w-])Salva\b", "Guarda", t)


def _divers(t):
    t = re.sub(r"\bem (um|uma|uns|umas)\b", lambda m: {"um": "num", "uma": "numa", "uns": "nuns", "umas": "numas"}[m.group(1).lower()], t, flags=re.I)
    t = re.sub(r"\b(é|são|foi|foram|será|era|ser|está|estão|sendo)\s+((?:sempre|também|não|já)\s+)?aceito(s?)\b",
               lambda m: m.group(1) + " " + (m.group(2) or "") + "aceite" + m.group(3), t, flags=re.I)
    t = re.sub(r"\bTodo dia\b", "Todos os dias", t)
    t = re.sub(r"\btodo dia\b", "todos os dias", t)
    t = re.sub(r"\bna hora\b(?!\s+de\b)", "de imediato", t, flags=re.I)
    t = re.sub(r"\bprecis(a|am|ar|ou|e|em|amos)\s+(?=(?!de\b)[a-zà-ú]{3,}(?:ar|er|ir|or)\b)", lambda m: "precis" + m.group(1) + " de ", t, flags=re.I)
    t = re.sub(r"\b(tem|têm|tenho|temos|tinha|teve|ter|tiver)\s+que\s+", lambda m: m.group(1) + " de ", t, flags=re.I)
    t = re.sub(r"\bde fato\b", "de facto", t, flags=re.I)
    # « todo / toda » (= qualquer) : « Toda peça que capturar » → « Qualquer peça que capturar » ; « toda a partida » reste
    return re.sub(r"(?<![\w-])([Tt])od([oa])\s+(?!(?:o|a|os|as|este|esta|esse|essa|aquele|aquela|um|uma|dia|seu|sua|nosso|nossa|isto)\b)(?=[a-zà-ú])",
                  lambda m: ("Q" if m.group(1) == "T" else "q") + "ualquer ", t)


# ── orchestration ────────────────────────────────────────────────────────────────────────────────
def convert(text, kind="ui", stage="all"):
    """kind = « ui » (interface, aide) ou « cours » (explications des cours d'ouvertures et de finales).
    stage = « pre » (tout sauf « você »), « post » (« você » seulement) ou « all »."""
    if not text.strip(): return text
    t, saved = _protect(text)
    if stage in ("pre", "all"):
        t = _nombres(t)
        t = _gerundio(t, kind)        # avant le lexique : « escaneando » → « a escanear » → « a digitalizar »
        t = _divers(t)
        t = _familles(t)
        t = _lex_comum(t)
        if kind == "ui":
            t = _salvar(t)
            t = _lex_ui(t)
            t = _tela(t)
            t = _app(t)
            t = _ajustes(t)
        t = _possessivos(t)
    if stage in ("post", "all"):
        t = _voce(t)
    return _restore(t, saved)


if __name__ == "__main__":
    import sys
    for line in sys.stdin.read().splitlines():
        print(convert(line, sys.argv[1] if len(sys.argv) > 1 else "ui"))
