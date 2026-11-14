# Load required libraries
library(httr)
library(jsonlite)
library(rvest)
library(dplyr)
library(readr)
library(stringr)
library(janitor) 
library(purrr)

### PART 1: SCRAPE UDise DATA FROM GITHUB USING THE GITHUB API
# We select one unique file per categoy to avoid redundant data extraction.

# 1. Define the GitHub API URL for the UDise CSV files directory.
api_url <- "https://api.github.com/repos/gsidhu/udise-csv-data/contents/UDISE%202021-22/csv_files"

# 2. Get file information via the API.
response <- GET(api_url)
stop_for_status(response)
files_info <- fromJSON(content(response, as = "text"))

# 3. Filter for CSV files.
csv_files <- files_info %>% filter(grepl("\\.csv$", name))
raw_links <- csv_files$download_url
print(raw_links)  # Inspect the raw file URLs

# 4. Function to read and clean a single UDise CSV file.
read_udise_file <- function(url, skip_rows = 1) {
  tryCatch({
    df <- read_csv(url, skip = skip_rows, col_types = cols(), show_col_types = FALSE)
    df <- df %>% clean_names()
    # Assume the first column contains the state/UT name.
    if (ncol(df) >= 1) {
      df <- df %>% mutate(india_state_ut = str_to_title(.[[1]]) %>% str_trim())
    } else {
      df <- tibble(india_state_ut = NA_character_)
    }
    return(df)
  }, error = function(e) {
    message("Error reading file: ", url, "\n", e$message)
    return(NULL)
  })
}

# 5. Read all UDise files from GitHub into a list.
udise_list <- map(raw_links, read_udise_file)
udise_list <- compact(udise_list)  # Remove any NULLs

# 6. Classify each UDise file by examining its filename.
file_names <- tolower(basename(raw_links))
categories <- sapply(file_names, function(fname) {
  if (grepl("computer", fname)) {
    "computers"
  } else if (grepl("learning", fname)) {
    "learning"
  } else if (grepl("population", fname)) {
    "population"
  } else {
    "schools"
  }
})

# Add a 'category' column to each UDise data frame.
udise_list <- imap(udise_list, function(df, idx) {
  df %>% mutate(category = categories[idx])
})

# 7. Remove columns that are mostly NA (adjust threshold as needed).
clean_udise_df <- function(df, na_thresh = 0.8) {
  df %>% select_if(~ mean(is.na(.)) < na_thresh)
}
udise_list <- map(udise_list, clean_udise_df)

# 8. Select one unique (best) file per category (based on max non-NA cells).
get_non_na_count <- function(df) { sum(!is.na(as.matrix(df))) }
udise_by_cat <- split(udise_list, categories)
choose_best <- function(df_list) {
  df_list[[ which.max(sapply(df_list, get_non_na_count)) ]]
}

udise_schools    <- choose_best(udise_by_cat[["schools"]])
udise_computers  <- choose_best(udise_by_cat[["computers"]])
udise_learning   <- choose_best(udise_by_cat[["learning"]])
udise_population <- choose_best(udise_by_cat[["population"]])

# 9. Merge the selected UDise datasets together by "india_state_ut".
udise_all <- list(udise_schools, udise_computers, udise_learning, udise_population) %>%
  compact() %>%
  reduce(full_join, by = "india_state_ut")

### PART 2: SCRAPE DPS BRANCH DATA FROM PAGES 1 TO 10
# The DPS branch pages are assumed to follow a URL pattern like:
# "https://dpsfamily.org/school-in-india1.html", "school-in-india2.html", ... up to page 10.

base_url <- "https://dpsfamily.org/school-in-india"
dps_pages <- list()

