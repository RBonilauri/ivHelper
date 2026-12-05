#!/usr/bin/env python3
"""Génère assets/species.json et assets/moves.json à partir de sources communautaires.

Usage : build_species.py GAMEMASTER SPECIES_NAMES MOVES MOVE_NAMES SORTIE_ESPECES SORTIE_ATTAQUES [GAME_MASTER_JEU [ICONES]]

- GAMEMASTER : src/data/gamemaster.json du dépôt pvpoke (licence MIT) :
  stats de base, types, attaques immédiates et chargées.
- SPECIES_NAMES, MOVES, MOVE_NAMES : data/v2/csv/pokemon_species_names.csv,
  moves.csv et move_names.csv du dépôt PokéAPI (noms français, langue 5).
- GAME_MASTER_JEU (facultatif) : latest/latest.json du dépôt PokeMiners
  game_masters (données du jeu) : coût des évolutions en bonbons, objets et
  conditions (champ « evolutions »), énergie des méga (« megaEnergy »), coût
  de la deuxième attaque chargée et distance de copain. Sans lui, la ligne
  évolutive vient de PvPoke, sans coûts.
- ICONES (facultatif, avec GAME_MASTER_JEU) : liste des fichiers de
  « Images/Pokemon - 256x256/Addressable Assets » du dépôt PokeMiners
  pogo_assets (un nom par ligne). Donne le champ « sprite » (pm52.fALOLA :
  icône du jeu, « .s » pour le shiny) et « spriteShiny » à faux s'il n'y a
  pas d'icône shiny.
Écarte les variantes obscures et les costumes. Les méga-évolutions et
primo-résurgences sortes (« Méga-Dracaufeu X », « Primo-Kyogre ») ont le champ
« mega » : le nom de leur espèce de base.
"""
import csv
import json
import re
import sys

REGIONAL = {
    "alolan": "d'Alola",
    "galarian": "de Galar",
    "hisuian": "de Hisui",
    "paldean": "de Paldea",
}
SKIPPED = {"shadow", "mega", "supermega"}
TYPES_FR = {
    "normal": "Normal", "fire": "Feu", "water": "Eau", "grass": "Plante",
    "electric": "Électrik", "ice": "Glace", "fighting": "Combat",
    "poison": "Poison", "ground": "Sol", "flying": "Vol", "psychic": "Psy",
    "bug": "Insecte", "rock": "Roche", "ghost": "Spectre", "dragon": "Dragon",
    "dark": "Ténèbres", "steel": "Acier", "fairy": "Fée",
}
# Identifiants Pokémon GO sans équivalent direct dans PokéAPI.
MOVE_ALIASES = {"SUPER_POWER": "superpower"}
# Suffixes de variantes : type en anglais (anciens noms des jeux) ou « PLUS ».
SUFFIX_TYPES = {
    "BURN": "fire", "CHILL": "ice", "DOUSE": "water", "SHOCK": "electric",
}


def move_effects(m):
    """Changements de stats d'une attaque : [{target, atk, def, chance}]."""
    if "buffs" not in m:
        return []
    chance = float(m.get("buffApplyChance", "1"))
    target = m.get("buffTarget", "self")
    if target == "both":
        parts = [("self", m.get("buffsSelf", [0, 0])),
                 ("opponent", m.get("buffsOpponent", [0, 0]))]
    else:
        parts = [(target, m["buffs"])]
    return [
        {"target": t, "atk": b[0], "def": b[1], "chance": chance}
        for t, b in parts
        if b[0] or b[1]
    ]


