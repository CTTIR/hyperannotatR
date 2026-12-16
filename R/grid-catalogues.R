# Label catalogues for rating grids: standard code lists a layer's labels can
# be taken from, so raters name regions with a classification instead of free
# text.

.grid_catalogues <- list(
  icd10_burn_regions = list(
    title = "ICD-10 burn and corrosion by body region (T20-T25)",
    codes = c("T20", "T21", "T22", "T23", "T24", "T25"),
    en = c("head and neck", "trunk", "shoulder and upper limb, except wrist and hand",
           "wrist and hand", "hip and lower limb, except ankle and foot", "ankle and foot"),
    de = c("Kopf und Hals", "Rumpf", "Schulter und Arm, ausgenommen Handgelenk und Hand",
           "Handgelenk und Hand", "H\u00fcfte und Bein, ausgenommen Kn\u00f6chelregion und Fu\u00df",
           "Kn\u00f6chelregion und Fu\u00df")
  ),
  ao_ota_regions = list(
    title = "AO/OTA fracture classification: bones and regions (1-9)",
    codes = as.character(1:9),
    en = c("humerus", "radius and ulna", "femur", "tibia and fibula", "spine", "pelvis",
           "hand", "foot", "craniomaxillofacial"),
    de = c("Humerus", "Radius und Ulna", "Femur", "Tibia und Fibula", "Wirbels\u00e4ule",
           "Becken", "Hand", "Fu\u00df", "Kraniomaxillofazial")
  )
)

#' Label catalogues for rating grids
#'
#' Standard code lists to use as the labels of a grid layer, for example to
#' name the body region of the object of interest:
#'
#' * `"icd10_burn_regions"`: the ICD-10 categories for burns and corrosions
#'   by body region, T20 (head and neck) to T25 (ankle and foot).
#' * `"ao_ota_regions"`: the bones and regions 1 to 9 of the AO/OTA fracture
#'   and dislocation classification (humerus to craniomaxillofacial).
#'
#' @param name The catalogue; omit to list the available catalogues.
#' @param lang Language of the descriptions: `"en"` or `"de"`.
#' @return Labels of the form `"<code> <description>"`; without `name`, a named
#'   character vector of catalogue titles.
#' @family grids
#' @export
#' @examples
#' at_grid_catalogue()
#' at_grid_catalogue("icd10_burn_regions")
#' at_grid_layer("Object of interest", at_grid_catalogue("icd10_burn_regions"),
#'               kind = "object")
at_grid_catalogue <- function(name = NULL, lang = c("en", "de")) {
  lang <- rlang::arg_match(lang)
  if (is.null(name)) return(vapply(.grid_catalogues, `[[`, "", "title"))
  .check_string(name)
  cat <- .grid_catalogues[[name]]
  if (is.null(cat)) {
    .check_abort("Unknown catalogue {.val {name}}; see {.fn at_grid_catalogue}.",
                 call = rlang::current_env())
  }
  paste(cat$codes, cat[[lang]])
}
