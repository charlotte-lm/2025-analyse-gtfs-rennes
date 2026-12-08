Données GTFS : intervalle moyen entre passages de dessertes
================

- [Objectifs](#objectifs)
- [Méthodologie](#méthodologie)
- [Configuration et import des
  données](#configuration-et-import-des-données)
- [Exploration et sélection par ligne
  (`routes`)](#exploration-et-sélection-par-ligne-routes)
- [Exploration et sélection par service (`calendar$service_id` et
  `trips$service_id`)](#exploration-et-sélection-par-service-calendarservice_id-et-tripsservice_id)
- [Calcul d’intervalle et sélection selon les créneaux et la fréquence
  dans
  `stop_times`](#calcul-dintervalle-et-sélection-selon-les-créneaux-et-la-fréquence-dans-stop_times)
- [Agrégation et résumé](#agrégation-et-résumé)
- [Préparation et export des couches
  géographiques](#préparation-et-export-des-couches-géographiques)
- [Limites et perspectives](#limites-et-perspectives)
- [Documentation](#documentation)

## Objectifs

Ce document propose une exploration et une analyse de l’offre théorique
du réseau de transport en commun Star (organisé par Rennes Métropole et
exploité par Keolis) à partir de données GTFS (General Transit Feed
Specification). Elle sera restituée sous la forme d’une cartographie.

L’objectif est de caractériser le niveau de service du réseau
secondaire, c’est-à-dire hors lignes structurantes (métro et lignes
Chronostar, les deux services de haut niveau du réseau), durant les
périodes de pointe.

L’analyse vise plus particulièrement les trajets domicile-travail sur le
périmètre métropolitain, avec en perspective un indicateur principal :
l’intervalle moyen théorique entre passages des dessertes.

L’analyse consiste à mesurer l’intervalle moyen entre deux dessertes,
c’est à dire entre deux passages d’un bus de la même ligne allant dans
la même direction.

Ces intervalles moyens par dessertes sont ensuite moyennés à l’arrêt
physique, afin de comparer l’offre sur l’ensemble de son périmètre.

------------------------------------------------------------------------

## Méthodologie

Le traitement s’articule autour de trois grandes étapes :

- exploration et sélection du périmètre
- mesure de l’intervalle entre passages
- synthèse et agrégation de l’indicateur

### Exploration et sélection du périmètre

**Sélection des lignes**\
L’analyse s’intéresse au réseau métropolitain hors services à haut
niveau (métro et Chronostar). La première étape consiste à identifier
les offres cibles dans la table `routes`, en excluant aussi les offres
spécifiques (transports scolaires par exemple).

**Journée type et heures de pointe**\
L’analyse cible particulièrement les déplacements quotidiens
domicile-travail. Elle n’intégrera les données que d’une seule journée,
qui doit être ouvrée et hors vacances scolaires. Les données ne seront
étudiées que sur les périodes de pointe du matin et du soir.

**Terminus exclus**\
L’arrivée à un terminus ne donnant pas lieu à une montée, leurs
intervalles de passages ne seront pas calculés.

### Mesure de l’intervalle entre passages

**Intervalle moyen plutôt que temps d’attente**\
L’indicateur mesure l’intervalle moyen entre dessertes, plutôt qu’un
temps d’attente à l’arrêt, l’arrivée à l’arrêt sur le réseau
métropolitain ne pouvant pas être considérée comme aléatoire.

En effet, comme le rappelle la synthèse de littérature scientifique sur
la modélisation de l’attente aux arrêts ([*Transport Reviews*,
2020](https://www.tandfonline.com/doi/full/10.1080/01441647.2020.1806942),
reprenant les travaux de Holroyd et Scraggs, 1966), la relation
classique d’arrivée aléatoire (temps d’attente égal à la moitié de
l’intervalle) ne s’applique qu’aux lignes très fréquentes (intervalle
inférieur à 10-15 minutes), qui correspondent essentiellement aux lignes
de métro et Chronostar sur le réseau étudié.

Sur les lignes à fréquence plus espacée, les usagers planifient leur
venue selon la fiche horaire : l’intervalle moyen entre passages mesure
alors non pas une attente subie au hasard, mais le degré de souplesse
horaire de la ligne.

**Seuil minimal de fréquence**\
Mesurer un intervalle moyen implique de disposer d’un nombre suffisant
de voyages sur les créneaux cible. Seules les lignes proposant une
fréquence minimale seront sélectionnées. Le choix des créneaux horaires
cible pourra être influencé par cet impératif.

**Plusieurs opérations effectuées**\
- déduplication des passages simultanés - calcul des intervalles avec
`lead()` - affectation aux créneaux - neutralisation de l’intervalle du
dernier passage de chaque créneau - filtre nombre minimal de passages
par créneau

### Agrégation et export

L’analyse devant être restituée sous forme de cartographie, elle
implique une agrégation à l’arrêt, puisque un même arrêt physique peut
correspondre à plusieurs arrêts théoriques :

- la plupart des arrêts physiques ont au moins deux arrêts théoriques,
  un pour chaque direction ;
- si plusieurs lignes desservent l’arrêt, leur arrêt théorique peut être
  différent

Cela suppose de mesurer l’indicateur au niveau de l’arrêt physique.
L’attribut `parent_station` n’étant pas renseigné dans les données GTFS
du Star, c’est l’attribut `stop_name` qui fait l’objet de l’agrégation,
après vérification de l’absence d’un même nom d’arrêt dans deux secteurs
éloignés.

------------------------------------------------------------------------

## Configuration et import des données

### Packages

``` r
library(dplyr)
library(stringr)
library(hms)
library(sf)
```

### Téléchargement des fichiers

Les fichiers sources ont été téléchargés le 15 novembre 2025 au format
zip depuis la page du Star sur la plateforme gouvernementale
[transport.data.gouv.fr](https://transport.data.gouv.fr/datasets/versions-des-horaires-theoriques-des-lignes-de-bus-et-de-metro-du-reseau-star-dans-les-formats-gtfs-et-netex-ainsi-que-les-urls-dacces-au-gtfs-rt-1)
et déposés dans le dossier `data/gtfs` une fois décompressé.

### Import des données

``` r
# fonction - liste .txt vers df
import_files_txt <- function(dir) {
  files <- list.files(path = dir, pattern = "\\.txt$") # liste fichiers du répertoire
  for (i in seq_along(files)) { # boucle sur les fichiers
    name <- sub("\\.txt$", "", files[i]) # récupération nom fichier sans `.txt`
    df <- read.csv(paste0(dir, files[i]), fileEncoding = "UTF-8-BOM") # création df
    assign(name, df, envir = .GlobalEnv) # chargement dans l'environnement
  }
}

# import données
import_files_txt("data/gtfs/")

# suppression fichiers non utilisés
rm(agency)
rm(fare_attributes)

# informations sur les données
knitr::kable(feed_info, scientific = FALSE)
```

| feed_publisher_name | feed_publisher_url | feed_lang | feed_start_date | feed_end_date | feed_version | feed_contact_email | feed_contact_url |
|:---|:---|:---|---:|---:|---:|:---|:---|
| Keolis Rennes | <https://data.explore.star.fr> | fr | 20251110 | 20251215 | 2.025111e+13 | NA | NA |

------------------------------------------------------------------------

## Exploration et sélection par ligne (`routes`)

Identification des identifiants des lignes cibles.

### Offres et nombre de lignes

La table `routes` étudiée décrit les différentes lignes du réseau, qui
portent deux identifiants uniques, `route_id`, `route_short_name`.
L’attribut `route_desc` renseigne l’offre associée.

**Nombre de lignes par offre** :

``` r
routes__explo <- routes %>% 
  select(route_id, route_short_name, route_desc) %>% 
  group_by(route_desc) %>% 
  summarise(
    nb_lignes_id = n_distinct(route_id),
    nb_lignes_noms_courts = n_distinct(route_short_name, na.rm = TRUE),
    .groups = "drop"
  )



knitr::kable(
  routes__explo, 
  caption = paste0(n_distinct(routes__explo$route_desc), " offres identifiées")
  )
```

| route_desc         | nb_lignes_id | nb_lignes_noms_courts |
|:-------------------|-------------:|----------------------:|
|                    |            1 |                     1 |
| BreizhGo           |            1 |                     1 |
| CHRONOSTAR         |            8 |                     8 |
| Complémentaire     |           38 |                    38 |
| Evènementiel       |            3 |                     3 |
| Express            |           15 |                    15 |
| Inter-quartiers    |            6 |                     6 |
| Intercommunale     |            2 |                     2 |
| Métro              |            2 |                     2 |
| Métropolitaine     |           29 |                    29 |
| STAR de Nuit       |            5 |                     5 |
| Spéciale           |            2 |                     2 |
| Transport scolaire |           39 |                    39 |
| Urbaine            |            5 |                     5 |

14 offres identifiées

### Sélection des lignes

En plus du métro et de Chronostar (lignes structurantes), sont écartées
les offres spécifiques ou marginales (`Transport scolaire`,
`STAR de Nuit`, `Evènementiel`, `Spéciale`). Initialement sélectionnées,
les offres `Express` et `Complémentaire` ont finalement été écartées car
leurs créneaux étaient trop peu nombreux.

Après vérification sur le [site du
STAR](https://www.star.fr/se-deplacer), les catégories retenues
regroupent les lignes des offres “Urbaine”, “Métropolitaine”,
“Intercommunale” et “Inter-quartiers”.

``` r
routes__select <- routes %>% 
  filter(route_desc %in% c(
    "Urbaine", 
    "Métropolitaine", 
    "Intercommunale", 
    "Inter-quartiers"
    ))

knitr::kable(
  routes__select %>% select(route_id, route_short_name, route_long_name, route_desc),
  caption = paste0(n_distinct(routes__select$route_id), " lignes sélectionnées"))
```

| route_id | route_short_name | route_long_name | route_desc |
|:---|:---|:---|:---|
| 6-0010 | 10 | Rennes (Beaulieu Chimie) \<\> Rennes (Porte de Cleunay) | Urbaine |
| 6-0011 | 11 | Rennes (La Poterie) \<\> Vezin-le-Coquet (ZI Ouest) | Urbaine |
| 6-0012 | 12 | Rennes (Villejean-Université) \<\> Saint-Grégoire \<\> Rennes (La Poterie) | Urbaine |
| 6-0013 | 13 | Chantepie (Cucé) \<\> Rennes \<\> Saint-Jacques-de-la-Lande \<\> Bruz (Porte de Ker-Lann) | Urbaine |
| 6-0014 | 14 | Cesson-Sévigné (Monniais) \<\> Rennes (Roazhon Park) | Urbaine |
| 6-0032 | 32 | Saint-Grégoire (Edonia) \<\> Rennes (Alma Sud) | Inter-quartiers |
| 6-0034 | 34 | Rennes (ZA Saint-Sulpice) \<\> Cesson-Sévigné \<\> Chantepie (Rosa Parks) | Inter-quartiers |
| 6-0035 | 35 | Rennes (The Land) \<\> Rennes (Villejean-Université) | Inter-quartiers |
| 6-0037 | 37 | Rennes (Henri Fréville) \<\> Saint-Jacques-de-la-Lande (Morinais) | Inter-quartiers |
| 6-0038 | 38 | Cesson-Sévigné (Monniais) \<\> Cesson-Sévigné (Ménouriais) | Inter-quartiers |
| 6-0039 | 39 | Saint-Grégoire (Maison Blanche) \<\> Saint-Grégoire (Paul-Emile Victor) | Inter-quartiers |
| 6-0050 | 50 | Thorigné-Fouillard (Landelles) \<\> Cesson-Sévigné (Cesson - Viasilva) | Métropolitaine |
| 6-0051 | 51 | Betton (Champ Devant) \<\> Rennes (Les Gayeulles) | Métropolitaine |
| 6-0052 | 52 | La Chapelle-des-Fougeretz (Besneraie) \<\> Montgermont \<\> Rennes \<\> Pacé \<\> Saint-Gilles (Ile des Bois) | Métropolitaine |
| 6-0053 | 53 | Rennes (République) \<\> Vezin-le-Coquet \<\> L’Hermitage \<\> La Chapelle-Thouarault (Ville aux Archers) | Métropolitaine |
| 6-0054 | 54 | Rennes (Charles de Gaulle) \<\> Le Rheu \<\> Cintré (Clos de la Vallée) | Métropolitaine |
| 6-0055 | 55 | Rennes (Charles de Gaulle) \<\> Mordelles \<\> Le Verger (Le Verger Eglise) | Métropolitaine |
| 6-0056 | 56 | Rennes (Charles de Gaulle) \<\> Chavagne (Croix Blanche) | Métropolitaine |
| 6-0059 | 59 | Rennes (Henri Fréville) \<\> Bruz (Bruz Gare) | Métropolitaine |
| 6-0061 | 61 | Rennes (Henri Fréville) \<\> Noyal-Châtillon-sur-Seiche \<\> Saint-Erblon (Parc d’Activités) | Métropolitaine |
| 6-0062 | 62 | Rennes (La Poterie) \<\> Vern-sur-Seiche (Croix Malinge) | Métropolitaine |
| 6-0064 | 64 | Acigné (Timonière) \<\> Cesson-Sévigné (Cesson - Viasilva) | Métropolitaine |
| 6-0065 | 65 | Rennes (Villejean-Université) \<\> Pacé \<\> Parthenay-de-Bretagne (Parthenay Fontaine) | Métropolitaine |
| 6-0067 | 67 | Brécé (Anjou) \<\> Cesson-Sévigné \<\> Rennes (République) | Métropolitaine |
| 6-0068 | 68 | Gévezé (Cheval Blanc) \<\> Rennes (Villejean-Université) | Métropolitaine |
| 6-0070 | 70 | Saint-Sulpice-la-Forêt (Cropy) \<\> Betton \<\> Rennes (Les Gayeulles) | Métropolitaine |
| 6-0071 | 71 | Chevaigné (Pommiers) \<\> Betton \<\> Rennes (Les Gayeulles) | Métropolitaine |
| 6-0072 | 72 | Rennes (Henri Fréville) \<\> Chartres-de-Bretagne \<\> Pont-Péan (Bois Esnault) | Métropolitaine |
| 6-0073 | 73 | Rennes (La Poterie) \<\> Vern-sur-Seiche \<\> Saint-Armel \<\> Corps-Nuds (Corps-Nuds Gare) | Métropolitaine |
| 6-0074 | 74 | Rennes (Henri Fréville) \<\> Orgères \<\> Bourgbarré (Centre de Loisirs) | Métropolitaine |
| 6-0075 | 75 | Nouvoitou (Parc des Sports) \<\> Vern-sur-Seiche \<\> Rennes (La Poterie) | Métropolitaine |
| 6-0076 | 76 | Rennes (Lycée Basch) \<\> Vezin-le-Coquet \<\> Le Rheu \<\> Mordelles (Mordelles Pâtis) | Métropolitaine |
| 6-0077 | 77 | Rennes (Villejean-Université) \<\> Pacé (Pâtis Roussel) | Métropolitaine |
| 6-0078 | 78 | Cesson-Sévigné (Cesson-Viasilva) \<\> Betton (La Haute Plesse) \<\> Saint-Grégoire \<\> Rennes (Villejean-Université) | Métropolitaine |
| 6-0079 | 79 | Rennes (Henri Fréville) \<\> Pont-Péan \<\> Laillé (Gingouillère) | Métropolitaine |
| 6-0080 | 80 | Rennes (Henri Fréville) \<\> Laillé (Gingouillère) | Métropolitaine |
| 6-0081 | 81 | Rennes (Villejean-Université) \<\> Clayes \<\> Romillé (Romillé Collège) | Métropolitaine |
| 6-0082 | 82 | Rennes (Villejean-Université) \<\> Romillé \<\> Langan \<\> La Chapelle-Chaussée \<\> Bécherel \<\> Miniac-sous-Bécherel (Miniac Eglise) | Métropolitaine |
| 6-0083 | 83 | Thorigné-Fouillard (ZA Bellevue) \<\> Cesson-Sévigné \<\> Rennes (Les Gayeulles) | Métropolitaine |
| 6-0090 | 90 | Bruz (Lavoisier) \<\> Bruz (DGA-MI) | Intercommunale |
| 6-0091 | 91 | Noyal-Châtillon-sur-Seiche (Petite Saudrais) \<\> Chartres-de-Bretagne \<\> Bruz (Cicé Blossac/Pont-Réan) | Intercommunale |
| 6-0510 | 510 | Saint-Jacques-de-la-Lande (Saint-Jacques - Gaîté) -\> Bruz (Pont-Réan) | Métropolitaine |

42 lignes sélectionnées

------------------------------------------------------------------------

## Exploration et sélection par service (`calendar$service_id` et `trips$service_id`)

### Sélection des services (`service_id`) dans `calendar`

La table `calendar` décrit les différents services de la période
étudiée. Elle comprend les champs `service_id`, des champs de date de
début et de fin (`start_date` et `end_date`) et un champ par jour de la
semaine (`monday`, `tuesday`, etc).

Afin d’étudier l’offre durant un jour ouvré type, les horaires d’une
seule journée seront étudiés, ceux du mardi 18 novembre 2025 (le mardi
est la journée la moins télétravaillée selon une étude de Deskare,
développeur de logiciel de travail à distance).

**Informations sur le calendrier**

``` r
knitr::kable(calendar_dates)
```

| service_id       |     date | exception_type |
|:-----------------|---------:|---------------:|
| prog-00000000040 | 20251111 |              2 |

**Informations sur les services à la date cible**

``` r
calendar__select <- calendar %>% 
  filter(
    start_date <= 20251118,
    end_date >= 20251118,
    tuesday == 1
  )
knitr::kable(calendar__select)
```

| service_id | monday | tuesday | wednesday | thursday | friday | saturday | sunday | start_date | end_date |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| expl-12_MARDI | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 20251118 | 20251118 |
| prog-00000000003 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 20251111 | 20251209 |
| prog-00000000036 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 20251111 | 20251209 |
| prog-00000000040 | 1 | 1 | 0 | 1 | 1 | 0 | 0 | 20251110 | 20251215 |
| prog-00000000078 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 20251118 | 20251209 |
| prog-00000000079 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 20251118 | 20251209 |

### Exploration des voyages (`service_id`) dans `trips` avec filtre sur `calendar__select`

La table `trips` compte une entité pour chaque voyage effectué. Il
comprend notamment les champs `trip_id`, `service_id`, `route_id` et
`direction_id`.

**Nombre de lignes (`route_id`) et de voyages (`trip_id`) par service
cible**

``` r
services__explo <- trips %>% 
  select(service_id, route_id, trip_id) %>%
  filter(
    service_id %in% calendar__select$service_id, # filtre du service sur `calendar__select`
    route_id %in% routes__select$route_id) %>% # filtre des lignes sur `routes__select`
  group_by(service_id) %>%
  summarise(
    nb_routes = n_distinct(route_id), # nombre de lignes en circulation par service
    nb_trips = n_distinct(trip_id), # nombre de voyages par service
    .groups = "drop"
  )

knitr::kable(services__explo)
```

| service_id       | nb_routes | nb_trips |
|:-----------------|----------:|---------:|
| expl-12_MARDI    |        41 |     2651 |
| prog-00000000040 |         1 |       24 |

Dans les données étudiées, le service “expl-12_MARDI” représente 41
lignes pour 2651 voyages. Il est vraisemblablement le service normal du
mardi 18 novembre. Le service “prog-00000000040” compte une ligne pour
24 voyages, correspondant à un cas particulier.

**Identification des lignes des services particuliers**

``` r
knitr::kable(trips %>%
               filter(
                 route_id %in% routes__select$route_id, # filtre des lignes sur `routes__select`
                 service_id == "prog-00000000040" # filtre sur le service particulier
                 ) %>%
               inner_join(
                 routes %>%
                   select(route_id, route_short_name, route_desc),
                 by = "route_id"
                 ) %>%
               distinct(route_id, route_short_name, route_desc)
             )
```

| route_id | route_short_name | route_desc     |
|:---------|:-----------------|:---------------|
| 6-0510   | 510              | Métropolitaine |

Après vérification sur le site internet du Star, la ligne 510 est une
ligne régulière (<https://www.star.fr/reseau-star/bus-metro/ligne/510>).
Vu le nombre de voyages qu’elle représente durant la journée d’étude,
elle est conservée dans l’analyse.

### Sélection des voyages cibles dans `trips`

``` r
trips__select <- trips %>% 
  filter(
    route_id %in% routes__select$route_id, # filtre des lignes sur `routes__select`
    service_id %in% services__explo$service_id # filtre sur les services de la journée cible
  )
```

------------------------------------------------------------------------

## Calcul d’intervalle et sélection selon les créneaux et la fréquence dans `stop_times`

La table `stop_times` décrit l’ensemble des horaires de l’ensemble des
voyages. Elle comprend notamment les champs `trip_id`, `stop_id`,
`stop_sequence` et `shape_dist_traveled`. Les heures d’arrivée et de
départ `arrival_time` et `departure_time` sont exprimées au format
HH:MM:SS (character). Seule l’heure d’arrivée (`arrival_time`) sera
utilisée dans le calcul des intervalles, les écarts avec departure_time
étant négligeables.

### Préparation de `stop_times` : filtre sur voyages cibles, conversion en secondes, jointure direction et ligne

Plusieurs opérations sont effectuées pour optimiser les traitements et
préparer l’analyse :

- filtre de la table `stop_times` sur les `trip_id` cibles
- conversion de l’heure d’arrivée à l’arrêt théorique (`arrival_time`)
  en secondes
- jointure `trips$direction_id` sur `stop_times`

``` r
stop_times__prepa <- stop_times %>% 
  # filtre sur `trips__select`
  filter(trip_id %in% trips__select$trip_id) %>% 
  # conversion de l'heure d'arrivée HMS vers secondes
  mutate(
    arrival_time__sec = 
      as.numeric(str_sub(arrival_time, 1, 2)) * 3600 +
      as.numeric(str_sub(arrival_time, 4, 5)) * 60 +
      as.numeric(str_sub(arrival_time, 7, 8))
    ) %>% 
  # jointure direction_id et route_id
  inner_join(
    trips__select %>% 
      select(trip_id, direction_id, route_id), 
    by = c("trip_id")
  ) %>% 
  # jointure route_short_name et route_desc
  inner_join(
    routes__select %>% 
      select(route_id, route_short_name, route_desc),
    by = c("route_id")
  )
```

**Horaires minimum et maximum de `stop_times__prepa`**

``` r
knitr::kable(stop_times__prepa %>%
               summarise(
                 min_sec = min(arrival_time__sec, na.rm = TRUE),
                 max_sec = max(arrival_time__sec, na.rm = TRUE),
                 min_hms = as_hms(min_sec),
                 max_hms = as_hms(max_sec),
                 nb_format_inattendu = sum(!str_detect(arrival_time, "^\\d{2}:\\d{2}:\\d{2}$"), na.rm = TRUE),
                 nb_na = sum(is.na(stop_times__prepa$arrival_time)),
                 nb_passages_double = n() - n_distinct(route_short_name, trip_id, stop_id)
                 )
             )
```

| min_sec | max_sec | min_hms  | max_hms  | nb_format_inattendu | nb_na | nb_passages_double |
|--------:|--------:|:---------|:---------|--------------------:|------:|-------------------:|
|   20221 |   90000 | 05:37:01 | 25:00:00 |                   0 |     0 |                  0 |

### Calcul des intervalles et exclusion terminus

Les intervalles sont calculés pour toutes les dessertes, c’est à dire
chaque combinaison arret-ligne-sens
(`stop_id`-`route-id`-`direction-id`), sauf dans deux cas : - les
arrivées en terminus (pas de montée de voyageurs) - les passages
simultanés (deux bus de la même ligne avec arrêts, horaires et direction
identiques)

``` r
stop_times__prepa <- stop_times__prepa %>% 
  # exclusion des terminus
  group_by(trip_id) %>%
  filter(stop_sequence < max(stop_sequence)) %>%
  ungroup() %>%
  # doublons (passages simultanés) supprimés
  distinct(route_id, direction_id, stop_id, arrival_time__sec, .keep_all = TRUE) %>%
  # calcul des intervalles par ligne x sens x arrêt
  group_by(route_id, route_short_name, route_desc, direction_id, stop_id) %>%
  arrange(arrival_time__sec, trip_id, .by_group = TRUE) %>% # tri par horaire puis trip_id
  mutate(
    arrivee_suivante__sec = lead(arrival_time__sec), # récupération horaire passage suivant
    intervalle_sec = arrivee_suivante__sec - arrival_time__sec, # calcul intervalle
    intervalle_min = intervalle_sec / 60 # conversion en minutes
  ) %>%
  ungroup()
```

### Exploration et sélection selon les créneaux

#### Définition des créneaux

Selon les résultats de l’[Enquête Ménages-Déplacements en
Ille-et-Vilaine (Audiar / Rennes Métropole, 2019,
p. 18-19)](https://bretagne-environnement.fr/sites/default/files/imports/synthese_emd-2018_web.pdf),
les déplacements liés au travail et aux études comptent deux créneaux de
pointe : 7h-9h et 16h-19h.

Afin d’intégrer les passages juste avant et juste après ces horaires,
l’analyse portera sur ces créneaux, augmentés d’une heure (une
demi-heure avant et une demi-heure après), soit 6h30-9h30 pour le matin
et 15h30-19h30 pour le soir.

``` r
# marge de temps des créneaux
temps_supp <- .5 * 3600

# créneaux domicile-travail cible en secondes depuis minuit
matin_debut <- 7 * 3600 - temps_supp
matin_fin <- 9 * 3600 + temps_supp
soir_debut <- 16 * 3600 - temps_supp
soir_fin <- 19 * 3600 + temps_supp
```

#### Ajout de l’attribut créneau dans la table `stop_times__prepa`

``` r
stop_times__prepa <- stop_times__prepa %>% 
  # renseignement de l'attribut créneau
  mutate(
    creneau = case_when(
      arrival_time__sec >= matin_debut & arrival_time__sec < matin_fin ~ "matin",
      arrival_time__sec >= soir_debut  & arrival_time__sec < soir_fin  ~ "soir",
      .default = "hors_creneau_cible"
      )
  )
```

#### Intervalle du dernier passage de la desserte exclu

Le dernier passage de chaque créneau n’a pas d’intervalle retenu, son
passage suivant étant hors créneau.

``` r
stop_times__prepa <-stop_times__prepa %>%
  group_by(route_id, direction_id, stop_id, creneau) %>%
  mutate(
    dernier_passage = arrival_time__sec == max(arrival_time__sec), # verification si dernier passage
    intervalle_sec = if_else(dernier_passage & creneau != "hors_creneau_cible", # si `dernier_passage`, valeur = NA 
                             NA_real_, intervalle_sec),
    intervalle_min = intervalle_sec / 60 # application de la règle à `intervalle_min`
  ) %>%
  ungroup() %>%
  select(-dernier_passage)
```

### Sélection selon un nombre minimal de passages

Afin d’assurer la cohérence statistique de l’analyse, tout en couvrant
l’ensemble du périmètre étudié, le calcul d’un intervalle moyen implique
une succession régulière de passages sur la période étudiée, et donc de
fixer un seuil. Il est considéré qu’un voyageur ne peut prendre qu’une
seule ligne dans une seule direction pour se rendre à destination. Ce
seuil est donc fixé pour les passages pour la combinaison
`stop_id`-`route_id`-`direction_id`.

Fixer ce seuil permet aussi d’harmoniser les sélections du soir et du
matin, les deux créneaux n’ayant pas la même durée. Ce seuil est fixé à
1 passage par heure par créneau, soit 3 passages sur 3h le matin et 4
passages sur 4h le soir.

#### Répartition des arrêts-lignes-sens selon le nombre de passages

- **matin**

``` r
# passages sur le créneau du matin 
dessertes_nb_passages_matin <- stop_times__prepa %>%
  filter(creneau == "matin") %>%
  group_by(route_id, route_short_name, direction_id, stop_id) %>%
  summarise(nb_passages = n(), .groups = "drop")


# répartition selon le nombre de passages observés
dessertes_nb_passages_matin_repartition <- dessertes_nb_passages_matin %>%
  count(nb_passages, name = "nb_arrets_ligne_sens") %>%
  arrange(nb_passages)

knitr::kable(
  dessertes_nb_passages_matin_repartition,
  caption = "Nombre d'arrêts-ligne-sens selon le nombre de passages (matin)"
)
```

| nb_passages | nb_arrets_ligne_sens |
|------------:|---------------------:|
|           1 |                    8 |
|           2 |                   29 |
|           3 |                   60 |
|           4 |                   90 |
|           5 |                  166 |
|           6 |                  177 |
|           7 |                  112 |
|           8 |                  240 |
|           9 |                  206 |
|          10 |                  179 |
|          11 |                  113 |
|          12 |                   66 |
|          13 |                    8 |
|          14 |                   39 |
|          15 |                   48 |
|          16 |                   16 |
|          17 |                    3 |

Nombre d’arrêts-ligne-sens selon le nombre de passages (matin)

- **soir**

``` r
# passages sur le créneau du soir
dessertes_nb_passages_soir <- stop_times__prepa %>%
  filter(creneau == "soir") %>%
  group_by(route_id, route_short_name, direction_id, stop_id) %>%
  summarise(nb_passages = n(), .groups = "drop")

# répartition selon le nombre de passages observés
dessertes_nb_passages_soir_repartition <- dessertes_nb_passages_soir %>%
  count(nb_passages, name = "nb_arrets_ligne_sens") %>%
  arrange(nb_passages)

knitr::kable(
  dessertes_nb_passages_soir_repartition,
  caption = "Nombre d'arrêts-ligne-sens selon le nombre de passages (soir)"
  )
```

| nb_passages | nb_arrets_ligne_sens |
|------------:|---------------------:|
|           1 |                    5 |
|           2 |                   20 |
|           3 |                   19 |
|           4 |                    7 |
|           5 |                   45 |
|           6 |                  108 |
|           7 |                  114 |
|           8 |                  106 |
|           9 |                  122 |
|          10 |                   91 |
|          11 |                  165 |
|          12 |                  141 |
|          13 |                   44 |
|          14 |                   90 |
|          15 |                  148 |
|          16 |                  166 |
|          17 |                   35 |
|          18 |                   21 |
|          19 |                   25 |
|          20 |                   11 |
|          21 |                    5 |
|          22 |                   26 |
|          23 |                   42 |
|          24 |                    3 |

Nombre d’arrêts-ligne-sens selon le nombre de passages (soir)

Sur l’ensemble des combinaisons ligne-sens-arrêt observés, 37 sur 1 560
seront écartées le matin (2,4 % avec moins de 3 passages) et 44 sur 1
559 le soir (2,8 % avec moins de 4 passages)

#### Sélection des combinaisons `stop_id`-`route_id`-`direction_id` avec seuil minimal valide

``` r
# arrêts éligibles par créneau
dessertes_select_matin <- dessertes_nb_passages_matin %>%
  filter(nb_passages >= 3) # (seuil >= 3 passages)

dessertes_select_soir <- dessertes_nb_passages_soir %>%
  filter(nb_passages >= 4) #  (seuil >= 4 passages)
```

#### Sélection finale dans `stop_times`

``` r
# filtre sur les dessertes éligibles par créneau
stop_times__select_matin <- stop_times__prepa %>%
  filter(creneau == "matin") %>%
  inner_join(
    dessertes_select_matin,
    by = c("route_id", "route_short_name", "direction_id", "stop_id")
  )

stop_times__select_soir <- stop_times__prepa %>%
  filter(creneau == "soir") %>%
  inner_join(
    dessertes_select_soir,
    by = c("route_id", "route_short_name", "direction_id", "stop_id")
  )

# fusion des deux sélections dans une table unique
stop_times__select <- bind_rows(
  stop_times__select_matin,
  stop_times__select_soir
)
```

### Mise à jour de la sélection des lignes

``` r
cat("Nombre de lignes sélectionnées avant le filtre sur les horaires : ", nrow(routes__select), "\n")
```

    ## Nombre de lignes sélectionnées avant le filtre sur les horaires :  42

``` r
routes__select <- routes__select %>%
  filter(route_id %in% stop_times__select$route_id)

cat("Nombre de lignes sélectionnées après : ", nrow(routes__select), "\n")
```

    ## Nombre de lignes sélectionnées après :  41

``` r
knitr::kable(routes__select)
```

| route_id | agency_id | route_short_name | route_long_name | route_desc | route_type | route_url | route_color | route_text_color | route_sort_order |
|:---|---:|:---|:---|:---|---:|:---|:---|:---|---:|
| 6-0010 | 1 | 10 | Rennes (Beaulieu Chimie) \<\> Rennes (Porte de Cleunay) | Urbaine | 3 | NA | EF859D | 1A171B | 1010 |
| 6-0011 | 1 | 11 | Rennes (La Poterie) \<\> Vezin-le-Coquet (ZI Ouest) | Urbaine | 3 | NA | 004F9E | FFFFFF | 1011 |
| 6-0012 | 1 | 12 | Rennes (Villejean-Université) \<\> Saint-Grégoire \<\> Rennes (La Poterie) | Urbaine | 3 | NA | BA65A5 | FFFFFF | 1012 |
| 6-0013 | 1 | 13 | Chantepie (Cucé) \<\> Rennes \<\> Saint-Jacques-de-la-Lande \<\> Bruz (Porte de Ker-Lann) | Urbaine | 3 | NA | 6F2282 | FFFFFF | 1013 |
| 6-0014 | 1 | 14 | Cesson-Sévigné (Monniais) \<\> Rennes (Roazhon Park) | Urbaine | 3 | NA | A96F23 | FFFFFF | 1014 |
| 6-0032 | 1 | 32 | Saint-Grégoire (Edonia) \<\> Rennes (Alma Sud) | Inter-quartiers | 3 | NA | 61C3D9 | 1A171B | 1032 |
| 6-0034 | 1 | 34 | Rennes (ZA Saint-Sulpice) \<\> Cesson-Sévigné \<\> Chantepie (Rosa Parks) | Inter-quartiers | 3 | NA | F39200 | 1A171B | 1034 |
| 6-0035 | 1 | 35 | Rennes (The Land) \<\> Rennes (Villejean-Université) | Inter-quartiers | 3 | NA | EF859D | 1A171B | 1035 |
| 6-0037 | 1 | 37 | Rennes (Henri Fréville) \<\> Saint-Jacques-de-la-Lande (Morinais) | Inter-quartiers | 3 | NA | E4003A | FFFFFF | 1037 |
| 6-0038 | 1 | 38 | Cesson-Sévigné (Monniais) \<\> Cesson-Sévigné (Ménouriais) | Inter-quartiers | 3 | NA | 008BD2 | FFFFFF | 1038 |
| 6-0039 | 1 | 39 | Saint-Grégoire (Maison Blanche) \<\> Saint-Grégoire (Paul-Emile Victor) | Inter-quartiers | 3 | NA | BA65A5 | FFFFFF | 1039 |
| 6-0050 | 1 | 50 | Thorigné-Fouillard (Landelles) \<\> Cesson-Sévigné (Cesson - Viasilva) | Métropolitaine | 3 | NA | FFCC00 | 1A171B | 1050 |
| 6-0051 | 1 | 51 | Betton (Champ Devant) \<\> Rennes (Les Gayeulles) | Métropolitaine | 3 | NA | 6F2282 | FFFFFF | 1051 |
| 6-0052 | 1 | 52 | La Chapelle-des-Fougeretz (Besneraie) \<\> Montgermont \<\> Rennes \<\> Pacé \<\> Saint-Gilles (Ile des Bois) | Métropolitaine | 3 | NA | 00893E | FFFFFF | 1052 |
| 6-0053 | 1 | 53 | Rennes (République) \<\> Vezin-le-Coquet \<\> L’Hermitage \<\> La Chapelle-Thouarault (Ville aux Archers) | Métropolitaine | 3 | NA | E4003A | FFFFFF | 1053 |
| 6-0054 | 1 | 54 | Rennes (Charles de Gaulle) \<\> Le Rheu \<\> Cintré (Clos de la Vallée) | Métropolitaine | 3 | NA | BA65A5 | FFFFFF | 1054 |
| 6-0055 | 1 | 55 | Rennes (Charles de Gaulle) \<\> Mordelles \<\> Le Verger (Le Verger Eglise) | Métropolitaine | 3 | NA | F39200 | 1A171B | 1055 |
| 6-0056 | 1 | 56 | Rennes (Charles de Gaulle) \<\> Chavagne (Croix Blanche) | Métropolitaine | 3 | NA | 00893E | FFFFFF | 1056 |
| 6-0059 | 1 | 59 | Rennes (Henri Fréville) \<\> Bruz (Bruz Gare) | Métropolitaine | 3 | NA | EF859D | 1A171B | 1059 |
| 6-0061 | 1 | 61 | Rennes (Henri Fréville) \<\> Noyal-Châtillon-sur-Seiche \<\> Saint-Erblon (Parc d’Activités) | Métropolitaine | 3 | NA | E4003A | FFFFFF | 1061 |
| 6-0062 | 1 | 62 | Rennes (La Poterie) \<\> Vern-sur-Seiche (Croix Malinge) | Métropolitaine | 3 | NA | 004F9E | FFFFFF | 1062 |
| 6-0064 | 1 | 64 | Acigné (Timonière) \<\> Cesson-Sévigné (Cesson - Viasilva) | Métropolitaine | 3 | NA | 008BD2 | FFFFFF | 1064 |
| 6-0065 | 1 | 65 | Rennes (Villejean-Université) \<\> Pacé \<\> Parthenay-de-Bretagne (Parthenay Fontaine) | Métropolitaine | 3 | NA | BA65A5 | FFFFFF | 1065 |
| 6-0067 | 1 | 67 | Brécé (Anjou) \<\> Cesson-Sévigné \<\> Rennes (République) | Métropolitaine | 3 | NA | E4003A | FFFFFF | 1067 |
| 6-0068 | 1 | 68 | Gévezé (Cheval Blanc) \<\> Rennes (Villejean-Université) | Métropolitaine | 3 | NA | 004F9E | FFFFFF | 1068 |
| 6-0070 | 1 | 70 | Saint-Sulpice-la-Forêt (Cropy) \<\> Betton \<\> Rennes (Les Gayeulles) | Métropolitaine | 3 | NA | EF859D | 1A171B | 1070 |
| 6-0071 | 1 | 71 | Chevaigné (Pommiers) \<\> Betton \<\> Rennes (Les Gayeulles) | Métropolitaine | 3 | NA | A96F23 | FFFFFF | 1071 |
| 6-0072 | 1 | 72 | Rennes (Henri Fréville) \<\> Chartres-de-Bretagne \<\> Pont-Péan (Bois Esnault) | Métropolitaine | 3 | NA | 004F9E | FFFFFF | 1072 |
| 6-0073 | 1 | 73 | Rennes (La Poterie) \<\> Vern-sur-Seiche \<\> Saint-Armel \<\> Corps-Nuds (Corps-Nuds Gare) | Métropolitaine | 3 | NA | 00893E | FFFFFF | 1073 |
| 6-0074 | 1 | 74 | Rennes (Henri Fréville) \<\> Orgères \<\> Bourgbarré (Centre de Loisirs) | Métropolitaine | 3 | NA | F39200 | 1A171B | 1074 |
| 6-0075 | 1 | 75 | Nouvoitou (Parc des Sports) \<\> Vern-sur-Seiche \<\> Rennes (La Poterie) | Métropolitaine | 3 | NA | F39200 | 201D21 | 1075 |
| 6-0076 | 1 | 76 | Rennes (Lycée Basch) \<\> Vezin-le-Coquet \<\> Le Rheu \<\> Mordelles (Mordelles Pâtis) | Métropolitaine | 3 | NA | 61C3D9 | 1A171B | 1076 |
| 6-0077 | 1 | 77 | Rennes (Villejean-Université) \<\> Pacé (Pâtis Roussel) | Métropolitaine | 3 | NA | F39200 | 1A171B | 1077 |
| 6-0078 | 1 | 78 | Cesson-Sévigné (Cesson-Viasilva) \<\> Betton (La Haute Plesse) \<\> Saint-Grégoire \<\> Rennes (Villejean-Université) | Métropolitaine | 3 | NA | E4003A | FFFFFF | 1078 |
| 6-0079 | 1 | 79 | Rennes (Henri Fréville) \<\> Pont-Péan \<\> Laillé (Gingouillère) | Métropolitaine | 3 | NA | 61C3D9 | 26171B | 1079 |
| 6-0080 | 1 | 80 | Rennes (Henri Fréville) \<\> Laillé (Gingouillère) | Métropolitaine | 3 | NA | BA65A5 | FFFFFF | 1080 |
| 6-0081 | 1 | 81 | Rennes (Villejean-Université) \<\> Clayes \<\> Romillé (Romillé Collège) | Métropolitaine | 3 | NA | 008BD2 | FFFFFF | 1081 |
| 6-0082 | 1 | 82 | Rennes (Villejean-Université) \<\> Romillé \<\> Langan \<\> La Chapelle-Chaussée \<\> Bécherel \<\> Miniac-sous-Bécherel (Miniac Eglise) | Métropolitaine | 3 | NA | E4003A | FFFFFF | 1082 |
| 6-0083 | 1 | 83 | Thorigné-Fouillard (ZA Bellevue) \<\> Cesson-Sévigné \<\> Rennes (Les Gayeulles) | Métropolitaine | 3 | NA | 004F9E | FFFFFF | 1083 |
| 6-0091 | 1 | 91 | Noyal-Châtillon-sur-Seiche (Petite Saudrais) \<\> Chartres-de-Bretagne \<\> Bruz (Cicé Blossac/Pont-Réan) | Intercommunale | 3 | NA | AECC52 | 1A171B | 1091 |
| 6-0510 | 1 | 510 | Saint-Jacques-de-la-Lande (Saint-Jacques - Gaîté) -\> Bruz (Pont-Réan) | Métropolitaine | 3 | NA | 1A95AB | FFFFFF | 1510 |

``` r
knitr::kable(routes %>%
  filter(
    route_desc %in% c("Urbaine", "Métropolitaine", "Intercommunale", "Inter-quartiers"),
    !route_id %in% routes__select$route_id
  ) %>%
  select(route_id, route_short_name, route_long_name, route_desc),
  caption = "Routes exclues après sélection finale"
  )
```

| route_id | route_short_name | route_long_name | route_desc |
|:---|:---|:---|:---|
| 6-0090 | 90 | Bruz (Lavoisier) \<\> Bruz (DGA-MI) | Intercommunale |

Routes exclues après sélection finale

Le filtre sur les créneaux et le seuil minimal de passages a écarté une
ligne de l’analyse.

------------------------------------------------------------------------

## Agrégation et résumé

Dans le but de proposer une lecture cartographique (cf
[Méthodologie](#methodologie)), il s’agit de regrouper les arrêts d’un
même secteur selon un identifiant commun. Le champ `parent_station`
n’étant pas renseigné, le `stop_name` est utilisé. Deux arrêts pouvant
porter le même nom mais être situés à deux endroits très éloignés, son
utilisation fait d’abord l’objet d’une vérification de la distance
maximale entre deux arrêts `stop_id` portant le même nom `stop_name`.

### Vérification de la distance maximale entre mêmes `stop_name`

``` r
# Conversion df vers sf
stops__sf <- stops %>%
  distinct(stop_id, stop_name, stop_lon, stop_lat) %>%
  mutate(stop_name = str_squish(stop_name)) %>%
  filter(!is.na(stop_lon) & !is.na(stop_lat)) %>% 
  st_as_sf(coords = c("stop_lon", "stop_lat"), crs = 4326) %>%
  st_transform(2154) # projection métrique (Lambert 93)

# Calcul distance max entre deux points portant le même nom
stops__sf_verif_homonymes <- stops__sf %>%
  group_by(stop_name) %>%
  filter(n() > 1) %>%
  summarise(
    nb_stop_ids = n(),
    dist_max_m = round(max(as.numeric(st_distance(geometry))), 1),
    .groups = "drop"
  ) %>%
  st_drop_geometry() %>%
  arrange(desc(dist_max_m))

# Affichage des stops avec une distance supérieure à 300 mètres
knitr::kable(
  stops__sf_verif_homonymes %>%
  filter(dist_max_m > 300)
)
```

| stop_name         | nb_stop_ids | dist_max_m |
|:------------------|------------:|-----------:|
| Parc Expo         |           3 |      423.1 |
| Pâtis du Moulinet |           4 |      341.4 |
| Croix aux Potiers |           4 |      337.6 |
| Lycée Bréquigny   |           3 |      309.7 |
| George Sand       |           2 |      301.9 |

Les écarts entre identifiants d’un même nom d’arrêt restent dans des
distances raisonnables au regard des lieux concernés (423 mètres
maximum, pour un parc expo) et sont considérés comme cohérents avec un
même arrêt.

### Agrégation par nom d’arrêt `stop_name`

L’agrégation produit un indicateur principal, l’intervalle moyen entre
passages d’une même desserte à l’arrêt physique (`stop_name`). Chaque
desserte pèse autant quel que soit son nombre de passages.

L’agrégation étant effectuée par arrêt, les intervalles moyens sont
théoriques puisqu’ils ne correspondent pas à l’intervalle chronologique
réel entre deux bus quelconques si plusieurs lignes passent en
alternance sur un même point d’arrêt. L’agrégation produit ici un résumé
des intervalles propres à chaque ligne-sens-arrêt regroupés par nom
d’arrêt.

``` r
# Intervalle moyen par créneau x ligne x sens x arrêt théorique (stop_id)
dessertes_intervalles <- stop_times__select %>%
  group_by(creneau, route_id, route_short_name, direction_id, stop_id, nb_passages) %>%
  summarise(
    intervalle_moy_sec = mean(intervalle_sec, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  left_join(
    stops %>% select(stop_id, stop_name),
    by = "stop_id"
  )


# Moyenne des intervalles moyens des dessertes rattachées à l'arrêt (stop_name)
stops_intervalles <- dessertes_intervalles %>%
  mutate(stop_name = str_squish(stop_name)) %>% 
  group_by(stop_name) %>%
  summarise(
    nb_lignes = n_distinct(route_id),
    nb_dessertes_creneaux = n(),
    intervalle_moy_min = round(mean(intervalle_moy_sec, na.rm = TRUE) / 60, 1),
    .groups = "drop"
  )
```

### Résumé des intervalles du périmètre

Le bilan porte sur les intervalles bruts à l’échelle de tout le
périmètre.

``` r
bilan_dessertes <- stop_times__select %>%
  filter(!is.na(intervalle_min)) %>%
  summarise(
    nb_lignes      = n_distinct(route_id),
    nb_routes_dir  = n_distinct(paste(route_id, direction_id, sep = "_")),
    nb_arrets      = n_distinct(stop_id),
    nb_intervalles = n(),
    min_min        = round(min(intervalle_min), 1),
    med_min        = round(median(intervalle_min), 1),
    moy_min        = round(mean(intervalle_min), 1),
    max_min        = round(max(intervalle_min), 1)
  )


knitr::kable(bilan_dessertes, caption = "Bilan des intervalles sur l'ensemble des dessertes retenues")
```

| nb_lignes | nb_routes_dir | nb_arrets | nb_intervalles | min_min | med_min | moy_min | max_min |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 41 | 81 | 1179 | 27607 | 2 | 17 | 19.2 | 111 |

Bilan des intervalles sur l’ensemble des dessertes retenues

Intervalle moyen par arrêt physique à l’échelle de tout le périmètre.

``` r
cat("Moyenne des intervalles de `stops_intervalles` : ", round(mean(stops_intervalles$intervalle_moy_min), 1), " minutes.")
```

    ## Moyenne des intervalles de `stops_intervalles` :  21.9  minutes.

------------------------------------------------------------------------

## Préparation et export des couches géographiques

### Point moyen des `stop_id` de chaque `stop_name`, avec colonne indiquant si c’est un arrêt cible

``` r
stops__sf_stop_names <- stops__sf %>%
  filter(!is.na(stop_name)) %>%
  group_by(stop_name) %>%
  summarise(
    nb_stop_ids_total = n_distinct(stop_id),
    geometry = st_combine(geometry) %>% st_centroid(),
    .groups = "drop"
  ) %>%
  left_join(
    stops_intervalles, 
    by = "stop_name"
    ) %>%
  mutate(
    arret_cible = !is.na(nb_dessertes_creneaux)
  )
```

### Tracés des lignes cibles

``` r
routes_id__cibles <- stop_times__select %>%
  filter(!is.na(intervalle_min)) %>%
  distinct(route_id, route_short_name, route_desc)

shapes__cibles <- trips %>%
  semi_join(routes_id__cibles, by = "route_id") %>%
  filter(
    !is.na(shape_id),
    shape_id != "") %>%
  distinct(
    route_id, 
    shape_id
    ) %>%
  left_join(routes_id__cibles, by = "route_id")

shapes__cibles_sf <- shapes %>%
  semi_join(shapes__cibles, by = "shape_id") %>%
  filter(!is.na(shape_pt_lon), !is.na(shape_pt_lat)) %>%
  arrange(shape_id, shape_pt_sequence) %>%
  st_as_sf(coords = c("shape_pt_lon", "shape_pt_lat"), crs = 4326) %>%
  st_transform(2154) %>%
  group_by(shape_id) %>%
  filter(n() >= 2) %>%
  summarise(do_union = FALSE) %>%
  st_cast("MULTILINESTRING") %>%
  ungroup() %>%
  left_join(shapes__cibles, by = "shape_id")
```

### Export en gpkg

``` r
fichier_gpkg <- "res/star_intervalles_2154.gpkg"

dir.create(dirname(fichier_gpkg), showWarnings = FALSE, recursive = TRUE)

st_write(
  stops__sf_stop_names,
  dsn = fichier_gpkg,
  layer = "stops_agreges",
  delete_dsn = TRUE,
  quiet = TRUE
)

st_write(
  shapes__cibles_sf,
  dsn = fichier_gpkg,
  layer = "shapes_cibles",
  append = TRUE,
  quiet = TRUE
)
```

## Limites et perspectives

Cette analyse repose sur l’offre théorique issue des fichiers GTFS du
réseau STAR pour une journée type. Elle comporte plusieurs limites :

- **Offre programmée vs exploitation réelle** : les intervalles mesurés
  reflètent l’horaire planifié, sans intégrer les aléas de circulation,
  le trafic en heure de pointe, les éventuelles perturbations, ni de
  pondération au regard des enquêtes de fréquentation

- **Lecture intra-ligne plutôt que chronologique inter-lignes** :
  l’agrégation par `stop_name` résume des intervalles calculés à
  l’intérieur de chaque couple ligne, sens et point d’arrêt. Elle ne
  restitue donc pas l’intervalle chronologique réel entre deux bus de
  lignes différentes passant successivement à un même pôle, ni la prise
  en compte des correspondances. Les créneaux du matin et du soir sont
  regroupés à l’arrêt, une ligne présente aux deux comptant deux fois

- **Paramétrage** : le choix des créneaux, du seuil minimal de voyages
  en circulation ou du regroupement par `stop_name` oriente directement
  le périmètre retenu et les indicateurs produits. Les dessertes à
  faible fréquence reposent ainsi sur peu d’intervalles : le dernier
  passage de chaque créneau n’en porte pas, ce qui ramène un seuil de 3
  passages à 2 intervalles le matin (4 passages à 3 le soir).

Les couches géographiques exportées (`stops_agreges` et `shapes_cibles`
en projection Lambert 93, `EPSG:2154`) seront utilisées pour être
cartographiées dans QGIS.

## Documentation

- Référence de General Transit Feed Specification, gtfs.org
  <https://gtfs.org/fr/documentation/schedule/reference/>

- Les déplacements en périphérie du Cœur de métropole rennais, Audiar,
  février 2021\
  <https://www.audiar.org/wp-content/uploads/2024/01/emd_deplacements-peripherie-coeur-de-metropole-rennais_web.pdf>

- Enquête « Fréquence + » 2023, Les pratiques de déplacement des
  habitants depuis 2018, Cerema et Audiar, août 2025
  <https://www.cerema.fr/sites/default/files/inline-files/enquete-frequence-2023_web.pdf>

- Enquête Ménages-Déplacements (EMD) en Ille-et-Vilaine 2018, Audiar,
  Rennes Métropole et Cerema, février 2019
  <https://bretagne-environnement.fr/sites/default/files/imports/synthese_emd-2018_web.pdf>

- Les enquêtes mobilités certifiées Cerema (EMC2) : Principes
  méthodologiques, Cerema, 2024
  <https://doc.cerema.fr/Default/doc/SYRACUSE/600977>

- Waiting time and headway modelling for urban transit systems
  (Transport Reviews, 2020)
  <https://www.tandfonline.com/doi/full/10.1080/01441647.2020.1806942>

- Télétravail : moins d’un salarié sur deux présent au bureau en
  moyenne, Deskare, octobre 2025
  <https://www.deskare.io/blog/teletravail-moins-dun-salarie-sur-deux-present-au-bureau-en-moyenne-et-moins-dun-sur-trois-le-vendredi>

- Calendrier des vacances scolaires 2025-2026 en France métropolitaine,
  Franceinfo, mis à jour en novembre 2026
  <https://www.franceinfo.fr/societe/education/scolarite/calendrier-des-vacances-scolaires/calendrier-2025-2026-en-france-metropolitaine.html>
