# Run all tests and print counts. Command: NOT_CRAN=true Rscript tests/run_tests.R | tee output/test_results.txt
r <- as.data.frame(testthat::test_dir("tests/testthat", reporter = "silent", stop_on_failure = FALSE))
print(aggregate(cbind(test_that_blocks = 1L, expectations = nb, failed, skipped, errors = as.integer(error)) ~ file, r, sum))
cat("TOTAL test_that blocks:", nrow(r), "| expectations:", sum(r$nb), "| failed:", sum(r$failed),
    "| skipped:", sum(r$skipped), "| errors:", sum(r$error), "\n")
quit(status = as.integer(sum(r$failed) + sum(r$error) > 0))