for(page_num in 1:10) {
  page_url <- paste0(base_url, page_num, ".html")
  res <- GET(page_url)
  if (res$status_code != 200) {
    message("Page not found or error at: ", page_url)
    next
  }
  page_html <- read_html(page_url)
  # Check for DPS rows using the known CSS selector.
  rows <- page_html %>% html_nodes("tr.tabebggreen.txt2")
  if (length(rows) == 0) {
    message("No DPS data found on: ", page_url)
    next
  }
  dps_pages[[as.character(page_num)]] <- page_html
  message("Scraped page: ", page_url)
}

# Function to extract DPS data from one page.
extract_dps <- function(page_html) {
  rows <- page_html %>% html_nodes("tr.tabebggreen.txt2")
  map_df(rows, function(row) {
    tds <- row %>% html_nodes("td")
    data.frame(
      School_ID   = if (length(tds) >= 2) tds[2] %>% html_text(trim = TRUE) else NA,
      School_Name = if (length(tds) >= 3) tds[3] %>% html_text(trim = TRUE) else NA,
      State       = if (length(tds) >= 4) tds[4] %>% html_text(trim = TRUE) else NA,
      Website     = if (length(tds) >= 5) {
        tds[5] %>% html_node("a") %>% html_attr("href") %>% { ifelse(is.na(.), NA, str_trim(.)) }
      } else NA,
      stringsAsFactors = FALSE
    )
  })
}

# Apply the extraction function to all pages and combine the results.
dps_data_list <- lapply(dps_pages, extract_dps)
# Combine the extracted DPS data from all pages
dps_data <- bind_rows(dps_data_list)

# Remove rows where School_ID is not numeric (e.g., the "Pages >>" rows)
dps_data <- dps_data %>% 
  filter(grepl("^[0-9]+$", School_ID))

### PART 3: MERGE DPS DATA WITH UDise DATA
# Merge based on the standardized State names.
final_data <- dps_data %>% 
  left_join(udise_all, by = c("State" = "india_state_ut"))

### PART 4: FINAL CLEAN-UP & MISSING VALUE IMPUTATION
# Remove the .x / .y suffixes and drop duplicate columns (keeping only the first occurrence).
new_names <- sub("\\.x$|\\.y$", "", names(final_data))
dups <- duplicated(new_names)
final_data <- final_data[, !dups]
names(final_data) <- new_names[!dups]

# Optionally, select only the relevant columns.
# Here we keep DPS identifiers and a few UDise indicators.
final_data <- final_data %>%
  select(School_ID, School_Name, State, Website,
         primary_1_to_5, upper_primary_6_to_8, secondary_9_10, higher_secondary_11_12)

# Ensure the UDise indicator columns are numeric.
final_data <- final_data %>%
  mutate(across(c(primary_1_to_5, upper_primary_6_to_8, secondary_9_10, higher_secondary_11_12),
                ~ as.numeric(.)))

# Impute missing numeric values with the column median.
final_data <- final_data %>% 
  mutate(across(where(is.numeric), ~ replace(., is.na(.), median(., na.rm = TRUE))))

# ----------------------------------------------------------------------------
# Enriching the Data with Overall Performance Metrics
#
# Compute an overall performance score as the average of the four indicators.
# Then assign a performance category based on the score:
#   - Excellent: Score >= 70
#   - Good: Score between 50 and 70
#   - Average: Score between 30 and 50
#   - Poor: Score < 30

final_data <- final_data %>%
  mutate(Overall_Performance_Score = rowMeans(across(c(primary_1_to_5, upper_primary_6_to_8, secondary_9_10, higher_secondary_11_12)), na.rm = TRUE),
         Performance_Category = case_when(
           Overall_Performance_Score >= 70 ~ "Excellent",
           Overall_Performance_Score >= 50 & Overall_Performance_Score < 70 ~ "Good",
           Overall_Performance_Score >= 30 & Overall_Performance_Score < 50 ~ "Average",
           TRUE ~ "Poor"
         ))

# Save the final merged and enriched dataset.
write.csv(final_data, "final_merged_dataset.csv", row.names = FALSE)
print(head(final_data, 10))

