################################################################################
# Icons Module - Load and manage PNG icons for Interactions plugin
################################################################################

namespace eval ::Interactions::Icons {
    # Store loaded images
    variable images
    array set images {}

    # Track if icons have been loaded
    variable loaded 0

    # Base path for icons (will be set during init)
    variable icon_path ""

    # Icon definitions: name -> filename
    variable icon_files
    array set icon_files {
        play        "play.png"
        save        "save.png"
        clipboard   "clipboard.png"
        picture     "picture.png"
        document    "document.png"
        refresh     "refresh.png"
        trash       "trash.png"
        gear        "gear.png"
        info        "info.png"
        zoom_in     "zoom_in.png"
        zoom_out    "zoom_out.png"
        fit_screen  "fit_screen.png"
        select_all  "select_all.png"
    }
}

################################################################################
# Initialization
################################################################################

proc ::Interactions::Icons::init {} {
    variable loaded
    variable icon_path

    if {$loaded} return

    # Use the package base directory
    set base_dir $::Interactions::basedir
    set icon_path [file join $base_dir fonts noto-emoji png]

    if {![file exists $icon_path]} {
        puts "Warning: Icons directory not found: $icon_path"
        return
    }

    # Load all icons
    load_all_icons
    set loaded 1

    puts "Icons loaded from: $icon_path"
}

################################################################################
# Icon Loading
################################################################################

proc ::Interactions::Icons::load_all_icons {} {
    variable icon_files
    variable icon_path
    variable images

    foreach {name filename} [array get icon_files] {
        set filepath [file join $icon_path $filename]
        if {[file exists $filepath]} {
            if {[catch {
                # Create base image from PNG
                set img [image create photo "interactions_icon_${name}_base" -file $filepath]

                # Create scaled versions for different UI sizes
                # Small (16x16) for menus
                set small [image create photo "interactions_icon_${name}_small"]
                scale_image $img $small 16 16

                # Medium (22x22) for toolbar buttons
                set medium [image create photo "interactions_icon_${name}_medium"]
                scale_image $img $medium 22 22

                # Large (32x32) for large buttons
                set large [image create photo "interactions_icon_${name}_large"]
                scale_image $img $large 32 32

                # Store references
                set images(${name}_base) $img
                set images(${name}_small) $small
                set images(${name}_medium) $medium
                set images(${name}_large) $large
                set images($name) $medium  ;# Default to medium

            } err]} {
                puts "Warning: Failed to load icon $name: $err"
            }
        }
    }
}

proc ::Interactions::Icons::scale_image {src dst target_w target_h} {
    set src_w [image width $src]
    set src_h [image height $src]

    if {$src_w == 0 || $src_h == 0} return

    # Calculate scale factors
    set scale_x [expr {double($src_w) / $target_w}]
    set scale_y [expr {double($src_h) / $target_h}]

    # Use integer subsample factor
    set subsample [expr {int(max($scale_x, $scale_y))}]
    if {$subsample < 1} {set subsample 1}

    # Create temporary subsampled image
    set temp [image create photo]
    $temp copy $src -subsample $subsample $subsample

    # Calculate zoom needed after subsample
    set temp_w [image width $temp]
    set temp_h [image height $temp]

    if {$temp_w > 0 && $temp_h > 0} {
        # Resize destination to target
        $dst configure -width $target_w -height $target_h

        # Copy with scaling
        set zoom_x [expr {max(1, int(double($target_w) / $temp_w + 0.5))}]
        set zoom_y [expr {max(1, int(double($target_h) / $temp_h + 0.5))}]

        if {$zoom_x > 1 || $zoom_y > 1} {
            $dst copy $temp -zoom $zoom_x $zoom_y
        } else {
            $dst copy $temp
        }
    }

    image delete $temp
}

################################################################################
# Icon Accessors
################################################################################

proc ::Interactions::Icons::get {name {size "medium"}} {
    variable images
    variable loaded

    if {!$loaded} {
        init
    }

    set key "${name}_${size}"
    if {[info exists images($key)]} {
        return $images($key)
    }

    # Fall back to default size
    if {[info exists images($name)]} {
        return $images($name)
    }

    return ""
}

proc ::Interactions::Icons::exists {name} {
    variable images
    variable loaded

    if {!$loaded} {
        init
    }

    return [info exists images($name)]
}

proc ::Interactions::Icons::list_icons {} {
    variable icon_files
    return [array names icon_files]
}

################################################################################
# Unicode Fallback Symbols
################################################################################

proc ::Interactions::Icons::get_unicode {name} {
    switch $name {
        "play"       { return "\u25B6" }
        "stop"       { return "\u25A0" }
        "refresh"    { return "\u21BB" }
        "save"       { return "\u2913" }
        "export"     { return "\u21E9" }
        "gear"       { return "\u2699" }
        "settings"   { return "\u2699" }
        "info"       { return "\u2139" }
        "check"      { return "\u2714" }
        "cross"      { return "\u2716" }
        "warning"    { return "\u26A0" }
        "zoom_in"    { return "+" }
        "zoom_out"   { return "-" }
        "fit_screen" { return "\u25A3" }
        "select_all" { return "\u25A1" }
        "filter"     { return "\u2261" }
        "table"      { return "\u2630" }
        "chart"      { return "\u2637" }
        "heatmap"    { return "\u2593" }
        default      { return "\u2022" }
    }
}

################################################################################
# Cleanup
################################################################################

proc ::Interactions::Icons::cleanup {} {
    variable images
    variable loaded

    foreach {name img} [array get images] {
        catch {image delete $img}
    }
    array unset images *
    set loaded 0
}

puts "Interactions::Icons module loaded"
