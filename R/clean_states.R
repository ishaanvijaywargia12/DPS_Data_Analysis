# State/UT name standardisation. Canonical list = the 36 states/UTs of India
# as published in UDISE+ 2020-21 onwards (28 states + 8 UTs, after the 2020
# merger of Dadra & Nagar Haveli with Daman & Diu and the 2019 creation of
# Ladakh). "India" (national total) is kept as its own label.

suppressPackageStartupMessages({ library(dplyr); library(stringr) })

DNHDD <- "Dadra and Nagar Haveli and Daman and Diu"

# Region grouping (analyst-chosen standard six-zone grouping, used for ANOVA).
STATE_REGIONS <- tibble::tribble(
  ~state, ~region, ~type,
  "Jammu and Kashmir", "North", "UT", "Ladakh", "North", "UT",
  "Himachal Pradesh", "North", "State", "Punjab", "North", "State",
  "Haryana", "North", "State", "Delhi", "North", "UT",
  "Chandigarh", "North", "UT", "Uttarakhand", "North", "State",
  "Uttar Pradesh", "Central", "State", "Madhya Pradesh", "Central", "State",
  "Chhattisgarh", "Central", "State",
  "Rajasthan", "West", "State", "Gujarat", "West", "State",
  "Maharashtra", "West", "State", "Goa", "West", "State",
  DNHDD, "West", "UT",
  "Andhra Pradesh", "South", "State", "Telangana", "South", "State",
  "Karnataka", "South", "State", "Kerala", "South", "State",
  "Tamil Nadu", "South", "State", "Puducherry", "South", "UT",
  "Lakshadweep", "South", "UT", "Andaman and Nicobar Islands", "South", "UT",
  "Bihar", "East", "State", "Jharkhand", "East", "State",
  "Odisha", "East", "State", "West Bengal", "East", "State",
  "Sikkim", "North-East", "State", "Assam", "North-East", "State",
  "Arunachal Pradesh", "North-East", "State", "Nagaland", "North-East", "State",
  "Manipur", "North-East", "State", "Mizoram", "North-East", "State",
  "Tripura", "North-East", "State", "Meghalaya", "North-East", "State"
)

# Key used for matching: lower-case letters only, "&" read as "and".
state_key <- function(x) {
  x |> str_replace_all("&", " and ") |> str_to_lower() |>
    str_replace_all("[^a-z]", "")
}

# alias (any spelling seen in UDISE+ files or the DPS site) -> canonical name
alias <- function(canonical, ...) {
  keys <- state_key(c(...))
  setNames(rep(canonical, length(keys)), keys)
}
STATE_ALIASES <- c(
  setNames(STATE_REGIONS$state, state_key(STATE_REGIONS$state)),
  alias(DNHDD, "Daman and Diu and Dadra and Nagar Haveli", "Dadra & Nagar Haveli and Daman & Diu"),
  alias("Jammu and Kashmir", "Jammu & Kashmir", "J&K", "Jammu Kashmir"),
  alias("Odisha", "Orissa", "ODISHA"),
  alias("Maharashtra", "Maharastra", "MAHARASHTRA"),
  alias("Rajasthan", "Rajastahn"),
  alias("Uttarakhand", "Uttrakhand", "Uttaranchal"),
  alias("Delhi", "NCT of Delhi", "New Delhi"),
  alias("Andaman and Nicobar Islands", "A & N Islands"),
  alias("India", "India"),
  # 2019-20 reports the two merged UTs separately; combined in harmonise_2019_20()
  alias("Dadra and Nagar Haveli", "Dadra and Nagar Haveli"),
  alias("Daman and Diu", "Daman and Diu")
)
STATE_ALIASES <- STATE_ALIASES[!duplicated(names(STATE_ALIASES))]

#' Standardise state names. Returns NA for names that are not a known state/UT.
standardize_state <- function(x) unname(STATE_ALIASES[state_key(x)])

#' Log of raw names that could not be mapped (kept for the cleaning report).
unmapped_states <- function(x) sort(unique(x[is.na(standardize_state(x)) & !is.na(x) & nzchar(x)]))