def french_species(path):
    names = {}
    with open(path, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            if row["local_language_id"] == "5":
                names[int(row["pokemon_species_id"])] = row["name"]
    return names


def french_moves(moves_csv, names_csv):
    ids = {}
    with open(moves_csv, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            ids[row["id"]] = row["identifier"]
    names = {}
    with open(names_csv, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            if row["local_language_id"] == "5" and row["move_id"] in ids:
                names[ids[row["move_id"]]] = row["name"]
    return names


def move_name(move_id, english, fr):
    """Nom français d'une attaque, avec repli sur le nom anglais de PvPoke."""
    if move_id in MOVE_ALIASES:
        return fr.get(MOVE_ALIASES[move_id], english)
    tokens = move_id.split("_")
    # Essaie la plus longue suite de jetons connue, en retirant des deux côtés.
    for length in range(len(tokens), 0, -1):
        for start in range(0, len(tokens) - length + 1):
            key = "-".join(tokens[start:start + length]).lower()
            if key in fr:
                rest = tokens[start + length:]
                name = fr[key]
                if rest == ["PLUS"]:
                    return name + " +"
                if len(rest) == 1:
                    t = SUFFIX_TYPES.get(rest[0], rest[0].lower())
                    if t in TYPES_FR:
                        return f"{name} ({TYPES_FR[t]})"
                return name
    return english


REGIONAL_FORMS = {
    "Alolan": "d'Alola", "Galarian": "de Galar",
    "Hisuian": "de Hisui", "Paldean": "de Paldea",
}


def form_label(name, p):
    """Libellé d'une forme : « Nom (Forme) », ou « Nom de Hisui » pour une forme
    régionale non marquée comme telle."""
    raw = p["speciesName"]
    if "(" in raw:
        form = raw.split("(")[-1].rstrip(")").strip()
    else:
        form = p["speciesId"].split("_", 1)[-1].replace("_", " ").title()
    if form in REGIONAL_FORMS:
        return f"{name} {REGIONAL_FORMS[form]}"
    return f"{name} ({form})"


def choose_species(pokemon, fr):
    """(libellé français, entrée PvPoke) des espèces retenues, par numéro."""
    by_dex = {}
    for p in pokemon:
        if set(p.get("tags", [])) & SKIPPED:
            continue
        by_dex.setdefault(p["dex"], []).append(p)
    chosen = []
    for dex in sorted(by_dex):
        name = fr.get(dex)
        if name is None:
            continue
        entries = by_dex[dex]
        regional = [p for p in entries if set(p.get("tags", [])) & set(REGIONAL)]
        plain = [p for p in entries if p not in regional]
        base = [p for p in plain if "_" not in p["speciesId"]]
        if base:
            b = base[0]
            chosen.append((name, b))
            # Formes aux stats ou types différents (Kyurem Noir, Motisma Lavage…) ;
            # les costumes, identiques à la forme de base, restent écartés.
            chosen.extend(
                (form_label(name, p), p)
                for p in plain
                if p is not b
                and (p["baseStats"] != b["baseStats"] or p["types"] != b["types"])
            )
        elif len(plain) == 1:
            chosen.append((name, plain[0]))
        else:
            chosen.extend((form_label(name, p), p) for p in plain)
        for p in regional:
            tag = next(t for t in p["tags"] if t in REGIONAL)
            chosen.append((f"{name} {REGIONAL[tag]}", p))
    return chosen


def mega_label(name, p):
    """« Méga-Dracaufeu X », « Méga-Léviator », « Primo-Kyogre »."""
    form = p["speciesName"].split("(")[-1].rstrip(")").strip()
    if form == "Primal":
        return f"Primo-{name}"
    suffix = form[len("Mega"):].strip()
    return f"Méga-{name}" + (f" {suffix}" if suffix else "")


def choose_megas(pokemon, fr):
    """[(libellé, entrée PvPoke, nom de l'espèce de base)] des méga-évolutions
    sorties, l'espèce de base étant la forme sans suffixe du même numéro."""
    out = []
    for p in pokemon:
        if "mega" not in p.get("tags", []) or p.get("released") is False:
            continue
        name = fr.get(p["dex"])
        if name is None:
            continue
        out.append((mega_label(name, p), p, name))
    return out


# Objets d'évolution (noms du jeu en français).
ITEMS_FR = {
    "ITEM_SUN_STONE": "Pierre Soleil",
    "ITEM_KINGS_ROCK": "Roche Royale",
    "ITEM_METAL_COAT": "Peau Métal",
    "ITEM_DRAGON_SCALE": "Écaille Draco",
    "ITEM_UP_GRADE": "Améliorator",
    "ITEM_GEN4_EVOLUTION_STONE": "Pierre Sinnoh",
    "ITEM_GEN5_EVOLUTION_STONE": "Pierre Unys",
    "ITEM_OTHER_EVOLUTION_STONE_MAPLE_A": "Pomme Sucrée",
    "ITEM_OTHER_EVOLUTION_STONE_MAPLE_B": "Pomme Acidulée",
    "ITEM_OTHER_EVOLUTION_STONE_MAPLE_C": "Pomme Nectar",
    "ITEM_OTHER_EVOLUTION_STONE_A": "Pièce de Mordudor",
    "ITEM_BEANS": "Cellule de Zygarde",
}
LURES_FR = {
    "ITEM_TROY_DISK_MAGNETIC": "Module Leurre Magnétique",
    "ITEM_TROY_DISK_GLACIAL": "Module Leurre Glaciaire",
    "ITEM_TROY_DISK_MOSSY": "Module Leurre Moussu",
    "ITEM_TROY_DISK_RAINY": "Module Leurre Pluvieux",
}
# Formes régionales : jeton du jeu → suffixe PvPoke.
GAME_FORMS = {
    "ALOLA": "alolan", "GALARIAN": "galarian",
    "HISUIAN": "hisuian", "PALDEA": "paldean",
}


def item_name(item):
    if item in ITEMS_FR:
        return ITEMS_FR[item]
    return item.removeprefix("ITEM_").replace("_", " ").title()


def type_list(types):
    """« Poison », « Spectre ou Psy » depuis POKEMON_TYPE_POISON…"""
    names = [TYPES_FR.get(t.removeprefix("POKEMON_TYPE_").lower(), t) for t in types]
    return " ou ".join(names)


def quest_text(template):
    """Phrase française d'une quête d'évolution, ou « Quête spéciale »."""
    q = (template or {}).get("evolutionQuestTemplate") or {}
    goals = q.get("goals") or [{}]
    n = goals[0].get("target", 1)
    conditions = goals[0].get("condition", [])
    types = []
    for c in conditions:
        types += (c.get("withPokemonType") or {}).get("pokemonType", [])
        types += (c.get("withOpponentPokemonBattleStatus") or {}).get(
            "opponentPokemonType", [])
    kind = q.get("questType")
    plural = "s" if n > 1 else ""
    if kind == "QUEST_CATCH_POKEMON" and types:
        return f"Attraper {n} Pokémon {type_list(types)}"
    if kind == "QUEST_FIGHT_POKEMON" and types:
        return f"Vaincre {n} Pokémon {type_list(types)}"
    if kind == "QUEST_COMPLETE_BATTLE" and types:
        return f"Gagner {n} raid{plural} avec des Pokémon {type_list(types)}"
    if kind in ("QUEST_COMPLETE_BATTLE", "QUEST_COMPLETE_RAID_BATTLE"):
        return f"Gagner {n} raid{plural}"
    if kind == "QUEST_BUDDY_EVOLUTION_WALK":
        return f"Marcher {n} km avec lui en copain"
    if kind == "QUEST_BUDDY_EARN_AFFECTION_POINTS":
        return f"Gagner {n} cœur{plural} avec lui en copain"
    if kind == "QUEST_BUDDY_FEED":
        return f"Lui donner {n} friandise{plural} en copain"
    if kind == "QUEST_LAND_THROW":
        return f"Réussir {n} lancer{plural} Excellent{plural}"
    if kind == "QUEST_USE_INCENSE":
        return f"Utiliser {n} Encens"
    return "Quête spéciale"


def game_settings(path):
    """[(réglages Pokémon)] et {identifiant de modèle: modèle} du game master
    du jeu."""
    templates = json.load(open(path, encoding="utf-8"))
    by_id = {t["templateId"]: t.get("data", {}) for t in templates}
    settings = [
        t["data"]["pokemonSettings"]
        for t in templates
        if "pokemonSettings" in t.get("data", {})
    ]
    return settings, by_id


def pvpoke_id(pokemon_id, form, known):
    """Identifiant PvPoke d'un Pokémon du jeu (MEOWTH, MEOWTH_ALOLA →
    meowth_alolan), ou None s'il n'a pas d'équivalent.

    Une forme sans équivalent (Floette rouge, Prismillon des sables…) se
    rabat sur l'espèce, sauf une forme régionale : Miaouss d'Alola ne
    devient jamais Miaouss."""
    base = pokemon_id.lower()
    token = form[len(pokemon_id) + 1:] if form and form.startswith(pokemon_id + "_") else ""
    if token in ("", "NORMAL"):
        return base if base in known else None
    candidate = f"{base}_{GAME_FORMS.get(token, token.lower())}"
    if candidate in known:
        return candidate
    if token in GAME_FORMS:
        return None
    return base if base in known else None


def evolution_entry(branch, target_name, game_by_id, move_names):
    """Coût et conditions d'une évolution, au format de species.json."""
    e = {"to": target_name}
    if "candyCost" in branch:
        e["candy"] = branch["candyCost"]
    if "candyCostPurified" in branch:
        e["candyPurified"] = branch["candyCostPurified"]
    if "evolutionItemRequirement" in branch:
        e["item"] = item_name(branch["evolutionItemRequirement"])
        if branch.get("evolutionItemRequirementCost", 1) > 1:
            e["itemCount"] = branch["evolutionItemRequirementCost"]
    if "lureItemRequirement" in branch:
        lure = branch["lureItemRequirement"]
        e["lure"] = LURES_FR.get(lure, item_name(lure))
    if branch.get("noCandyCostViaTrade"):
        e["tradeFree"] = True
    quests = [
        quest_text(game_by_id.get(q["questRequirementTemplateId"]))
        for q in branch.get("questDisplay", [])
    ]
    walk = any(q.startswith("Marcher") for q in quests)
    if branch.get("kmBuddyDistanceRequirement") and not walk:
        e["buddyKm"] = branch["kmBuddyDistanceRequirement"]
    if branch.get("mustBeBuddy") and not walk and "buddyKm" not in e:
        e["buddy"] = True
    for flag, value in (("onlyDaytime", "day"), ("onlyNighttime", "night"),
                        ("onlyDuskPeriod", "dusk"), ("onlyFullMoon", "fullMoon")):
        if branch.get(flag):
            e["time"] = value
    if "genderRequirement" in branch:
        e["gender"] = branch["genderRequirement"].lower()
    if branch.get("onlyUpsideDown"):
        e["upsideDown"] = True
    if "evolutionMoveRequirement" in branch:
        move = branch["evolutionMoveRequirement"]
        e["move"] = move_names.get(move, move)
    if quests:
        e["quest"] = " ; ".join(quests)
    return e


def game_data(path, known_ids, label_of, move_names):
    """Évolutions, énergie méga et autres coûts lus dans le game master du jeu.

    Renvoie ({id PvPoke source: {id PvPoke cible: branche}}, {id méga PvPoke:
    (énergie, énergie ensuite, attaque requise)}, {id PvPoke: {réglages}})."""
    settings, by_id = game_settings(path)
    # Forme du jeu de chaque espèce PvPoke (ALOLA, NORMAL…), pour les icônes.
    tokens = {}
    # Toute espèce connue du jeu a une entrée, même sans évolution : celles
    # que PvPoke lui prête sans que le jeu les permette sont écartées.
    branches = {}
    megas = {}
    extras = {}
    for st in settings:
        source = pvpoke_id(st["pokemonId"], st.get("form"), known_ids)
        if source is None:
            continue
        form = st.get("form") or ""
        token = form[len(st["pokemonId"]) + 1:] if form.startswith(st["pokemonId"] + "_") else ""
        exact = (st["pokemonId"].lower() if token in ("", "NORMAL")
                 else f'{st["pokemonId"].lower()}_{GAME_FORMS.get(token, token.lower())}')
        if exact == source and source not in tokens:
            tokens[source] = token
        third = st.get("thirdMove") or {}
        extra = {}
        if third.get("stardustToUnlock"):
            extra["thirdMoveDust"] = third["stardustToUnlock"]
        if third.get("candyToUnlock"):
            extra["thirdMoveCandy"] = third["candyToUnlock"]
        if st.get("kmBuddyDistance"):
            extra["buddyDistance"] = st["kmBuddyDistance"]
        # Le premier modèle (sans forme, puis _NORMAL) l'emporte.
        if extra and source not in extras:
            extras[source] = extra
        branches.setdefault(source, {})
        for b in st.get("evolutionBranch", []):
            if "temporaryEvolution" in b:
                kind = b["temporaryEvolution"].removeprefix("TEMP_EVOLUTION_").lower()
                mega_id = f"{source}_{kind}"
                if mega_id in known_ids:
                    megas[mega_id] = (
                        b.get("temporaryEvolutionEnergyCost"),
                        b.get("temporaryEvolutionEnergyCostSubsequent"),
                        b.get("evolutionMoveRequirement"),
                    )
                continue
            if "evolution" not in b:
                continue
            target = pvpoke_id(b["evolution"], b.get("form"), known_ids)
            if target is None or target == source:
                continue
            branches.setdefault(source, {}).setdefault(target, b)
    return branches, megas, extras, tokens


def sprite_of(sid, dex, token, base_sid, icons):
    """Nom de l'icône du jeu (« pm52.fALOLA ») et présence du shiny, ou
    (None, False).

    Ordre : forme du jeu, forme tirée de l'identifiant PvPoke, puis icône de
    l'espèce, forme NORMAL ou première forme (Floette bleue…). Une méga ou
    une forme régionale n'accepte que sa propre icône."""
    regions = {v: k for k, v in GAME_FORMS.items()}
    candidates = []
    strict = False
    if base_sid and sid.startswith(base_sid + "_"):
        candidates.append(f"pm{dex}.f{sid[len(base_sid) + 1:].upper()}")
        strict = True
    else:
        parts = sid.split("_")
        region = next((regions[p] for p in parts[1:] if p in regions), None)
        if token and token != "NORMAL":
            candidates.append(f"pm{dex}.f{token}")
        if region:
            strict = True
            rest = [p for p in parts[1:] if p not in regions]
            if rest:
                candidates.append(f"pm{dex}.f{region}_{'_'.join(rest).upper()}")
            candidates.append(f"pm{dex}.f{region}")
        elif len(parts) > 1:
            suffix = "_".join(parts[1:]).upper()
            candidates += [f"pm{dex}.f{suffix}", f"pm{dex}.f{parts[0].upper()}_{suffix}"]
    if not strict:
        candidates += [f"pm{dex}", f"pm{dex}.fNORMAL"]
        forms = sorted(
            n[: -len(".icon.png")] for n in icons
            if re.fullmatch(rf"pm{dex}\.f[A-Z0-9_]+\.icon\.png", n)
        )
        candidates += forms[:1]
    for name in candidates:
        if f"{name}.icon.png" in icons:
            return name, f"{name}.s.icon.png" in icons
    return None, False


def main(gamemaster, species_csv, moves_csv, move_names_csv, out_species, out_moves,
         game_master=None, icons_list=None):
    fr = french_species(species_csv)
    fr_moves = french_moves(moves_csv, move_names_csv)
    data = json.load(open(gamemaster, encoding="utf-8"))
    result = []
    used = set()
    used_fast = set()
    by_id = {p["speciesId"]: p for p in data["pokemon"]}

    def stage(p):
        depth, seen = 0, set()
        parent = (p.get("family") or {}).get("parent")
        while parent and parent in by_id and parent not in seen:
            seen.add(parent)
            depth += 1
            parent = (by_id[parent].get("family") or {}).get("parent")
        return depth

    mega_moves = {m["moveId"] for m in data["moves"] if m.get("isMegaMove")}
    known_names = {label for label, _ in choose_species(data["pokemon"], fr)}
    megas = [
        (label, p, base)
        for label, p, base in choose_megas(data["pokemon"], fr)
        if base in known_names
    ]
    mega_of = {p["speciesId"]: base for _, p, base in megas}
    base_ids = {label: p["speciesId"] for label, p in choose_species(data["pokemon"], fr)}

    label_of = {p["speciesId"]: label for label, p in choose_species(data["pokemon"], fr)}
    label_of.update({p["speciesId"]: label for label, p, _ in megas})
    move_names = {
        m["moveId"]: move_name(m["moveId"], m["name"], fr_moves) for m in data["moves"]
    }
    if game_master:
        branches, mega_energy, extras, tokens = game_data(
            game_master, set(label_of), label_of, move_names)
        _, game_by_id = game_settings(game_master)
    else:
        branches, mega_energy, extras, game_by_id, tokens = {}, {}, {}, {}, {}
    icons = set()
    if icons_list:
        icons = {line.strip() for line in open(icons_list, encoding="utf-8") if line.strip()}
    # Méga → identifiant PvPoke de son espèce de base (forme de l'icône).
    mega_base_sid = {p["speciesId"]: base_ids[base] for _, p, base in megas}

    def evolutions(p):
        """Évolutions de p : ordre de PvPoke (ligne de la même forme
        régionale), puis celles que seul le jeu connaît."""
        sid = p["speciesId"]
        targets = []
        region = next((r for r in GAME_FORMS.values() if sid.endswith("_" + r)), None)
        for t in (p.get("family") or {}).get("evolutions", []):
            # Une forme régionale évolue en la forme de sa région quand elle
            # existe (Colimucus de Hisui → Muplodocus de Hisui).
            if region and not t.endswith("_" + region) and f"{t}_{region}" in label_of:
                t = f"{t}_{region}"
            if t in label_of and t not in mega_of and t not in targets:
                targets.append(t)
        known = branches.get(sid)
        if known is not None:
            # Le jeu fait foi : seulement les évolutions qu'il permet.
            targets = [t for t in targets if t in known]
            targets += [t for t in known if t not in targets and t not in mega_of]
        else:
            known = {}
        out = []
        for t in targets:
            if t in known:
                out.append(evolution_entry(known[t], label_of[t], game_by_id, move_names))
            else:
                out.append({"to": label_of[t]})
        return out

    for label, p in choose_species(data["pokemon"], fr) + [(l, p) for l, p, _ in megas]:
        b = p["baseStats"]
        base_name = mega_of.get(p["speciesId"])
        # Une méga reprend la famille et le stade de son espèce de base.
        family_of = by_id[base_ids[base_name]] if base_name else p
        types = [t for t in p["types"] if t in TYPES_FR]
        fast = sorted(set(p.get("fastMoves", [])))
        # Attaques « + » des super-méga (Rafale Psy +…) : liste à part chez
        # PvPoke, qui contient aussi des attaques spéciales (Gulp Missile),
        # écartées.
        plus = [m for m in p.get("extraChargedMoves", []) if m in mega_moves]
        charged = sorted(set(p.get("chargedMoves", []) + plus))
        elite = sorted(set(p.get("eliteMoves", [])))
        used.update(fast)
        used_fast.update(fast)
        used.update(charged)
        entry = {
            "dex": p["dex"], "name": label,
            "atk": b["atk"], "def": b["def"], "sta": b["hp"],
            "types": types, "fast": fast, "charged": charged,
            "elite": elite,
            "family": (family_of.get("family") or {}).get("id")
            or family_of["speciesId"].upper(),
            "stage": stage(family_of),
        }
        if base_name:
            entry["mega"] = base_name
            energy = mega_energy.get(p["speciesId"])
            if energy and energy[0]:
                entry["megaEnergy"] = energy[0]
                if energy[1]:
                    entry["megaEnergyNext"] = energy[1]
                if energy[2]:
                    entry["megaMove"] = move_names.get(energy[2], energy[2])
        else:
            evos = evolutions(p)
            if evos:
                entry["evolutions"] = evos
            entry.update(extras.get(p["speciesId"], {}))
        if icons:
            sprite, shiny = sprite_of(
                p["speciesId"], p["dex"], tokens.get(p["speciesId"], ""),
                mega_base_sid.get(p["speciesId"]), icons)
            if sprite:
                entry["sprite"] = sprite
                if not shiny:
                    entry["spriteShiny"] = False
        result.append(entry)
    moves = {}
    for m in data["moves"]:
        if m["moveId"] not in used or m["type"] not in TYPES_FR:
            continue
        fast = m.get("energyGain", 0) > 0 or (
            m.get("energy", 0) == 0 and m["moveId"] in used_fast
        )
        moves[m["moveId"]] = {
            "name": move_name(m["moveId"], m["name"], fr_moves),
            "type": m["type"],
            "power": m.get("power", 0),
            # Immédiate si elle rapporte de l'énergie ; Morphing (ni gain ni coût)
            # l'est aussi. Lutte coûte de l'énergie : elle est chargée.
            "fast": fast,
        }
        if not fast and m.get("energy", 0) > 0:
            moves[m["moveId"]]["energy"] = m["energy"]
        if fast and m.get("energyGain", 0) > 0:
            # Énergie rapportée et durée en tours de 0,5 s (combat de dresseurs).
            moves[m["moveId"]]["energyGain"] = m["energyGain"]
            moves[m["moveId"]]["turns"] = m.get("turns") or max(1, m.get("cooldown", 500) // 500)
        effects = move_effects(m)
        if effects:
            moves[m["moveId"]]["effects"] = effects
        if m.get("isMegaMove"):
            # Attaque « + » : ×1,3 quand un super-méga la lance (PvPoke).
            moves[m["moveId"]]["megaBonus"] = True
        if m.get("archetype"):
            # Catégorie PvPoke (« Nuke », « Spam/Bait »…), traduite dans l'appli.
            moves[m["moveId"]]["archetype"] = m["archetype"]
    # Méga juste après les formes de leur numéro (ordre stable).
    result.sort(key=lambda s: (s["dex"], "mega" in s))
    for s in result:
        s["fast"] = [m for m in s["fast"] if m in moves and moves[m]["fast"]]
        s["charged"] = [m for m in s["charged"] if m in moves and not moves[m]["fast"]]
        s["elite"] = [m for m in s["elite"] if m in s["fast"] or m in s["charged"]]
    with open(out_species, "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, separators=(",", ":"))
    with open(out_moves, "w", encoding="utf-8") as f:
        json.dump(moves, f, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
    print(f"{len(result)} espèces et {len(moves)} attaques écrites")


if __name__ == "__main__":
    main(*sys.argv[1:9])
