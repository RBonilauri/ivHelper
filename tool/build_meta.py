#!/usr/bin/env python3
"""Génère assets/meta.json : la méta PvPoke en Super, Hyper et Master, et en
Super, Hyper et Master méga (méga-évolutions admises).

Usage : build_meta.py DOSSIER_SOURCES SORTIE [TOP]

DOSSIER_SOURCES contient :
- gamemaster.json et rankings-1500.json, rankings-2500.json, rankings-10000.json
  (src/data/gamemaster.json et src/data/rankings/all/overall/ du dépôt pvpoke,
  licence MIT) ;
- rankings-mega-1500.json, rankings-mega-2500.json, rankings-mega-10000.json
  (src/data/rankings/mega/overall/) ;
- rankings-500.json (facultatif, ligue Mini, src/data/rankings/all/overall/) ;
- pokemon_species_names.csv, moves.csv, move_names.csv (PokéAPI) ;
- cups/<coupe>-<PC>.json (facultatif) : classements des coupes de la Ligue
  de combat GO (src/data/rankings/<coupe>/overall/rankings-<PC>.json), pour
  les coupes que donne « build_meta.py --cups gamemaster.json ».

TOP vaut 300 par défaut : fiches détaillées des TOP premiers par ligue
(« leagues »). « order » donne en plus, pour chaque ligue et la Mini
(« little »), tout le classement PvPoke (noms affichés dans l'ordre : rang =
position + 1), pour le rang d'un Pokémon au-delà du top. Le champ « species » ne renvoie qu'à une espèce de
species.json (dans le même dossier que SORTIE), sinon il vaut null. La date « updated » ne change que si le classement
change, pour que la tâche planifiée ne committe que les vraies mises à jour.

« cups » liste les coupes thématiques de la Ligue de combat GO classées par
PvPoke (Rétro, Fantaisie, Halloween…), sans les tournois communautaires :
titre français, limite de PC, règles en français, « current » pour celles
que PvPoke propose en ce moment (en tête), les CUP_TOP premiers en détail et
tout le classement (« order »).
"""
import datetime
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_species import (  # noqa: E402
    REGIONAL,
    TYPES_FR,
    choose_megas,
    choose_species,
    form_label,
    french_moves,
    french_species,
    move_name,
)

# Coupes classées par PvPoke qui ne sont pas des coupes de la Ligue de combat
# (ligues de base, formats de l'outil) ; les tournois communautaires sont
# écartés en plus par is_community.
NOT_CUPS = {"all", "mega", "little", "custom", "gobattleleague", "championshipseries"}

# Coupes détaillées par coupe (le classement complet est dans « order »).
CUP_TOP = 100

CUP_CPS = (500, 1500, 2500, 10000)

# Titres français des coupes connues (sinon « Coupe X » par CUP_WORDS).
CUP_TITLES = {
    "classic": "Classique",
    "laic2027gbl": "Coupe LAIC 2027",
}

# Mots des titres anglais « X Cup » → nom français de la coupe.
CUP_WORDS = {
    "Retro": "Rétro", "Fantasy": "Fantaisie", "Willpower": "Volonté",
    "Catch": "Capture", "Premier": "Premier", "Halloween": "Halloween",
    "Holiday": "des Fêtes", "Love": "de l'Amour", "Color": "Couleur",
    "Element": "Élément", "Fossil": "Fossile", "Jungle": "Jungle",
    "Sunshine": "Soleil", "Summer": "d'Été", "Spring": "du Printemps",
    "Weather": "Météo", "Evolution": "Évolution", "Little": "Mini",
    "Kanto": "Kanto", "Johto": "Johto", "Hoenn": "Hoenn", "Sinnoh": "Sinnoh",
    "Unova": "Unys", "Kalos": "Kalos", "Alola": "Alola", "Galar": "Galar",
    "Hisui": "Hisui", "Paldea": "Paldea", "Psychic": "Psy",
    "Fighting": "Combat", "Electric": "Électrik", "Mountain": "Montagne",
    "Ultra": "Ultra", "Remix": "Remix", "Scroll": "Parchemin",
}

TAGS_FR = {
    "legendary": "légendaires", "mythical": "fabuleux",
    "ultrabeast": "ultra-chimères", "mega": "méga-évolutions",
    "shadow": "obscurs", "regional": "formes régionales",
}

LEAGUE_OF_CP = {500: "Mini", 1500: "Super", 2500: "Hyper", 10000: "Master"}


def is_community(cup, formats):
    """Vrai pour un tournoi communautaire (Battle Frontier, Devon…)."""
    if "link" in cup:
        return True
    titles = [cup.get("title", "")] + [
        f.get("title", "") for f in formats if f.get("cup") == cup["name"]
    ]
    return any(
        word in t for t in titles
        for word in ("Battle Frontier", "Gymbreakers", "Invitational")
    )


