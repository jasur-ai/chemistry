################################################################################
# ColorMap Module
# Color schemes for heatmap visualization
################################################################################

namespace eval ::Interactions::ColorMap {
}

################################################################################
# Color Mapping
################################################################################

proc ::Interactions::ColorMap::value_to_color {normalized_value {scheme ""}} {
    # Input: normalized value [0.0 .. 1.0]
    # Output: hex color "#RRGGBB"

    if {$scheme eq ""} {
        set scheme [::Interactions::Config::get colorScheme]
    }

    # Clamp to [0, 1]
    set val [expr {max(0.0, min(1.0, $normalized_value))}]

    switch $scheme {
        "rainbow"   { return [rainbow_color $val] }
        "viridis"   { return [viridis_color $val] }
        "heat" -
        "hot"       { return [heat_color $val] }
        "cool"      { return [cool_color $val] }
        "grayscale" { return [grayscale_color $val] }
        "blues"     { return [blues_color $val] }
        default     { return [rainbow_color $val] }
    }
}

################################################################################
# Color Schemes
################################################################################

proc ::Interactions::ColorMap::rainbow_color {val} {
    # Blue -> Cyan -> Green -> Yellow -> Red

    if {$val < 0.25} {
        # Blue to Cyan
        set t [expr {$val / 0.25}]
        set r 0
        set g [expr {int(255 * $t)}]
        set b 255
    } elseif {$val < 0.5} {
        # Cyan to Green
        set t [expr {($val - 0.25) / 0.25}]
        set r 0
        set g 255
        set b [expr {int(255 * (1 - $t))}]
    } elseif {$val < 0.75} {
        # Green to Yellow
        set t [expr {($val - 0.5) / 0.25}]
        set r [expr {int(255 * $t)}]
        set g 255
        set b 0
    } else {
        # Yellow to Red
        set t [expr {($val - 0.75) / 0.25}]
        set r 255
        set g [expr {int(255 * (1 - $t))}]
        set b 0
    }

    return [format "#%02x%02x%02x" [clamp_rgb $r] [clamp_rgb $g] [clamp_rgb $b]]
}

proc ::Interactions::ColorMap::viridis_color {val} {
    # Dark purple -> Blue -> Teal -> Green -> Yellow

    if {$val < 0.33} {
        # Dark purple to blue-teal
        set t [expr {$val / 0.33}]
        set r [expr {int(68 + (33 - 68) * $t)}]
        set g [expr {int(1 + (145 - 1) * $t)}]
        set b [expr {int(84 + (140 - 84) * $t)}]
    } elseif {$val < 0.66} {
        # Blue-teal to green
        set t [expr {($val - 0.33) / 0.33}]
        set r [expr {int(33 + (94 - 33) * $t)}]
        set g [expr {int(145 + (201 - 145) * $t)}]
        set b [expr {int(140 + (98 - 140) * $t)}]
    } else {
        # Green to yellow
        set t [expr {($val - 0.66) / 0.34}]
        set r [expr {int(94 + (253 - 94) * $t)}]
        set g [expr {int(201 + (231 - 201) * $t)}]
        set b [expr {int(98 + (37 - 98) * $t)}]
    }

    return [format "#%02x%02x%02x" [clamp_rgb $r] [clamp_rgb $g] [clamp_rgb $b]]
}

proc ::Interactions::ColorMap::heat_color {val} {
    # Black -> Red -> Yellow -> White

    if {$val < 0.33} {
        # Black to Red
        set t [expr {$val / 0.33}]
        set r [expr {int(255 * $t)}]
        set g 0
        set b 0
    } elseif {$val < 0.66} {
        # Red to Yellow
        set t [expr {($val - 0.33) / 0.33}]
        set r 255
        set g [expr {int(255 * $t)}]
        set b 0
    } else {
        # Yellow to White
        set t [expr {($val - 0.66) / 0.34}]
        set r 255
        set g 255
        set b [expr {int(255 * $t)}]
    }

    return [format "#%02x%02x%02x" [clamp_rgb $r] [clamp_rgb $g] [clamp_rgb $b]]
}

proc ::Interactions::ColorMap::cool_color {val} {
    # Dark blue -> Light blue

    set r [expr {int(255 * $val)}]
    set g [expr {int(255 * $val)}]
    set b 255

    return [format "#%02x%02x%02x" [clamp_rgb $r] [clamp_rgb $g] [clamp_rgb $b]]
}

proc ::Interactions::ColorMap::blues_color {val} {
    # White -> Blue

    set r [expr {int(255 * (1 - $val))}]
    set g [expr {int(255 * (1 - $val))}]
    set b 255

    return [format "#%02x%02x%02x" [clamp_rgb $r] [clamp_rgb $g] [clamp_rgb $b]]
}

proc ::Interactions::ColorMap::grayscale_color {val} {
    # Black -> White

    set gray [expr {int(255 * $val)}]
    return [format "#%02x%02x%02x" $gray $gray $gray]
}

################################################################################
# Helper
################################################################################

proc ::Interactions::ColorMap::clamp_rgb {value} {
    return [expr {int(max(0, min(255, $value)))}]
}

proc ::Interactions::ColorMap::darken_color {color factor} {
    # Darken a hex color by the given factor (0.0 = black, 1.0 = unchanged)
    if {[scan $color "#%02x%02x%02x" r g b] != 3} {
        return $color
    }
    set r [expr {int($r * $factor)}]
    set g [expr {int($g * $factor)}]
    set b [expr {int($b * $factor)}]
    return [format "#%02x%02x%02x" [clamp_rgb $r] [clamp_rgb $g] [clamp_rgb $b]]
}

puts "Interactions::ColorMap module loaded"
