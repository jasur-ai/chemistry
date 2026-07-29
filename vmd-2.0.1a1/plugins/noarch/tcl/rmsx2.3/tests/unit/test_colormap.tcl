################################################################################
# Unit Tests: ::RMSDTK::ColorMap
################################################################################

::TestHarness::suite "ColorMap"

# --- Hex format validation ---

::TestHarness::run_test "value_to_color: returns valid hex format" {
    set color [::RMSDTK::ColorMap::value_to_color 0.5]
    ::TestHarness::assert_regexp {^#[0-9a-fA-F]{6}$} $color
}

# --- Boundary values for each scheme ---

foreach scheme {rainbow viridis heat cool grayscale} {
    ::TestHarness::run_test "value_to_color $scheme: 0.0 returns valid hex" {
        set color [::RMSDTK::ColorMap::value_to_color 0.0 $scheme]
        ::TestHarness::assert_regexp {^#[0-9a-fA-F]{6}$} $color
    }

    ::TestHarness::run_test "value_to_color $scheme: 0.5 returns valid hex" {
        set color [::RMSDTK::ColorMap::value_to_color 0.5 $scheme]
        ::TestHarness::assert_regexp {^#[0-9a-fA-F]{6}$} $color
    }

    ::TestHarness::run_test "value_to_color $scheme: 1.0 returns valid hex" {
        set color [::RMSDTK::ColorMap::value_to_color 1.0 $scheme]
        ::TestHarness::assert_regexp {^#[0-9a-fA-F]{6}$} $color
    }
}

# --- Grayscale known values ---

::TestHarness::run_test "grayscale: 0.0 is black" {
    set color [::RMSDTK::ColorMap::grayscale_color 0.0]
    ::TestHarness::assert_equal "#000000" $color
}

::TestHarness::run_test "grayscale: 1.0 is white" {
    set color [::RMSDTK::ColorMap::grayscale_color 1.0]
    ::TestHarness::assert_equal "#ffffff" $color
}

::TestHarness::run_test "grayscale: 0.5 is mid-gray" {
    set color [::RMSDTK::ColorMap::grayscale_color 0.5]
    # Should be approximately #808080 (127 or 128)
    ::TestHarness::assert_regexp {^#7[ef][0-9a-f]{4}$|^#80[0-9a-f]{4}$} $color
}

# --- Rainbow known endpoints ---

::TestHarness::run_test "rainbow: 0.0 is blue-ish" {
    # Rainbow starts at blue
    set color [::RMSDTK::ColorMap::rainbow_color 0.0]
    ::TestHarness::assert_regexp {^#0000[a-fA-F0-9]{2}$} $color
}

::TestHarness::run_test "rainbow: 1.0 is red-ish" {
    set color [::RMSDTK::ColorMap::rainbow_color 1.0]
    ::TestHarness::assert_regexp {^#[a-fA-F0-9]{2}0000$} $color
}

# --- Heat known endpoints ---

::TestHarness::run_test "heat: 0.0 is black" {
    set color [::RMSDTK::ColorMap::heat_color 0.0]
    ::TestHarness::assert_equal "#000000" $color
}

::TestHarness::run_test "heat: 1.0 is white" {
    set color [::RMSDTK::ColorMap::heat_color 1.0]
    ::TestHarness::assert_equal "#ffffff" $color
}

# --- Monotonicity check ---

::TestHarness::run_test "grayscale: monotonically increasing brightness" {
    set prev_brightness -1
    for {set i 0} {$i <= 10} {incr i} {
        set val [expr {$i / 10.0}]
        set color [::RMSDTK::ColorMap::grayscale_color $val]
        # Extract red channel as brightness proxy
        scan [string range $color 1 2] %x brightness
        ::TestHarness::assert_gte $brightness $prev_brightness \
            "Brightness decreased at val=$val"
        set prev_brightness $brightness
    }
}

# --- Clamping ---

::TestHarness::run_test "clamp_rgb: within range" {
    ::TestHarness::assert_equal 128 [::RMSDTK::ColorMap::clamp_rgb 128]
}

::TestHarness::run_test "clamp_rgb: below zero" {
    ::TestHarness::assert_equal 0 [::RMSDTK::ColorMap::clamp_rgb -10]
}

::TestHarness::run_test "clamp_rgb: above 255" {
    ::TestHarness::assert_equal 255 [::RMSDTK::ColorMap::clamp_rgb 300]
}

::TestHarness::run_test "clamp_rgb: exact boundaries" {
    ::TestHarness::assert_equal 0 [::RMSDTK::ColorMap::clamp_rgb 0]
    ::TestHarness::assert_equal 255 [::RMSDTK::ColorMap::clamp_rgb 255]
}

# --- Different schemes produce different colors ---

::TestHarness::run_test "different schemes produce different midpoint colors" {
    set colors {}
    foreach scheme {rainbow viridis heat cool grayscale} {
        lappend colors [::RMSDTK::ColorMap::value_to_color 0.5 $scheme]
    }
    # At least 3 unique colors out of 5 schemes
    set unique [llength [lsort -unique $colors]]
    ::TestHarness::assert_gte $unique 3 "Expected at least 3 unique colors, got $unique"
}