def select_cups(gm):
    """Noms des coupes de la Ligue de combat GO du game master PvPoke."""
    formats = gm.get("formats", [])
    return [
        c["name"] for c in gm.get("cups", [])
        if c["name"] not in NOT_CUPS and not is_community(c, formats)
    ]


def cup_title(cup):
    """Titre français : « Coupe Rétro », « Coupe Halloween (méga) »."""
    if cup["name"] in CUP_TITLES:
        return CUP_TITLES[cup["name"]]
    title = cup.get("title", cup["name"])
    mega = title.startswith("Mega ")
    if mega:
        title = title[len("Mega "):]
    if title.endswith(" Cup"):
        words = title[: -len(" Cup")]
        title = "Coupe " + " ".join(CUP_WORDS.get(w, w) for w in words.split())
    return title + (" (méga)" if mega else "")


def _short(items, limit):
    items = list(items)
    if len(items) <= limit:
        return ", ".join(items)
    return ", ".join(items[:limit]) + f"… ({len(items)} en tout)"


def cup_rules(cup, cp, names):
    """Règles de la coupe en français, une par ligne."""
    rules = ["Sans limite de PC" if cp >= 10000 else f"{cp:,} PC au plus".replace(",", "\u00a0")]
    if cup.get("levelCap"):
        rules.append(f"Niveau {cup['levelCap']} au plus")

    def species(values):
        return [names[v][0] for v in values if v in names]

    def types(values):
        return [TYPES_FR[v] for v in values if v in TYPES_FR]

    excluded_tags = set()
    has_type_include = any(f["filterType"] == "type" for f in cup.get("include", []))
    for f in cup.get("include", []):
        kind, values = f["filterType"], f.get("values", [])
        if kind == "type" and 0 < len(set(values) & set(TYPES_FR)) < len(TYPES_FR):
            rules.append("Types admis : " + ", ".join(types(values)))
        elif kind == "id" and values:
            prefix = "Admis aussi : " if has_type_include else "Seulement : "
            rules.append(prefix + _short(species(values), 10))
        elif kind == "tag" and values:
            rules.append("Seulement : " + ", ".join(TAGS_FR.get(v, v) for v in values))
    for f in cup.get("exclude", []):
        kind, values = f["filterType"], f.get("values", [])
        if kind == "type" and values:
            rules.append("Types exclus : " + ", ".join(types(values)))
        elif kind == "tag" and values:
            excluded_tags.update(values)
            rules.append("Exclus : " + ", ".join(TAGS_FR.get(v, v) for v in values))
        elif kind == "id" and values:
            rules.append("Interdits : " + _short(species(values), 12))
    if "mega" not in excluded_tags:
        rules.append("Méga-évolutions admises")
    return rules


# Clé de ligue → fichier de classement.
LEAGUES = {
    "great": "rankings-1500.json",
    "ultra": "rankings-2500.json",
    "master": "rankings-10000.json",
    "megaGreat": "rankings-mega-1500.json",
    "megaUltra": "rankings-mega-2500.json",
    "megaMaster": "rankings-mega-10000.json",
}


def labels(pokemon, fr):
    """speciesId → (libellé affiché, nom de l'espèce dans species.json ou None)."""
    chosen = choose_species(pokemon, fr) + [
        (label, p) for label, p, _ in choose_megas(pokemon, fr)
    ]
    known = {p["speciesId"]: label for label, p in chosen}
    # Formes absentes de species.json mais identiques à une forme retenue
    # (costumes, Genesect et ses modules) : même rang d'IV que cette forme.
    same_stats = {
        (p["dex"], json.dumps(p["baseStats"], sort_keys=True)): label
        for label, p in chosen
    }
    out = {}
    pokemon_by_id = {p["speciesId"]: p for p in pokemon}
    for p in pokemon:
        sid = p["speciesId"]
        shadow = "shadow" in p.get("tags", []) or sid.endswith("_shadow")
        base_id = sid[: -len("_shadow")] if sid.endswith("_shadow") else sid
        base = pokemon_by_id.get(base_id, p)
        lookup = known.get(base_id)
        if lookup is not None:
            label = lookup
        else:
            name = fr.get(p["dex"], p["speciesName"])
            tag = next((t for t in p.get("tags", []) if t in REGIONAL), None)
            if tag:
                label = f"{name} {REGIONAL[tag]}"
            elif "_" in base_id:
                label = form_label(name, base)
            else:
                label = name
            lookup = same_stats.get(
                (p["dex"], json.dumps(base["baseStats"], sort_keys=True))
            )
        if shadow:
            label += " (Obscur)"
        out[sid] = (label, lookup)
    return out


