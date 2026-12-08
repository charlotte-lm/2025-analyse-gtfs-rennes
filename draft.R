### Sélection finale de `stop_times`

```{r selection-stoptimes}
stop_times__select <- stop_times__prepa %>%
  semi_join(
    routes_dir__select,
    by = c("route_id", "direction_id")
  ) %>%
  mutate(
    creneau = case_when(
      arrival_time__sec >= matin_debut & arrival_time__sec < matin_fin ~ "matin_06_10",
      arrival_time__sec >= soir_debut & arrival_time__sec < soir_fin ~ "soir_16_20"
    )
  ) %>%
  filter(
    (arrival_time__sec >= matin_debut & arrival_time__sec < matin_fin) |
      (arrival_time__sec >= soir_debut & arrival_time__sec < soir_fin)
  ) %>%  
  arrange(route_id, direction_id, stop_id, arrival_time__sec)
```

**Bilan de la sélection de `stop_times`**
  
  ```{r bilan-selection-stoptimes}
verif__stoptimes <- stop_times__select %>%
  group_by(creneau) %>%
  summarise(
    nb_passages = n(),
    nb_trips = n_distinct(trip_id),
    nb_routes_dir = n_distinct(paste(route_id, direction_id, sep = "_")),
    nb_arrets = n_distinct(stop_id),
    min_sec = min(arrival_time__sec, na.rm = TRUE),
    max_sec = max(arrival_time__sec, na.rm = TRUE),
    min_hms = as_hms(min_sec),
    max_hms = as_hms(max_sec),
    .groups = "drop"
  ) %>%
  arrange(creneau)

knitr::kable(verif__stoptimes)
```


```{r calcul-stop-intervalles}
stop_times__intervalles <- stop_times__select %>%
  group_by(route_id, route_short_name, route_desc, direction_id, creneau, stop_id) %>%
  arrange(arrival_time__sec, .by_group = TRUE) %>%
  mutate(
    intervalle_sec = lead(arrival_time__sec) - arrival_time__sec,
    intervalle_min = intervalle_sec / 60
  ) %>%
  ungroup()
```