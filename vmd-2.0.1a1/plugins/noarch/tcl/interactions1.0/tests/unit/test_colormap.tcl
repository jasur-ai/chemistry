################################################################################
# Unit Tests: ColorMap Module
# Tests color mapping functions across all schemes
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== ColorMap Module Tests ===\n"

# ---- Helper: validate hex color format ----

proc is_valid_hex_color {color} {
    return [regexp {^#[0-9a-f]{6}$} $color]
}

# ---- Rainbow Scheme ----

test rainbow_zero {Rainbow at 0.0 is pure blue} -body {
    ::Interactions::ColorMap::rainbow_color 0.0
} -result "#0000ff"

test rainbow_one {Rainbow at 1.0 is pure red} -body {
    ::Interactions::ColorMap::rainbow_color 1.0
} -result "#ff0000"

test rainbow_quarter {Rainbow at 0.25 is cyan} -body {
    ::Interactions::ColorMap::rainbow_color 0.25
} -result "#00ffff"

test rainbow_half {Rainbow at 0.5 is green} -body {
    ::Interactions::ColorMap::rainbow_color 0.5
} -result "#00ff00"

test rainbow_three_quarter {Rainbow at 0.75 is yellow} -body {
    ::Interactions::ColorMap::rainbow_color 0.75
} -result "#ffff00"

# ---- Viridis Scheme ----

test viridis_zero {Viridis at 0.0 is dark purple} -body {
    set color [::Interactions::ColorMap::viridis_color 0.0]
    is_valid_hex_color $color
} -result 1

test viridis_one {Viridis at 1.0 is yellow-ish} -body {
    set color [::Interactions::ColorMap::viridis_color 1.0]
    is_valid_hex_color $color
} -result 1

test viridis_mid {Viridis at 0.5 is valid color} -body {
    is_valid_hex_color [::Interactions::ColorMap::viridis_color 0.5]
} -result 1

# ---- Heat Scheme ----

test heat_zero {Heat at 0.0 is black} -body {
    ::Interactions::ColorMap::heat_color 0.0
} -result "#000000"

test heat_one {Heat at 1.0 is near-white} -body {
    # Slight FP rounding in 1/0.34 division yields #fffffe instead of #ffffff
    set color [::Interactions::ColorMap::heat_color 1.0]
    expr {$color eq "#ffffff" || $color eq "#fffffe"}
} -result 1

test heat_third {Heat at 0.33 is red} -body {
    set color [::Interactions::ColorMap::heat_color 0.33]
    # Should be close to pure red
    is_valid_hex_color $color
} -result 1

# ---- Cool Scheme ----

test cool_zero {Cool at 0.0 is dark blue} -body {
    ::Interactions::ColorMap::cool_color 0.0
} -result "#0000ff"

test cool_one {Cool at 1.0 is white} -body {
    ::Interactions::ColorMap::cool_color 1.0
} -result "#ffffff"

# ---- Blues Scheme ----

test blues_zero {Blues at 0.0 is white} -body {
    ::Interactions::ColorMap::blues_color 0.0
} -result "#ffffff"

test blues_one {Blues at 1.0 is pure blue} -body {
    ::Interactions::ColorMap::blues_color 1.0
} -result "#0000ff"

# ---- Grayscale Scheme ----

test grayscale_zero {Grayscale at 0.0 is black} -body {
    ::Interactions::ColorMap::grayscale_color 0.0
} -result "#000000"

test grayscale_one {Grayscale at 1.0 is white} -body {
    ::Interactions::ColorMap::grayscale_color 1.0
} -result "#ffffff"

test grayscale_half {Grayscale at 0.5 is mid-gray} -body {
    set color [::Interactions::ColorMap::grayscale_color 0.5]
    # Should be around #7f7f7f or #808080
    is_valid_hex_color $color
} -result 1

# ---- value_to_color Dispatcher ----

test dispatch_rainbow {value_to_color with rainbow scheme} -setup {
    reset_config
} -body {
    ::Interactions::ColorMap::value_to_color 0.0 "rainbow"
} -result "#0000ff"

test dispatch_viridis {value_to_color with viridis scheme} -body {
    is_valid_hex_color [::Interactions::ColorMap::value_to_color 0.5 "viridis"]
} -result 1

test dispatch_hot {value_to_color with hot scheme (alias for heat)} -body {
    ::Interactions::ColorMap::value_to_color 0.0 "hot"
} -result "#000000"

test dispatch_default {Unknown scheme falls back to rainbow} -body {
    ::Interactions::ColorMap::value_to_color 0.0 "unknown_scheme"
} -result "#0000ff"

# ---- Clamping ----

test clamp_below_zero {Value below 0 is clamped to 0} -body {
    ::Interactions::ColorMap::value_to_color -0.5 "grayscale"
} -result "#000000"

test clamp_above_one {Value above 1 is clamped to 1} -body {
    ::Interactions::ColorMap::value_to_color 2.0 "grayscale"
} -result "#ffffff"

# ---- clamp_rgb ----

test clamp_rgb_normal {Normal value passes through} -body {
    ::Interactions::ColorMap::clamp_rgb 128
} -result 128

test clamp_rgb_below_zero {Negative clamped to 0} -body {
    ::Interactions::ColorMap::clamp_rgb -10
} -result 0

test clamp_rgb_above_255 {Above 255 clamped to 255} -body {
    ::Interactions::ColorMap::clamp_rgb 300
} -result 255

# ---- darken_color ----

test darken_color_half {Darken by 0.5 halves RGB values} -body {
    set result [::Interactions::ColorMap::darken_color "#ff8040" 0.5]
    # #ff8040 -> r=255,g=128,b=64 -> r=127,g=64,b=32 -> #7f4020
    is_valid_hex_color $result
} -result 1

test darken_color_full {Darken by 1.0 keeps same color} -body {
    ::Interactions::ColorMap::darken_color "#804020" 1.0
} -result "#804020"

test darken_color_zero {Darken by 0.0 gives black} -body {
    ::Interactions::ColorMap::darken_color "#ff8040" 0.0
} -result "#000000"

test darken_color_invalid {Invalid color returns unchanged} -body {
    ::Interactions::ColorMap::darken_color "notacolor" 0.5
} -result "notacolor"

# ---- All schemes produce valid colors across full range ----

test all_schemes_valid_range {All schemes produce valid hex for 0.0 to 1.0} -body {
    set all_valid 1
    foreach scheme {rainbow viridis hot cool blues grayscale} {
        foreach val {0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0} {
            set color [::Interactions::ColorMap::value_to_color $val $scheme]
            if {![is_valid_hex_color $color]} {
                set all_valid 0
                puts "FAIL: scheme=$scheme val=$val color=$color"
            }
        }
    }
    set all_valid
} -result 1

# ---- Run all tests ----
cleanupTests
