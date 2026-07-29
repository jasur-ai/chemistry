################################################################################
# Unit Tests: ::RMSDTK::Config
################################################################################

::TestHarness::suite "Config"

# --- Default values ---

::TestHarness::run_test "get: windowStep default is 50" {
    # Reset to defaults first
    ::RMSDTK::Config::reset
    ::TestHarness::assert_equal 50 [::RMSDTK::Config::get windowStep]
}

::TestHarness::run_test "get: selectionText default is protein" {
    ::RMSDTK::Config::reset
    ::TestHarness::assert_equal "protein" [::RMSDTK::Config::get selectionText]
}

::TestHarness::run_test "get: alignBeforeCalculation default is 1" {
    ::RMSDTK::Config::reset
    ::TestHarness::assert_equal 1 [::RMSDTK::Config::get alignBeforeCalculation]
}

::TestHarness::run_test "get: trajectoryStart default is 0" {
    ::RMSDTK::Config::reset
    ::TestHarness::assert_equal 0 [::RMSDTK::Config::get trajectoryStart]
}

::TestHarness::run_test "get: trajectoryEnd default is -1" {
    ::RMSDTK::Config::reset
    ::TestHarness::assert_equal -1 [::RMSDTK::Config::get trajectoryEnd]
}

::TestHarness::run_test "get: trajectoryStep default is 1" {
    ::RMSDTK::Config::reset
    ::TestHarness::assert_equal 1 [::RMSDTK::Config::get trajectoryStep]
}

::TestHarness::run_test "get: csvDecimalPlaces default" {
    ::RMSDTK::Config::reset
    set val [::RMSDTK::Config::get csvDecimalPlaces]
    ::TestHarness::assert_true {$val > 0} "csvDecimalPlaces should be positive"
}

# --- setval + get roundtrip ---

::TestHarness::run_test "setval + get: windowStep roundtrip" {
    ::RMSDTK::Config::setval windowStep 100
    ::TestHarness::assert_equal 100 [::RMSDTK::Config::get windowStep]
    # Restore
    ::RMSDTK::Config::setval windowStep 50
}

::TestHarness::run_test "setval + get: selectionText roundtrip" {
    ::RMSDTK::Config::setval selectionText "backbone"
    ::TestHarness::assert_equal "backbone" [::RMSDTK::Config::get selectionText]
    ::RMSDTK::Config::setval selectionText "protein"
}

::TestHarness::run_test "setval + get: numeric value" {
    ::RMSDTK::Config::setval trajectoryStart 10
    ::TestHarness::assert_equal 10 [::RMSDTK::Config::get trajectoryStart]
    ::RMSDTK::Config::setval trajectoryStart 0
}

# --- reset ---

::TestHarness::run_test "reset: restores defaults after changes" {
    ::RMSDTK::Config::setval windowStep 200
    ::RMSDTK::Config::setval selectionText "backbone and name CA"
    ::RMSDTK::Config::reset
    ::TestHarness::assert_equal 50 [::RMSDTK::Config::get windowStep]
    ::TestHarness::assert_equal "protein" [::RMSDTK::Config::get selectionText]
}

# --- get_config_fingerprint ---

::TestHarness::run_test "get_config_fingerprint: stable with no changes" {
    ::RMSDTK::Config::reset
    set fp1 [::RMSDTK::Config::get_config_fingerprint rmsd]
    set fp2 [::RMSDTK::Config::get_config_fingerprint rmsd]
    ::TestHarness::assert_equal $fp1 $fp2
}

::TestHarness::run_test "get_config_fingerprint: changes when config changes" {
    ::RMSDTK::Config::reset
    set fp1 [::RMSDTK::Config::get_config_fingerprint wrmsd]
    ::RMSDTK::Config::setval windowStep 999
    set fp2 [::RMSDTK::Config::get_config_fingerprint wrmsd]
    ::TestHarness::assert_true {$fp1 ne $fp2} "Fingerprint should change after config change"
    ::RMSDTK::Config::reset
}

::TestHarness::run_test "get_config_fingerprint: same after reset to same values" {
    ::RMSDTK::Config::reset
    set fp1 [::RMSDTK::Config::get_config_fingerprint rmsd]
    ::RMSDTK::Config::setval windowStep 123
    ::RMSDTK::Config::reset
    set fp2 [::RMSDTK::Config::get_config_fingerprint rmsd]
    ::TestHarness::assert_equal $fp1 $fp2
}

# Ensure defaults are restored for other tests
::RMSDTK::Config::reset