def build(src, top, known_species):
    fr = french_species(os.path.join(src, "pokemon_species_names.csv"))
    fr_moves = french_moves(
        os.path.join(src, "moves.csv"), os.path.join(src, "move_names.csv")
    )
    gm = json.load(open(os.path.join(src, "gamemaster.json"), encoding="utf-8"))
    names = labels(gm["pokemon"], fr)
    pokemon = {p["speciesId"]: p for p in gm["pokemon"]}
    moves = {m["moveId"]: m for m in gm["moves"]}

    def move(mid, elite):
        m = moves.get(mid)
        if m is None or m["type"] not in TYPES_FR:
            return None
        return {
            "id": mid,
            "name": move_name(mid, m["name"], fr_moves),
            "type": m["type"],
            "power": m.get("power", 0),
            "elite": mid in elite,
        }

    def ranked(ranking):
        """Noms affichés dans l'ordre, et entrées (speciesId, p, jeu)."""
        rows = []
        for e in ranking:
            sid = e["speciesId"]
            p = pokemon.get(sid)
            if p is None or sid not in names:
                continue
            elite = set(p.get("eliteMoves", []))
            moveset = [m for m in (move(x, elite) for x in e.get("moveset", [])) if m]
            if not moveset:
                continue
            rows.append((e, p, moveset))
        return [names[e["speciesId"]][0] for e, _, _ in rows], rows

    def entries_of(rows, limit):
        entries = []
        for e, p, moveset in rows[:limit]:
            label, lookup = names[e["speciesId"]]
            if lookup not in known_species:
                lookup = None
            entries.append({
                "rank": len(entries) + 1,
                "name": label,
                "species": lookup,
                "shadow": label.endswith("(Obscur)"),
                "types": [t for t in p["types"] if t in TYPES_FR],
                "score": e.get("score"),
                "fast": moveset[0],
                "charged": moveset[1:],
                "bestMatchups": [names[m["opponent"]][0] for m in e.get("matchups", []) if m["opponent"] in names],
                "worstMatchups": [names[m["opponent"]][0] for m in e.get("counters", []) if m["opponent"] in names],
            })
            scores = e.get("scores")
            if isinstance(scores, list) and len(scores) == 6:
                # Rôles PvPoke : ouvreur, finisseur, relais, chargeur,
                # attaquant, régularité (0 à 100).
                entries[-1]["roles"] = scores
        return entries

    leagues = {}
    order = {}
    sources = dict(LEAGUES)
    if os.path.exists(os.path.join(src, "rankings-500.json")):
        sources["little"] = "rankings-500.json"
    for key, filename in sources.items():
        ranking = json.load(open(os.path.join(src, filename), encoding="utf-8"))
        names_in_order, rows = ranked(ranking)
        order[key] = names_in_order
        if key in LEAGUES:
            leagues[key] = entries_of(rows, top)

    cups = []
    cup_by_name = {c["name"]: c for c in gm.get("cups", [])}
    current = {}
    for i, f in enumerate(gm.get("formats", [])):
        if f.get("showFormat") and not f.get("hideRankings"):
            current.setdefault(f"{f.get('cup')}-{f.get('cp')}", i)
    for name in select_cups(gm):
        cup = cup_by_name[name]
        for cp in CUP_CPS:
            path = os.path.join(src, "cups", f"{name}-{cp}.json")
            if not os.path.exists(path):
                continue
            names_in_order, rows = ranked(json.load(open(path, encoding="utf-8")))
            if not rows:
                continue
            key = f"{name}-{cp}"
            cups.append({
                "key": key,
                "title": cup_title(cup),
                "cp": cp,
                "league": LEAGUE_OF_CP[cp],
                "current": key in current,
                "rules": cup_rules(cup, cp, names),
                "entries": entries_of(rows, CUP_TOP),
                "order": names_in_order,
            })
    cups.sort(key=lambda c: (
        current.get(c["key"], len(current) + 1),
        c["title"], c["cp"],
    ))
    return leagues, order, cups


def main(src, out, top="300"):
    species_path = os.path.join(os.path.dirname(out), "species.json")
    known_species = {s["name"] for s in json.load(open(species_path, encoding="utf-8"))}
    leagues, order, cups = build(src, int(top), known_species)
    updated = datetime.date.today().isoformat()
    if os.path.exists(out):
        try:
            old = json.load(open(out, encoding="utf-8"))
            if (old.get("leagues") == leagues and old.get("order") == order
                    and old.get("cups", []) == cups):
                updated = old.get("updated", updated)
        except (ValueError, OSError):
            pass
    data = {"updated": updated, "source": "PvPoke", "leagues": leagues,
            "order": order, "cups": cups}
    with open(out, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print(f"méta du {updated} : " + ", ".join(f"{k} {len(v)}" for k, v in leagues.items())
          + " ; classements complets : " + ", ".join(f"{k} {len(v)}" for k, v in order.items())
          + " ; coupes : " + ", ".join(f"{c['key']} {len(c['order'])}" for c in cups))


if __name__ == "__main__":
    if sys.argv[1:2] == ["--cups"]:
        # Coupes dont le workflow télécharge les classements.
        gm = json.load(open(sys.argv[2], encoding="utf-8"))
        print("\n".join(select_cups(gm)))
    else:
        main(*sys.argv[1:4])
