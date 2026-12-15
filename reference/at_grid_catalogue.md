# Label catalogues for rating grids

Standard code lists to use as the labels of a grid layer, for example to
name the body region of the object of interest:

## Usage

``` r
at_grid_catalogue(name = NULL, lang = c("en", "de"))
```

## Arguments

- name:

  The catalogue; omit to list the available catalogues.

- lang:

  Language of the descriptions: `"en"` or `"de"`.

## Value

Labels of the form `"<code> <description>"`; without `name`, a named
character vector of catalogue titles.

## Details

- `"icd10_burn_regions"`: the ICD-10 categories for burns and corrosions
  by body region, T20 (head and neck) to T25 (ankle and foot).

- `"ao_ota_regions"`: the bones and regions 1 to 9 of the AO/OTA
  fracture and dislocation classification (humerus to
  craniomaxillofacial).

## See also

Other grids:
[`at_feedback()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md),
[`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md),
[`at_grid_burn()`](https://cttir.github.io/hyperannotatR/reference/at_grid_burn.md),
[`at_grid_context_item()`](https://cttir.github.io/hyperannotatR/reference/at_grid_context_item.md),
[`at_grid_dir_save()`](https://cttir.github.io/hyperannotatR/reference/at_grid_dir_save.md),
[`at_grid_feedback_default()`](https://cttir.github.io/hyperannotatR/reference/at_grid_feedback_default.md),
[`at_grid_import()`](https://cttir.github.io/hyperannotatR/reference/at_grid_import.md),
[`at_grid_layer()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layer.md),
[`at_grid_layers()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layers.md),
[`at_grid_question()`](https://cttir.github.io/hyperannotatR/reference/at_grid_question.md),
[`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md),
[`at_grid_table()`](https://cttir.github.io/hyperannotatR/reference/at_grid_table.md),
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
at_grid_catalogue()
#>                                        icd10_burn_regions 
#>      "ICD-10 burn and corrosion by body region (T20-T25)" 
#>                                            ao_ota_regions 
#> "AO/OTA fracture classification: bones and regions (1-9)" 
at_grid_catalogue("icd10_burn_regions")
#> [1] "T20 head and neck"                                 
#> [2] "T21 trunk"                                         
#> [3] "T22 shoulder and upper limb, except wrist and hand"
#> [4] "T23 wrist and hand"                                
#> [5] "T24 hip and lower limb, except ankle and foot"     
#> [6] "T25 ankle and foot"                                
at_grid_layer("Object of interest", at_grid_catalogue("icd10_burn_regions"),
              kind = "object")
#> $name
#> [1] "Object of interest"
#> 
#> $kind
#> [1] "object"
#> 
#> $labels
#> [1] "T20 head and neck"                                 
#> [2] "T21 trunk"                                         
#> [3] "T22 shoulder and upper limb, except wrist and hand"
#> [4] "T23 wrist and hand"                                
#> [5] "T24 hip and lower limb, except ankle and foot"     
#> [6] "T25 ankle and foot"                                
#> 
#> $colours
#>                                  T20 head and neck 
#>                                          "#0096C7" 
#>                                          T21 trunk 
#>                                          "#E63980" 
#> T22 shoulder and upper limb, except wrist and hand 
#>                                          "#7B2CBF" 
#>                                 T23 wrist and hand 
#>                                          "#F77F00" 
#>      T24 hip and lower limb, except ankle and foot 
#>                                          "#2A9D8F" 
#>                                 T25 ankle and foot 
#>                                          "#D62828" 
#> 
#> $within
#> NULL
#> 
#> attr(,"class")
#> [1] "annot_grid_layer"
```
