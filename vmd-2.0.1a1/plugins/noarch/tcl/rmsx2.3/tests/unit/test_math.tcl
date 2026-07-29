################################################################################
# Unit Tests: ::RMSDTK::Math
################################################################################

::TestHarness::suite "Math Utilities"

# --- calculate_mean ---

::TestHarness::run_test "calculate_mean: empty list returns 0" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Math::calculate_mean {}]
}

::TestHarness::run_test "calculate_mean: single value" {
    ::TestHarness::assert_near 42.0 [::RMSDTK::Math::calculate_mean {42.0}] 1e-10
}

::TestHarness::run_test "calculate_mean: known values" {
    ::TestHarness::assert_near 3.0 [::RMSDTK::Math::calculate_mean {1 2 3 4 5}] 1e-10
}

::TestHarness::run_test "calculate_mean: negative values" {
    ::TestHarness::assert_near 0.0 [::RMSDTK::Math::calculate_mean {-2 -1 0 1 2}] 1e-10
}

::TestHarness::run_test "calculate_mean: floats" {
    ::TestHarness::assert_near 2.5 [::RMSDTK::Math::calculate_mean {1.5 2.0 2.5 3.0 3.5}] 1e-10
}

# --- calculate_median ---

::TestHarness::run_test "calculate_median: empty list returns 0" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Math::calculate_median {}]
}

::TestHarness::run_test "calculate_median: single value" {
    ::TestHarness::assert_near 7.0 [::RMSDTK::Math::calculate_median {7.0}] 1e-10
}

::TestHarness::run_test "calculate_median: odd length" {
    ::TestHarness::assert_near 2.0 [::RMSDTK::Math::calculate_median {3 1 2}] 1e-10
}

::TestHarness::run_test "calculate_median: even length averages middle two" {
    ::TestHarness::assert_near 2.5 [::RMSDTK::Math::calculate_median {1 2 3 4}] 1e-10
}

::TestHarness::run_test "calculate_median: already sorted" {
    ::TestHarness::assert_near 3.0 [::RMSDTK::Math::calculate_median {1 2 3 4 5}] 1e-10
}

::TestHarness::run_test "calculate_median: reverse sorted" {
    ::TestHarness::assert_near 3.0 [::RMSDTK::Math::calculate_median {5 4 3 2 1}] 1e-10
}

::TestHarness::run_test "calculate_median: two elements" {
    ::TestHarness::assert_near 1.5 [::RMSDTK::Math::calculate_median {1 2}] 1e-10
}

# --- calculate_stddev ---

::TestHarness::run_test "calculate_stddev: single value returns 0" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Math::calculate_stddev {5.0}]
}

::TestHarness::run_test "calculate_stddev: uniform values" {
    ::TestHarness::assert_near 0.0 [::RMSDTK::Math::calculate_stddev {5 5 5 5}] 1e-10
}

::TestHarness::run_test "calculate_stddev: known values" {
    # Population stddev of {2, 4, 4, 4, 5, 5, 7, 9} = 2.0
    ::TestHarness::assert_near 2.0 [::RMSDTK::Math::calculate_stddev {2 4 4 4 5 5 7 9}] 1e-10
}

::TestHarness::run_test "calculate_stddev: empty returns 0" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Math::calculate_stddev {}]
}

# --- calculate_correlation ---

::TestHarness::run_test "calculate_correlation: perfect positive" {
    ::TestHarness::assert_near 1.0 [::RMSDTK::Math::calculate_correlation {1 2 3} {1 2 3}] 1e-10
}

::TestHarness::run_test "calculate_correlation: perfect negative" {
    ::TestHarness::assert_near -1.0 [::RMSDTK::Math::calculate_correlation {1 2 3} {3 2 1}] 1e-10
}

::TestHarness::run_test "calculate_correlation: length mismatch returns 0" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Math::calculate_correlation {1 2 3} {1 2}]
}

::TestHarness::run_test "calculate_correlation: constant series returns 0" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Math::calculate_correlation {5 5 5} {1 2 3}]
}

::TestHarness::run_test "calculate_correlation: scaled values" {
    # r({1,2,3}, {10,20,30}) = 1.0
    ::TestHarness::assert_near 1.0 [::RMSDTK::Math::calculate_correlation {1 2 3} {10 20 30}] 1e-10
}

# --- find_min_max ---

::TestHarness::run_test "find_min_max: normal values" {
    lassign [::RMSDTK::Math::find_min_max {3 1 4 1 5 9 2 6}] min max
    ::TestHarness::assert_near 1.0 $min 1e-10
    ::TestHarness::assert_near 9.0 $max 1e-10
}

::TestHarness::run_test "find_min_max: empty list" {
    lassign [::RMSDTK::Math::find_min_max {}] min max
    ::TestHarness::assert_equal 0 $min
    ::TestHarness::assert_equal 0 $max
}

::TestHarness::run_test "find_min_max: single value" {
    lassign [::RMSDTK::Math::find_min_max {42}] min max
    ::TestHarness::assert_near 42.0 $min 1e-10
    ::TestHarness::assert_near 42.0 $max 1e-10
}

::TestHarness::run_test "find_min_max: negative values" {
    lassign [::RMSDTK::Math::find_min_max {-5 -2 -8 -1}] min max
    ::TestHarness::assert_near -8.0 $min 1e-10
    ::TestHarness::assert_near -1.0 $max 1e-10
}

# --- find_min / find_max ---

::TestHarness::run_test "find_min: normal" {
    ::TestHarness::assert_near 1.0 [::RMSDTK::Math::find_min {3 1 4 1 5}] 1e-10
}

::TestHarness::run_test "find_max: normal" {
    ::TestHarness::assert_near 5.0 [::RMSDTK::Math::find_max {3 1 4 1 5}] 1e-10
}

::TestHarness::run_test "find_min: empty returns 0" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Math::find_min {}]
}

::TestHarness::run_test "find_max: empty returns 0" {
    ::TestHarness::assert_equal 0 [::RMSDTK::Math::find_max {}]
}

# --- range ---

::TestHarness::run_test "range: normal" {
    ::TestHarness::assert_equal {0 3 6 9} [::RMSDTK::Math::range 0 10 3]
}

::TestHarness::run_test "range: step 1" {
    ::TestHarness::assert_equal {0 1 2 3 4} [::RMSDTK::Math::range 0 4 1]
}

::TestHarness::run_test "range: single element" {
    ::TestHarness::assert_equal {5} [::RMSDTK::Math::range 5 5 1]
}

::TestHarness::run_test "range: start equals end with large step" {
    ::TestHarness::assert_equal {0} [::RMSDTK::Math::range 0 0 10]
}
