library(shiny)
library(DT)
library(plotly)
library(ggplot2)
library(dplyr)
library(tidyr)
library(readr)
library(shinythemes)
library(shinyWidgets)
library(shinydashboard)
library(shinyjs)

# Loading the CSV data into initialData and ensuring it is having a unique 'ID' column for tracking rows.
initialData <- read.csv("Dataset/final_merged_dataset.csv", stringsAsFactors = FALSE)
if(!"ID" %in% names(initialData)) {
  initialData$ID <- seq_len(nrow(initialData))  # Assigning an ID if not present
}

ui <- fluidPage(
  theme = shinytheme("flatly"),
  useShinyjs(),
  
  tags$head(
    tags$style(HTML("
      .dashboard-header {
        background-color: #2c3e50;
        color: white;
        padding: 15px;
        margin-bottom: 20px;
        border-radius: 5px;
      }
      .info-box {
        padding: 15px;
        margin-bottom: 15px;
        border-radius: 5px;
        background-color: #ecf0f1;
      }
      .filter-panel {
        background-color: #f8f9fa;
        padding: 15px;
        border-radius: 5px;
        margin-bottom: 15px;
      }
      .action-button {
        margin-top: 10px;
      }
      .nav-tabs > li > a {
        font-weight: bold;
      }
      .dataTables_wrapper {
        font-size: 14px;
      }
    "))
  ),
  
  # Creating a header row with the title on the left and aligned buttons on the right.
  div(class = "dashboard-header",
      fluidRow(
        column(8, h2("School Performance Analytics Dashboard")),
        column(4,
               div(
                 style = "text-align: right;",
                 downloadButton("downloadData", "Download Data", style = "display: inline-block; margin-right: 10px;"),
                 actionButton("helpBtn", "Help", class = "btn-info action-button", style = "display: inline-block;")
               )
        )
      )
  ),
  
  tabsetPanel(
    id = "mainTabs",
    
    # Defining Data Explorer tab.
    tabPanel("Data Explorer",
             fluidRow(
               column(3,
                      div(class = "filter-panel",
                          h4("Filters"),
                          uiOutput("dynamicFilters"),
                          hr(),
                          textInput("searchText", "Search:", ""),
                          br(),
                          actionButton("applyFilters", "Apply Filters", class = "btn-primary"),
                          actionButton("resetFilters", "Reset", class = "btn-secondary", style = "margin-left: 10px;")
                      )
               ),
               column(6,
                      div(class = "info-box", uiOutput("dataStats")),
                      DTOutput("dataTable")
               ),
               column(3,
                      uiOutput("selectedActions")
               )
             )
    ),
    
    # Defining Data Management tab.
    tabPanel("Data Management",
             tabsetPanel(
               id = "crudTabs",
               
               tabPanel("Add Record",
                        sidebarLayout(
                          sidebarPanel(
                            div(class = "filter-panel",
                                h4("Add New Record"),
                                uiOutput("addRecordInputs"),
                                actionButton("addBtn", "Add Record", class = "btn-success action-button"),
                                actionButton("clearAddForm", "Clear Form", class = "btn-secondary action-button")
                            )
                          ),
                          mainPanel(
                            div(class = "info-box",
                                h4("Add Record Status"),
                                verbatimTextOutput("addStatus"),
                                conditionalPanel(
                                  condition = "output.addStatus",
                                  DTOutput("previewNewRecord")
                                )
                            )
                          )
                        )
               ),
               
               tabPanel("Update Record",
                        sidebarLayout(
                          sidebarPanel(
                            div(class = "filter-panel",
                                h4("Update Record"),
                                uiOutput("updateRecordInputs"),
                                actionButton("updateBtn", "Update Record", class = "btn-warning action-button")
                            )
                          ),
                          mainPanel(
                            div(class = "info-box",
                                h4("Update Record Status"),
                                verbatimTextOutput("updateStatus")
                            )
                          )
                        )
               ),
               
               tabPanel("Delete Record",
                        sidebarLayout(
                          sidebarPanel(
                            div(class = "filter-panel",
                                h4("Delete Record"),
                                selectInput("deleteRow", "Select Record ID to Delete", choices = NULL),
                                actionButton("deleteBtn", "Delete Record", class = "btn-danger action-button")
                            )
                          ),
                          mainPanel(
                            div(class = "info-box",
                                h4("Delete Record Status"),
                                verbatimTextOutput("deleteStatus")
                            )
                          )
                        )
               ),
               
               tabPanel("Bulk Upload",
                        sidebarLayout(
                          sidebarPanel(
                            div(class = "filter-panel",
                                h4("Upload CSV File"),
                                fileInput("fileUpload", "Choose CSV File",
                                          accept = c("text/csv", "text/comma-separated-values,text/plain", ".csv")),
                                checkboxInput("headerCheckbox", "First Row is Header", TRUE),
                                actionButton("uploadBtn", "Upload Data", class = "btn-primary action-button")
                            )
                          ),
                          mainPanel(
                            div(class = "info-box",
                                h4("Upload Status"),
                                verbatimTextOutput("uploadStatus"),
                                conditionalPanel(
                                  condition = "output.uploadPreview",
                                  h4("Preview"),
                                  DTOutput("uploadPreview")
                                )
                            )
                          )
                        )
               )
             )
    ),
    
    # Defining Dashboard & Visualization tab.
    tabPanel("Dashboard",
             fluidRow(
               column(3, valueBoxOutput("avgPerformanceBox", width = 12)),
               column(3, valueBoxOutput("schoolCountBox", width = 12)),
               column(3, valueBoxOutput("topCategoryBox", width = 12)),
               column(3, valueBoxOutput("performanceRangeBox", width = 12))
             ),
             fluidRow(
               column(12,
                      div(class = "info-box",
                          h4("Performance Trend by Education Level"),
                          selectInput("trendMetric", "Trend Metric", 
                                      choices = c("primary_1_to_5", "upper_primary_6_to_8", "secondary_9_10", "higher_secondary_11_12"),
                                      selected = "primary_1_to_5"),
                          plotlyOutput("trendPlot", height = "300px")
                      )
               )
             ),
             hr(),
             fluidRow(
               column(4,
                      selectInput("selectedGraph", "Select Graph to View", 
                                  choices = c("Scatter Plot", "Histogram", "Box Plot", "Violin Plot", "Bar Chart", "Grouped Bar Chart"),
                                  selected = "Scatter Plot")
               )
             ),
             fluidRow(
               column(12,
                      div(class = "info-box",
                          uiOutput("graphTitle"),
                          plotlyOutput("selectedGraphPlot", height = "400px")
                      )
               )
             )
    ),
    
    # Defining Help tab.
    tabPanel("Help",
             fluidRow(
               column(12,
                      div(class = "info-box",
                          h3("User Guide"),
                          p("This dashboard is being created to analyze school performance data with the following features:"),
                          tags$ul(
                            tags$li(strong("Data Explorer:"), "Filtering and selecting records is being enabled."),
                            tags$li(strong("Data Management:"), "Adding, updating, and deleting records is being enabled manually (bulk upload is also available)."),
                            tags$li(strong("Dashboard:"), "Key performance metrics are being displayed along with pre-defined graph visualizations.")
                          ),
                          h4("How the dashboard is being used:"),
                          p("1. In the Data Explorer tab, filters are being applied to narrow down records."),
                          p("2. A row is being selected to trigger the 'Selected Record Actions' panel on the right."),
                          p("   • Clicking 'Update Selected' switches to the Update Record sub-tab with preloaded values, or"),
                          p("   • Clicking 'Delete Selected' removes the record immediately."),
                          p("3. Alternatively, the Data Management tab is being used to manually add, update, or delete records."),
                          p("4. In the Dashboard tab, performance summaries and trend plots are being viewed with additional details on hover.")
                      )
               )
             )
    )
  )
)

server <- function(input, output, session) {
  
  # Storing the data reactively so that changes are persisting.
  df <- reactiveVal(initialData)
  
  # Defining a reactiveVal to store the ID of the selected row.
  selectedID <- reactiveVal(NULL)
  
  # Converting columns to numeric for plotting.
  df_proc <- reactive({
    d <- df()
    cols_to_convert <- c("primary_1_to_5", "upper_primary_6_to_8", "secondary_9_10", "higher_secondary_11_12", "Overall_Performance_Score")
    for(col in cols_to_convert){
      if(col %in% names(d)){
        d[[col]] <- as.numeric(d[[col]])
      }
    }
    d
  })
  
  # Showing a help modal on button click.
  observeEvent(input$helpBtn, {
    showModal(modalDialog(
      title = "Dashboard Help",
      p("This dashboard is being created to explore school performance data. The tabs are being used to manage and visualize the data."),
      tags$ul(
        tags$li(strong("Data Explorer:"), "Filtering and selecting records is being enabled."),
        tags$li(strong("Data Management:"), "Adding, updating, and deleting records is being enabled."),
        tags$li(strong("Dashboard:"), "Key metrics and trend plots are being displayed.")
      ),
      easyClose = TRUE,
      footer = modalButton("Close")
    ))
  })
  
  # -------------------- Implementing Data Explorer Logic --------------------
  
  output$dynamicFilters <- renderUI({
    d <- df_proc()
    filterControls <- list()
    
    categoricalCols <- names(d)[sapply(d, function(x) is.character(x) || is.factor(x))]
    categoricalCols <- categoricalCols[sapply(categoricalCols, function(col) length(unique(d[[col]])) <= 20)]
    for(col in categoricalCols) {
      uniqueVals <- sort(unique(d[[col]]))
      if(length(uniqueVals) > 0) {
        filterControls[[length(filterControls) + 1]] <- pickerInput(
          inputId = paste0("filter_", col),
          label = paste("Filter by", col),
          choices = c("All", uniqueVals),
          selected = "All",
          options = list(`actions-box` = TRUE, `live-search` = TRUE),
          multiple = TRUE
        )
      }
    }
    
    numericCols <- names(d)[sapply(d, is.numeric)]
    for(col in numericCols) {
      minVal <- min(d[[col]], na.rm = TRUE)
      maxVal <- max(d[[col]], na.rm = TRUE)
      if(!is.infinite(minVal) && !is.infinite(maxVal) && maxVal > minVal) {
        filterControls[[length(filterControls) + 1]] <- sliderInput(
          inputId = paste0("filter_range_", col),
          label = paste("Range of", col),
          min = minVal,
          max = maxVal,
          value = c(minVal, maxVal),
          step = (maxVal - minVal) / 100
        )
      }
    }
    
    filterControls
  })
  
  # Filtering the data based on the user's choices.
  filtered_data <- reactive({
    d <- df_proc()
    
    categoricalCols <- names(d)[sapply(d, function(x) is.character(x) || is.factor(x))]
    categoricalCols <- categoricalCols[sapply(categoricalCols, function(col) length(unique(d[[col]])) <= 20)]
    for(col in categoricalCols) {
      filter_input <- input[[paste0("filter_", col)]]
      if(!is.null(filter_input) && !("All" %in% filter_input) && length(filter_input) > 0) {
        d <- d %>% filter(.data[[col]] %in% filter_input)
      }
    }
    
    numericCols <- names(d)[sapply(d, is.numeric)]
    for(col in numericCols) {
      range_input <- input[[paste0("filter_range_", col)]]
      if(!is.null(range_input)) {
        d <- d %>% filter(.data[[col]] >= range_input[1] & .data[[col]] <= range_input[2])
      }
    }
    
    if(!is.null(input$searchText) && input$searchText != "") {
      search_pattern <- tolower(input$searchText)
      d <- d %>% filter(
        Reduce(`|`, lapply(names(d), function(col) {
          if(is.character(d[[col]]) || is.factor(d[[col]])) {
            return(grepl(search_pattern, tolower(d[[col]]), fixed = TRUE))
          } else {
            return(grepl(search_pattern, as.character(d[[col]]), fixed = TRUE))
          }
        }))
      )
    }
    d
  })
  
  observeEvent(input$resetFilters, {
    categoricalCols <- names(df_proc())[sapply(df_proc(), function(x) is.character(x) || is.factor(x))]
    categoricalCols <- categoricalCols[sapply(categoricalCols, function(col) length(unique(df_proc()[[col]])) <= 20)]
    for(col in categoricalCols) {
      updatePickerInput(session, paste0("filter_", col), selected = "All")
    }
    numericCols <- names(df_proc())[sapply(df_proc(), is.numeric)]
    for(col in numericCols) {
      minVal <- min(df_proc()[[col]], na.rm = TRUE)
      maxVal <- max(df_proc()[[col]], na.rm = TRUE)
      updateSliderInput(session, paste0("filter_range_", col), value = c(minVal, maxVal))
    }
    updateTextInput(session, "searchText", value = "")
  })
  
  # Tracking the user's row selection in the filtered table and finding the unique ID in the original data.
  observeEvent(input$dataTable_rows_selected, {
    rowIndex <- input$dataTable_rows_selected
    if(length(rowIndex) == 1) {
      fData <- filtered_data()
      selectedID(fData$ID[rowIndex])
    } else {
      selectedID(NULL)
    }
  })
  
  # Displaying the table with single selection.
  output$dataTable <- renderDT({
    # Removing isolate() so that changes in filtered_data() update the table automatically.
    datatable(
      filtered_data(),
      options = list(
        pageLength = 10,
        searching = TRUE,
        scrollX = TRUE,
        dom = 'Bfrtip',
        buttons = c('copy', 'csv', 'excel', 'pdf', 'print')
      ),
      extensions = 'Buttons',
      selection = 'single'
    )
  })
  
  # Showing a summary of the filtered data.
  output$dataStats <- renderUI({
    d <- filtered_data()
    total_records <- nrow(d)
    if("Performance_Category" %in% names(d)) {
      category_counts <- table(d$Performance_Category)
      avg_score <- mean(d$Overall_Performance_Score, na.rm = TRUE)
      fluidRow(
        column(4, h4("Total Records:"), p(total_records)),
        column(4, h4("Avg Overall Score:"), p(round(avg_score,2))),
        column(4, h4("Categories:"), p(paste(names(category_counts), category_counts, collapse = " | ")))
      )
    } else {
      fluidRow(column(12, h4("Total Records:"), p(total_records)))
    }
  })
  
  # Allowing the user to download the filtered data.
  output$downloadData <- downloadHandler(
    filename = function() { paste("school_performance_data_", Sys.Date(), ".csv", sep = "") },
    content = function(file) { write.csv(filtered_data(), file, row.names = FALSE) }
  )
  
  # Rendering the “Selected Record Actions” only if a valid row is selected.
  output$selectedActions <- renderUI({
    if(!is.null(selectedID())) {
      div(class = "info-box",
          h4("Selected Record Actions"),
          actionButton("updateNow", "Update Selected", class = "btn-warning", style = "margin-right: 10px;"),
          actionButton("deleteNow", "Delete Selected", class = "btn-danger")
      )
    } else {
      NULL
    }
  })
  
  # Handling the “Update Selected” button by switching tabs.
  observeEvent(input$updateNow, {
    req(selectedID())
    updateTabsetPanel(session, "mainTabs", selected = "Data Management")
    updateTabsetPanel(session, "crudTabs", selected = "Update Record")
  })
  
  # Handling the “Delete Selected” button by removing that row from df().
  observeEvent(input$deleteNow, {
    req(selectedID())
    allRows <- df()
    rowIndex <- which(allRows$ID == selectedID())
    if(length(rowIndex) == 1) {
      newData <- allRows[-rowIndex, ]
      df(newData)
      showNotification("Record is being deleted successfully!", type = "message")
    }
  })
  
  # -------------------- Implementing Data Management (CRUD) Logic --------------------
  
  # Creating the UI for adding a new record.
  output$addRecordInputs <- renderUI({
    cols <- names(df())
    lapply(cols, function(col) {
      textInput(inputId = paste0("new_", col), label = col, value = "")
    })
  })
  
  observeEvent(input$clearAddForm, {
    cols <- names(df())
    for(col in cols) {
      updateTextInput(session, paste0("new_", col), value = "")
    }
  })
  
  observeEvent(input$addBtn, {
    # Converting each input into the appropriate type based on the existing data.
    newRecord <- lapply(names(df()), function(col) {
      val <- input[[paste0("new_", col)]]
      if(is.numeric(df()[[col]])) {
        as.numeric(val)
      } else {
        val
      }
    })
    names(newRecord) <- names(df())
    newRecordDF <- as.data.frame(newRecord, stringsAsFactors = FALSE)
    # Assigning a new ID if the ID field is empty or not provided.
    if(is.null(input$new_ID) || input$new_ID == "") {
      newRecordDF$ID <- if(nrow(df()) > 0) { max(as.numeric(df()$ID), na.rm = TRUE) + 1 } else { 1 }
    }
    df(rbind(df(), newRecordDF))
    output$addStatus <- renderText("Record is being added successfully!")
    output$previewNewRecord <- renderDT({ datatable(newRecordDF, options = list(dom = 't')) })
  })
  
  # For updating, finding the row in the original data by ID, then replacing it.
  output$updateRecordInputs <- renderUI({
    req(selectedID())
    rowIndex <- which(df()$ID == selectedID())
    if(length(rowIndex) == 1) {
      currentValues <- df()[rowIndex, ]
      cols <- names(df())
      lapply(cols, function(col) {
        textInput(inputId = paste0("update_", col), label = col, value = as.character(currentValues[[col]]))
      })
    }
  })
  
  observeEvent(input$updateBtn, {
    req(selectedID())
    rowIndex <- which(df()$ID == selectedID())
    if(length(rowIndex) == 1) {
      updatedRecord <- lapply(names(df()), function(col) {
        val <- input[[paste0("update_", col)]]
        if(is.numeric(df()[[col]])) {
          as.numeric(val)
        } else {
          val
        }
      })
      names(updatedRecord) <- names(df())
      updatedRecordDF <- as.data.frame(updatedRecord, stringsAsFactors = FALSE)
      newData <- df()
      newData[rowIndex, ] <- updatedRecordDF
      df(newData)
      output$updateStatus <- renderText("Record is being updated successfully!")
    } else {
      output$updateStatus <- renderText("No record is being found for update!")
    }
  })
  
  # Using the “Delete Record” sub-tab as a backup that deletes by record ID.
  observeEvent(input$deleteBtn, {
    req(input$deleteRow)
    selectedIDForDelete <- as.numeric(input$deleteRow)
    currentData <- df()
    idx <- which(currentData$ID == selectedIDForDelete)
    if(length(idx) == 1){
      newData <- currentData[-idx, ]
      df(newData)
      output$deleteStatus <- renderText("Record is being deleted successfully!")
    } else {
      output$deleteStatus <- renderText("No record is being found for deletion!")
    }
  })
  
  # Keeping the “Delete Record” sub-tab's row selection up to date using record IDs.
  observe({
    currentIDs <- as.character(df()$ID)
    if(length(currentIDs) > 0){
      updateSelectInput(session, "deleteRow", choices = currentIDs, selected = currentIDs[1])
    }
  })
  
  # Handling bulk upload (appending new data with no ID conflicts).
  observeEvent(input$uploadBtn, {
    req(input$fileUpload)
    tryCatch({
      newData <- read.csv(input$fileUpload$datapath, header = input$headerCheckbox, stringsAsFactors = FALSE)
      # Adding an ID if missing.
      if(!"ID" %in% names(newData)) {
        newData$ID <- seq(max(as.numeric(df()$ID), na.rm = TRUE)+1, by=1, length.out=nrow(newData))
      }
      # Checking column structure.
      if(all(names(df()) %in% names(newData))) {
        output$uploadPreview <- renderDT({ datatable(head(newData, 5), options = list(dom = 't')) })
        df(rbind(df(), newData))
        output$uploadStatus <- renderText(paste("Upload successful! Added", nrow(newData), "records."))
      } else {
        output$uploadStatus <- renderText("Error: Column names in uploaded file don't match existing data structure.")
      }
    }, error = function(e) { output$uploadStatus <- renderText(paste("Error during upload:", e$message)) })
  })
  
  # -------------------- Implementing Dashboard & Visualization Logic --------------------
  
  output$avgPerformanceBox <- renderValueBox({
    d <- df_proc()
    avg <- round(mean(d$Overall_Performance_Score, na.rm = TRUE), 2)
    valueBox(value = avg, subtitle = "Avg Overall Score", icon = icon("chart-line"), color = "aqua")
  })
  
  output$schoolCountBox <- renderValueBox({
    d <- df_proc()
    count <- nrow(d)
    valueBox(value = count, subtitle = "Total Schools", icon = icon("school"), color = "yellow")
  })
  
  output$topCategoryBox <- renderValueBox({
    d <- df_proc()
    if("Performance_Category" %in% names(d)) {
      topCat <- names(which.max(table(d$Performance_Category)))
    } else {
      topCat <- "N/A"
    }
    valueBox(value = topCat, subtitle = "Top Category", icon = icon("trophy"), color = "green")
  })
  
  output$performanceRangeBox <- renderValueBox({
    d <- df_proc()
    rangeScore <- paste(round(min(d$Overall_Performance_Score, na.rm = TRUE), 2),
                        "-", round(max(d$Overall_Performance_Score, na.rm = TRUE), 2))
    valueBox(value = rangeScore, subtitle = "Score Range", icon = icon("sliders-h"), color = "red")
  })
  
  output$trendPlot <- renderPlotly({
    req(input$trendMetric)
    d <- df_proc()
    p <- ggplot(d, aes_string(x = input$trendMetric, y = "Overall_Performance_Score")) +
      geom_point(color = "purple", size = 3, alpha = 0.7) +
      geom_smooth(method = "lm", se = TRUE, color = "orange") +
      labs(title = paste("Trend:", input$trendMetric, "vs Overall Score"),
           x = input$trendMetric, y = "Overall Score") +
      theme_minimal()
    ggplotly(p)
  })
  
  output$graphTitle <- renderUI({
    h4(paste("Selected Graph:", input$selectedGraph))
  })
  
  output$selectedGraphPlot <- renderPlotly({
    req(input$selectedGraph)
    d <- df_proc()
    p <- switch(input$selectedGraph,
                "Scatter Plot" = {
                  ggplot(d, aes(x = primary_1_to_5, y = Overall_Performance_Score, color = Performance_Category)) +
                    geom_point(size = 3, alpha = 0.7) +
                    labs(title = "Scatter: Primary (1-5) vs Overall Score", x = "Primary (1-5)", y = "Overall Score") +
                    theme_minimal()
                },
                "Histogram" = {
                  ggplot(d, aes(x = Overall_Performance_Score)) +
                    geom_histogram(fill = "blue", color = "white", bins = 20) +
                    labs(title = "Histogram of Overall Performance Score", x = "Overall Score", y = "Count") +
                    theme_minimal()
                },
                "Box Plot" = {
                  d_long <- d %>%
                    select(primary_1_to_5, upper_primary_6_to_8, secondary_9_10, higher_secondary_11_12, Overall_Performance_Score) %>%
                    pivot_longer(everything(), names_to = "Metric", values_to = "Value")
                  ggplot(d_long, aes(x = Metric, y = Value)) +
                    geom_boxplot(fill = "lightblue", outlier.color = "red") +
                    labs(title = "Box Plot of Performance Metrics", x = "Metric", y = "Value") +
                    theme_minimal() +
                    theme(axis.text.x = element_text(angle = 45, hjust = 1))
                },
                "Violin Plot" = {
                  d_long <- d %>%
                    select(Performance_Category, primary_1_to_5, upper_primary_6_to_8, secondary_9_10, higher_secondary_11_12) %>%
                    pivot_longer(cols = -Performance_Category, names_to = "Indicator", values_to = "Value")
                  ggplot(d_long, aes(x = Performance_Category, y = Value, fill = Performance_Category)) +
                    geom_violin(trim = FALSE, alpha = 0.6) +
                    labs(title = "Violin Plot of Metrics by Category", x = "Category", y = "Value") +
                    theme_minimal() +
                    theme(axis.text.x = element_text(angle = 45, hjust = 1))
                },
                "Bar Chart" = {
                  ggplot(d, aes(x = Performance_Category)) +
                    geom_bar(fill = "darkgreen", color = "black") +
                    labs(title = "Bar Chart: Count by Performance Category", x = "Category", y = "Count") +
                    theme_minimal()
                },
                "Grouped Bar Chart" = {
                  if(!"State" %in% names(d)){
                    if("Location" %in% names(d)){
                      d$State <- d$Location
                    } else {
                      d$State <- "Unknown"
                    }
                  }
                  state_summary <- d %>%
                    group_by(State) %>%
                    summarize(
                      primary_1_to_5 = mean(primary_1_to_5, na.rm = TRUE),
                      upper_primary_6_to_8 = mean(upper_primary_6_to_8, na.rm = TRUE),
                      secondary_9_10 = mean(secondary_9_10, na.rm = TRUE)
                    )
                  d_long <- state_summary %>%
                    pivot_longer(cols = c(primary_1_to_5, upper_primary_6_to_8, secondary_9_10),
                                 names_to = "Segment", values_to = "Value")
                  ggplot(d_long, aes(x = State, y = Value, fill = Segment)) +
                    geom_col(position = "dodge") +
                    labs(title = "Grouped Bar: Avg Performance by State", x = "State", y = "Avg Value") +
                    theme_minimal() +
                    theme(axis.text.x = element_text(angle = 45, hjust = 1))
                }
    )
    ggplotly(p)
  })
}

shinyApp(ui = ui, server = server)