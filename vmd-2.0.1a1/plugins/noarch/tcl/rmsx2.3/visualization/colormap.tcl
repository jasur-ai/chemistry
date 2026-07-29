#
# This need to be replaced to use VMD's native color scales.
#
################################################################################
# Color Management Module
################################################################################
#
# Values need to be clamped to between 0 and 255 before converting to hex
#
namespace eval ::RMSDTK::ColorMap {
    proc value_to_color {normalizedValue {scheme ""}} {
        if {$scheme eq ""} {
            set scheme [::RMSDTK::Config::get colorScheme]
        }
        
        # Clamp to [0,1]
        set normalizedValue [expr {max(0.0, min(1.0, $normalizedValue))}]
        
        switch $scheme {
            "rainbow" {
                return [rainbow_color $normalizedValue]
            }
            "viridis" {
                return [viridis_color $normalizedValue]
            }
            "heat" {
                return [heat_color $normalizedValue]
            }
            "cool" {
                return [cool_color $normalizedValue]
            }
            "grayscale" {
                return [grayscale_color $normalizedValue]
            }
            default {
                return [rainbow_color $normalizedValue]
            }
        }
    }
    
    proc clamp_rgb {value} {
        return [expr {int(max(0, min(255, $value)))}]
    }
    
    proc rainbow_color {val} {
        if {$val <= 0.25} {
            set ratio [expr {$val * 4}]
            set r 0
            set g [expr {int(255 * $ratio)}]
            set b 255
        } elseif {$val <= 0.5} {
            set ratio [expr {($val - 0.25) * 4}]
            set r 0
            set g 255
            set b [expr {int(255 * (1-$ratio))}]
        } elseif {$val <= 0.75} {
            set ratio [expr {($val - 0.5) * 4}]
            set r [expr {int(255 * $ratio)}]
            set g 255
            set b 0
        } else {
            set ratio [expr {($val - 0.75) * 4}]
            set r 255
            set g [expr {int(255 * (1-$ratio))}]
            set b 0
        }
        
        set r [clamp_rgb $r]
        set g [clamp_rgb $g]
        set b [clamp_rgb $b]
        
        return [format "#%02x%02x%02x" $r $g $b]
    }
    
    proc viridis_color {val} {
        if {$val <= 0.33} {
            set ratio [expr {$val * 3}]
            set r [expr {68 * (1-$ratio) + 49 * $ratio}]
            set g [expr {1 * (1-$ratio) + 104 * $ratio}]
            set b [expr {84 * (1-$ratio) + 142 * $ratio}]
        } elseif {$val <= 0.66} {
            set ratio [expr {($val - 0.33) * 3}]
            set r [expr {49 * (1-$ratio) + 31 * $ratio}]
            set g [expr {104 * (1-$ratio) + 161 * $ratio}]
            set b [expr {142 * (1-$ratio) + 135 * $ratio}]
        } else {
            set ratio [expr {($val - 0.66) * 3}]
            set r [expr {31 * (1-$ratio) + 253 * $ratio}]
            set g [expr {161 * (1-$ratio) + 231 * $ratio}]
            set b [expr {135 * (1-$ratio) + 37 * $ratio}]
        }
        
        # Ensure values are integers and clamped to valid range
        set r [clamp_rgb $r]
        set g [clamp_rgb $g]
        set b [clamp_rgb $b]
        
        return [format "#%02x%02x%02x" $r $g $b]
    }
    
    proc heat_color {val} {
        if {$val <= 0.33} {
            set ratio [expr {$val * 3}]
            set r [expr {255 * $ratio}]
            set g 0
            set b 0
        } elseif {$val <= 0.66} {
            set ratio [expr {($val - 0.33) * 3}]
            set r 255
            set g [expr {255 * $ratio}]
            set b 0
        } else {
            set ratio [expr {($val - 0.66) * 3}]
            set r 255
            set g 255
            set b [expr {255 * $ratio}]
        }
        
        set r [clamp_rgb $r]
        set g [clamp_rgb $g]
        set b [clamp_rgb $b]
        
        return [format "#%02x%02x%02x" $r $g $b]
    }
    
    proc cool_color {val} {
        set r [expr {$val * 255}]
        set g [expr {$val * 255}]
        set b 255
        
        set r [clamp_rgb $r]
        set g [clamp_rgb $g]
        set b [clamp_rgb $b]
        
        return [format "#%02x%02x%02x" $r $g $b]
    }
    
    proc grayscale_color {val} {
        set gray [clamp_rgb [expr {$val * 255}]]
        return [format "#%02x%02x%02x" $gray $gray $gray]
    }
}