
#' Prepare a tibble of environmental layers from settings
#'
#' 'Seasons' functionality removed 2025-09-05. If seasons are needed, left join
#' the result of `prepare_env()` to the result of `make_seasons()``$seasons`.
#'
#' @param set_list list. usually from yaml::read_yaml("settings/setup.yaml")
#' @param base_dir Character. Passed to `base_dir` argument of
#' `envFunc::name_env_out()`
#' @param create_short_desc Logical. Create a short description to use as a
#' unique 'name'. Requires columns 'name' and 'func'.
#' @param max_date_only Logical. Filter
#' rows duplicated by `layer` and `func` to the latest `start_date`.
#' @param exclude_list Named list used to exclude rasters, specifying the column
#' name and levels (used as regex) to exclude (filter) within that column.
#' @param include_static Logical. Include cube elements with no temporal
#' component?
#' @param ... Passed to `envRaster::name_env_tif()`
#'
#' @return tibble of raster paths and meta data parsed into columns
#' @export
#'
#' @examples
prepare_env <- function(set_list
                        , base_dir = if(Sys.info()["sysname"] == "Windows") "I:" else fs::path("/mnt/envcube", "")
                        , create_short_desc = TRUE
                        , max_date_only = TRUE
                        , exclude_list = NULL
                        , include_static = TRUE
                        , ...
                        ) {

  dirs <- envFunc::name_env_out(set_list
                                  , base_dir = base_dir
                                  , all_files = FALSE
                                  ) |>
    dplyr::pull(path)

  if(include_static) {

    static_set_list <- set_list

    static_set_list$grain[grepl("time|temporal", names(static_set_list$grain))] <- "static"

    dirs <- dirs |>
      c(envFunc::name_env_out(static_set_list
                              , base_dir = base_dir
                              , all_files = FALSE
                              ) |>
        dplyr::pull(path)
        )

  }

  result <- dirs |>
    envRaster::name_env_tif(parse = TRUE
                            , ...
                            ) |>
    dplyr::left_join(envRaster::ras_layers |>
                       dplyr::distinct(layer, description)
                     )

  if(!is.null(exclude_list)) {

    filter_func <- function(df, named_list) {

      filter_col <- names(named_list)

      df  |>
        dplyr::filter(! grepl(paste0(named_list, collapse = "|")
                              , !!rlang::ensym(filter_col)
                              )
                      )

    }

    for(i in 1:length(exclude_list)) {

      result <- filter_func(result
                            , exclude_list[i]
                            )

    }

  }

  result <- result |>
    dplyr::mutate(filter_date = lubridate::as_date(start_date))

  if(max_date_only) {

    result <- result |>
      dplyr::group_by(source, collection, layer, func) |>
      dplyr::filter(filter_date == max(filter_date) | start_date == "static") |>
      dplyr::ungroup()

  }

  if(create_short_desc) {

    result <- result |>
      dplyr::mutate(desc = purrr::map2_chr(layer, func
                                           , \(x, y) paste0(x
                                                            , if(x != y & y != "index") paste0(" ", y)
                                                            )
                                           )
                    )

  }

  return(result)

}






