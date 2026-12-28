# The ROI id shown beside the action travels with the canvas entry/revision.
# A later selection alone is display state and cannot retarget this decision.
.proposal_review_server <- function(input, output, session, rv) {
  selected <- function() {
    id <- rv$selection
    if (!.is_string(id) || !nzchar(id) || is.null(rv$project) ||
        !isTRUE(rv$display_ready) || isTRUE(rv$read_only)) return(NULL)
    display <- .app_display_project(rv)
    hit <- .find_roi(display, id)
    if (!is.null(hit) && .proposal_eligible(hit$roi, display$layers[[hit$layer]])) hit
  }

  output$proposal_review <- shiny::renderUI({
    hit <- selected()
    if (is.null(hit)) {
      if (!.is_string(rv$selection)) return(NULL)
      r <- .find_roi(rv$project, rv$selection)$roi
      if (!.roi_is_proposal(r$source, r$attributes)) return(NULL)
      return(shiny::helpText(
        if (!is.null(r$attributes[["observation"]])) {
          "Review registered observations in R with at_review_observation()."
        } else if (identical(r$attributes[["review_status"]], "rejected")) {
          "This proposal was rejected and remains in the project."
        } else {
          "Review requires a visible, unlocked proposal and an editable image."
        }
      ))
    }
    ns <- session$ns
    fields <- list(roi_id = ns("proposal_id"))
    shiny::tagList(
      shiny::p("Model proposal ", shiny::strong(hit$roi$id),
               " (", hit$layer, " / ", hit$roi$label, ")"),
      shiny::tags$input(type = "hidden", id = ns("proposal_id"), value = hit$roi$id),
      .at_action(ns("confirm_proposal"), "Confirm proposal", fields = fields),
      .at_action(ns("reject_proposal"), "Reject proposal", fields = fields)
    )
  })

  decide <- function(value, decision) {
    event <- .state_event(rv, value, fields = "roi_id")
    hit <- selected()
    if (is.null(event) || is.null(hit) ||
        !identical(event$payload$roi_id, hit$roi$id)) return()
    # A decision must not replace another tab's newer work.
    if (!is.null(rv$store)) {
      store <- .app_live_store(rv)
      current <- store$session$projects[[rv$cursor]]
      if (is.null(store) || (!is.null(current) &&
          !identical(current$layers, rv$project$layers))) {
        .app_notify("The project changed. Reload before reviewing.", type = "warning")
        return()
      }
    }
    .state_mutate(rv, function(p) .review_proposal(p, hit$roi$id, decision),
                  event, action = "review_proposal")
  }
  shiny::observeEvent(input$confirm_proposal, decide(input$confirm_proposal, "reviewed"))
  shiny::observeEvent(input$reject_proposal, decide(input$reject_proposal, "rejected"))
}