# ----------------------------------------------------------------------------
# Detecting Outliers with Boxplots
#
# We will create boxplots for each performance indicator and the overall score
# to visualize any outliers (e.g., schools with values like 3 or 4).

library(tidyr)
library(ggplot2)

# Create a long format data for the numeric performance metrics.
# Create a long format data for the numeric performance metrics.
numeric_data <- final_data %>%
  select(primary_1_to_5, upper_primary_6_to_8, secondary_9_10, higher_secondary_11_12, Overall_Performance_Score) %>%
  pivot_longer(everything(), names_to = "Metric", values_to = "Value")

# Generate a faceted boxplot for all metrics with a lower outlier detection threshold (coef = 1).
ggplot(numeric_data, aes(x = Metric, y = Value)) +
  geom_boxplot(fill = "lightblue", outlier.color = "red", outlier.shape = 16, coef = 1) +
  labs(title = "Boxplots of Performance Metrics",
       x = "Metric",
       y = "Value") +
  theme_minimal() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))


ggplot(final_data, aes(x = Overall_Performance_Score)) +
  geom_histogram(fill = "blue", color = "white", bins = 20) +
  labs(title = "Distribution of Overall Performance Score",
       x = "Overall Performance Score",
       y = "Count") +
  theme_minimal()

# Plot 2: Bar Plot of Count of Schools by Performance Category
ggplot(final_data, aes(x = Performance_Category)) +
  geom_bar(fill = "darkgreen", color = "black") +
  labs(title = "Count of Schools by Performance Category",
       x = "Performance Category",
       y = "Number of Schools") +
  theme_minimal()

# Plot 3: Violin Plots of Performance Indicators by Performance Category
# Reshape the data for the performance indicators
violin_data <- final_data %>%
  select(Performance_Category, primary_1_to_5, upper_primary_6_to_8, secondary_9_10, higher_secondary_11_12) %>%
  pivot_longer(cols = -Performance_Category, names_to = "Indicator", values_to = "Value")

ggplot(violin_data, aes(x = Performance_Category, y = Value, fill = Performance_Category)) +
  geom_violin(trim = FALSE, alpha = 0.6) +
  facet_wrap(~ Indicator, scales = "free_y") +
  labs(title = "Violin Plots of Performance Indicators by Category",
       x = "Performance Category",
       y = "Indicator Value") +
  theme_minimal()

# Plot 4: Scatter Plot of Primary (1-5) vs. Overall Performance Score
ggplot(final_data, aes(x = primary_1_to_5, y = Overall_Performance_Score, color = Performance_Category)) +
  geom_point(size = 3, alpha = 0.7) +
  labs(title = "Primary (1-5) vs. Overall Performance Score",
       x = "Primary (1-5) Score",
       y = "Overall Performance Score") +
  theme_minimal()

# First, summarize the data to get average indicator values per state for each segment.
# (Assuming final_data contains multiple rows per state; if it's already aggregated, you can skip this step.)
state_summary <- final_data %>%
  group_by(State) %>%
  summarize(
    primary_1_to_5 = mean(primary_1_to_5, na.rm = TRUE),
    upper_primary_6_to_8 = mean(upper_primary_6_to_8, na.rm = TRUE),
    secondary_9_10 = mean(secondary_9_10, na.rm = TRUE)
  )

# Convert the data from wide to long format for plotting.
plot_data <- state_summary %>%
  pivot_longer(
    cols = c(primary_1_to_5, upper_primary_6_to_8, secondary_9_10),
    names_to = "Segment",
    values_to = "Indicator"
  )

# Create a grouped bar chart
ggplot(plot_data, aes(x = State, y = Indicator, fill = Segment)) +
  geom_col(position = "dodge") +
  labs(title = "Average Educational Performance by State and Segment",
       x = "State",
       y = "Average Indicator Value",
       fill = "Segment") +
  theme_minimal() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))

head(final_data)