# Intervalle moyen entre passages aux arrêts du réseau Star (GTFS, Rennes)

Calcul de l'intervalle moyen théorique entre passages aux arrêts du réseau secondaire Star (Rennes Métropole) aux heures de pointe d'un mardi type, à partir des données GTFS, puis export en GeoPackage pour une cartographie sous QGIS.

## Contenu du dépôt

- `gtfs-temps-arret.Rmd` : script principal d'analyse en R, avec la méthode détaillée (sélection du périmètre, calcul des intervalles, agrégation par arrêt et export des couches)
- `gtfs-temps-arret.md` : rendu markdown du document
- `data/` *(non versionné)* : fichiers GTFS décompressés
- `res/` *(généré)* : couches exportées (`star_intervalles_2154.gpkg`)

## Données

- **Horaires théoriques du réseau Star** : Keolis Rennes, format GTFS (flux valide du 10/11/2025 au 15/12/2025)  
  source : <https://transport.data.gouv.fr/datasets/versions-des-horaires-theoriques-des-lignes-de-bus-et-de-metro-du-reseau-star-dans-les-formats-gtfs-et-netex-ainsi-que-les-urls-dacces-au-gtfs-rt-1>

## Configuration

**Packages R à installer au préalable :**

- **`dplyr`**
- **`stringr`**
- **`hms`**
- **`sf`**
- **`rmarkdown`**

**Paramètres** (dossier des données, journée, créneaux, seuils, chemin d'export) : valeurs définies dans les chunks correspondants du `.Rmd`.

## Workflow

1. **Sélection du périmètre** : choix des offres, du service de la journée cible et des voyages correspondants.
2. **Calcul des intervalles** : écart entre passages consécutifs d'une même ligne, dans un même sens, à un même arrêt, sur les créneaux de pointe du matin et du soir, avec un seuil minimal de passages.
3. **Agrégation et export** : moyenne par nom d'arrêt et export en GeoPackage (Lambert 93) des arrêts et des tracés des lignes retenues.