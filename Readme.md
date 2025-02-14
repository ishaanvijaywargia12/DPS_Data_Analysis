# Web Scraping and Data Analysis for UDise and DPS Data

## Dataset Description

This project collects and processes two key datasets:

1. **UDise Data:**  
   This dataset is scraped from a GitHub repository containing UDise CSV files for the 2021-22 academic year. The data includes various educational performance indicators (e.g., primary, upper primary, secondary, and higher secondary metrics) across Indian states and union territories.

2. **DPS Branch Data:**  
   This dataset is scraped from DPS branch webpages (pages 1 to 10) of the DPS Family website. It contains branch-specific details such as school IDs, school names, states, and websites.

The two datasets are merged based on standardized state names to facilitate a comprehensive analysis of educational performance across regions.

## Libraries Used

- **httr** – For handling HTTP requests.
- **jsonlite** – To parse JSON data from the GitHub API.
- **rvest** – For web scraping HTML content.
- **dplyr** – For data manipulation and cleaning.
- **readr** – To read CSV files.
- **stringr** – For string manipulation.
- **janitor** – For cleaning column names.
- **purrr** – For functional programming and list manipulation.
- **tidyr** – For data reshaping.
- **ggplot2** – For creating visualizations.

## Data Sources

- **GitHub Repository:**  
  UDise CSV files for the academic year 2021-22 are retrieved using the GitHub API.

- **DPS Website:**  
  DPS branch data is extracted from DPS Family website pages (e.g., [https://dpsfamily.org/school-in-india1.html](https://dpsfamily.org/school-in-india1.html) through [https://dpsfamily.org/school-in-india10.html](https://dpsfamily.org/school-in-india10.html)).

## Tools Used

- **R** – For data processing and analysis.
- **RStudio** – For script execution and visualization.
- **rvest & httr** – For web scraping.
- **ggplot2** – For data visualization.

## Columns in the Final Merged Dataset

- **School_ID:** Unique identifier for each DPS branch.
- **School_Name:** Name of the DPS branch.
- **State:** The state/union territory where the branch is located.
- **Website:** Website URL of the DPS branch.
- **primary_1_to_5:** Indicator for primary (classes 1–5) performance.
- **upper_primary_6_to_8:** Indicator for upper primary (classes 6–8) performance.
- **secondary_9_10:** Indicator for secondary (classes 9–10) performance.
- **higher_secondary_11_12:** Indicator for higher secondary (classes 11–12) performance.

## Data Characteristics

- **Time Period:**  
  Data represents the academic year 2021-22 (UDise) and current DPS branch details.

- **Coverage:**  
  Merged data for multiple Indian states/UTs.

- **Metrics:**  
  Educational performance indicators alongside DPS branch information.

## Data Wrangling Steps

1. **Web Scraping:**
   - Retrieved UDise data using the GitHub API.
   - Scraped DPS branch data from multiple pages using CSS selectors.

2. **Data Cleaning:**
   - Standardized column names and state names.
   - Removed columns with excessive missing values.

3. **Data Merging:**
   - Merged the two datasets based on a standardized state name.

4. **Data Transformation:**
   - Converted key educational performance columns to numeric types.
   - Imputed missing numeric values with the column medians.

5. **Output:**
   - The final merged dataset is saved as `final_merged_dataset.csv`.

## Potential Use Cases

- **Educational Performance Analysis:**  
  Compare educational performance across states using the UDise indicators.

- **School Performance Benchmarking:**  
  Evaluate DPS branch performance in relation to state-level educational metrics.

- **Policy Impact Studies:**  
  Analyze how various factors impact educational outcomes across regions.

## Challenges Faced and Resolutions

- **Web Scraping Issues:**
  - *Challenge:* Inconsistent HTML structures and connection errors.  
    *Resolution:* Refined CSS selectors using tools like SelectorGadget and implemented error handling with `tryCatch()`.

- **API Rate Limits:**
  - *Challenge:* GitHub API rate limits causing HTTP 403 errors.  
    *Resolution:* Added appropriate HTTP headers (e.g., User-Agent) and used personal access tokens when needed.

- **Data Merging:**
  - *Challenge:* Differing column structures between datasets.  
    *Resolution:* Standardized column names and data types before merging.

## Limitations and Considerations

- **Data Completeness:**  
  Some datasets (especially older or dynamically loaded data) might have missing fields.

- **Accuracy:**  
  Educational performance metrics and branch information are subject to periodic updates and revisions.

- **Coverage:**  
  The analysis focuses on DPS branches and UDise data for a single academic year, which may limit longitudinal studies.

## Notes for Researchers

- **Data Preparation:**  
  The final dataset is pre-processed and merged to support further analysis; however, researchers may need to adjust cleaning steps based on specific study requirements.

- **Future Enhancements:**  
  Incorporating additional data sources (e.g., socioeconomic indicators) could enhance the depth of analysis.

- **Usage:**  
  The dataset is ready for further visualization, statistical analysis, and predictive modeling studies related to educational performance and school performance benchmarking.