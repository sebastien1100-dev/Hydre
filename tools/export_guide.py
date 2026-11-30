"""Hydre : guide des métiers de wowtbc.gg (Warcraft Forever) » Hydre/Modules/SavoirFaire/GuideData.lua.

Données reprises UNE FOIS, avec l'accord de l'auteur du site (obtenu par le joueur, noté le 30/11/2026), source
citée dans le jeu (infobulle de l'onglet Étapes du panneau « monter le métier »).

Pour chaque métier du site : le parcours de montée (tranches de niveaux, recette, nombre de fabrications, « tout
fabriquer, sert plus loin ») et, pour chaque recette, ses niveaux de couleur (jaune, vert, gris), son niveau
d'apprentissage, sa source (maître ou recette à trouver), l'objet fabriqué et ses composants. Les numéros de recette
et d'objet sont ceux du jeu (mêmes que C_TradeSkillUI) : Hydre affiche les noms français lus dans le client.

Prix de l'hôtel des ventes : pas repris pour l'instant (porte ouverte : --prices les ajoute, champ « ah » par objet,
en cuivre, relevés par le site tous les 1 à 3 jours).

Usage : python tools/export_guide.py [--prices]
Le script ne fait que lire des données JSON (rien n'est exécuté).
"""
import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Hydre" / "Modules" / "SavoirFaire" / "GuideData.lua"
SITE = "https://wowtbc.gg"
FIRST = "/warcraftforever/professions/blacksmithing/"
UA = {"User-Agent": "Mozilla/5.0 (Hydre addon, export du guide des metiers)"}


def page(path):
    url = f"{SITE}/page-data{path}page-data.json"
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))["result"]["pageContext"]


def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def export(prices):
    first = page(FIRST)
    links = first["professionLinks"]
    lines = [
        "-- Hydre, module Savoir-faire : guide des métiers de wowtbc.gg (Warcraft Forever), repris une fois avec",
        "-- l'accord de l'auteur du site (30/11/2026). Fichier GÉNÉRÉ par tools/export_guide.py : ne pas modifier à",
        "-- la main. Source citée dans le jeu (infobulle de l'onglet Étapes).",
        "-- profs[n° de métier] = { name (anglais), leveling = { { de, à, recette, fabrications, toutFaire } },",
        "--   recipes = { [n° de recette] = { jaune, vert, gris, apprise à, source (\"t\" maître, \"r\" recette),",
        "--   objet, nombre fabriqué, { n° de composant, quantité, ... } } } }",
        "-- ah[n° d'objet] = prix à l'hôtel des ventes (cuivre) : vide tant que --prices n'est pas utilisé.",
        "local Hydre = _G.Hydre",
        "local P = Hydre.SavoirFaire or {}",
        "Hydre.SavoirFaire = P",
        "P.GuideData = {",
        '\tsource = "wowtbc.gg",',
        '\tat = "30/11/2026",',
        "\tprofs = {",
    ]
    ah = {}
    total = 0
    for link in links:
        pc = first if link["path"] == FIRST else page(link["path"])
        prof = pc["profession"]
        lines.append(f"\t\t[{prof['id']}] = {{ name = {lua_str(prof['name'])},")
        lines.append("\t\t\tleveling = {")
        for st in prof.get("leveling") or []:
            a, b = st["skill"]
            all_ = ", true" if st.get("craftAll") else ""
            lines.append(f"\t\t\t\t{{ {a}, {b}, {st['recipe']}, {st['crafts']}{all_} }},")
        lines.append("\t\t\t},")
        lines.append("\t\t\trecipes = {")
        for cat in prof["categories"]:
            for r in cat["recipes"]:
                y, g, grey = (r.get("skill") or [0, 0, 0])[:3]
                src = '"t"' if r.get("source") == "trainer" else '"r"'
                item = r.get("item") or {}
                reag = []
                for rg in r.get("reagents") or []:
                    reag += [str(rg["id"]), str(rg.get("count", 1))]
                    if prices and rg.get("price"):
                        ah[rg["id"]] = rg["price"]
                lines.append(
                    f"\t\t\t\t[{r['id']}] = {{ {y}, {g}, {grey}, {r.get('learn') or 0}, {src}, "
                    f"{item.get('id') or 0}, {item.get('count') or 1}, {{ {', '.join(reag)} }} }},")
                total += 1
        lines.append("\t\t\t},")
        lines.append("\t\t},")
        print(f"{prof['name']} : {len(prof.get('leveling') or [])} étape(s)")
    lines.append("\t},")
    lines.append("\tah = {")
    for k in sorted(ah):
        lines.append(f"\t\t[{k}] = {ah[k]},")
    lines.append("\t},")
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"{OUT} : {len(links)} métier(s), {total} recette(s)")


if __name__ == "__main__":
    export("--prices" in sys.argv)
