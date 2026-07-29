################################################################################
# Heatmap Visualization Module - Vertical Color Bar & Larger Fonts
# Optimized for resize performance
################################################################################

namespace eval ::RMSDTK::Heatmap {
    # Canvas and colorbar for autofit mode
    variable canvas_autofit ""
    variable colorBar_autofit ""

    # Auto-fit mode caching
    variable cached_image ""         ;# Cached photo image for auto-fit mode
    variable cached_dimensions {0 0} ;# Dimensions of cached image
    variable image_cache_valid 0     ;# Flag for cached image validity
    variable resize_threshold 0.15   ;# 15% size change triggers full redraw
    variable last_data_hash_autofit ""
    
    proc set_canvas_autofit {canvasWidget} {
        variable canvas_autofit
        set canvas_autofit $canvasWidget
    }

    proc set_colorbar_autofit {colorBarWidget} {
        variable colorBar_autofit
        set colorBar_autofit $colorBarWidget
    }

    proc get_canvas_dimensions {canvas} {
        if {$canvas eq "" || ![winfo exists $canvas]} {
            return [list 400 400]  ;# Default fallback
        }

        # Ensure geometry is current
        update idletasks

        set width [winfo width $canvas]
        set height [winfo height $canvas]

        # Provide reasonable minimums
        if {$width < 100} { set width 400 }
        if {$height < 100} { set height 400 }

        return [list $width $height]
    }

    proc clear_all {} {
        variable canvas_autofit
        variable image_cache_valid
        variable cached_image

        set image_cache_valid 0

        # Destroy cached image if it exists
        if {$cached_image ne ""} {
            catch {image delete $cached_image}
        }
        set cached_image ""

        # Clear canvas and show placeholder message
        if {$canvas_autofit ne "" && [winfo exists $canvas_autofit]} {
            $canvas_autofit delete all
            draw_no_data_message $canvas_autofit
        }
    }

    proc draw_autofit {} {
        variable canvas_autofit
        variable colorBar_autofit
        variable last_data_hash_autofit
        variable cached_image
        variable cached_dimensions
        variable image_cache_valid
        variable resize_threshold

        if {$canvas_autofit eq "" || ![winfo exists $canvas_autofit]} {
            puts "Error: Auto-fit heatmap canvas not available"
            return
        }

        set data [::RMSDTK::Data::retrieve heatmap_data]
        if {[llength $data] == 0} {
            $canvas_autofit delete all
            draw_no_data_message $canvas_autofit
            return
        }

        # Calculate current data hash
        set current_hash [calculate_data_hash $data]

        # Get canvas dimensions
        set dims [get_canvas_dimensions $canvas_autofit]
        set canvasWidth [lindex $dims 0]
        set canvasHeight [lindex $dims 1]

        # Check if we can use cached image
        set data_unchanged [expr {$current_hash eq $last_data_hash_autofit}]
        set cached_width [lindex $cached_dimensions 0]
        set cached_height [lindex $cached_dimensions 1]

        # Calculate size change ratio
        set width_ratio 1.0
        set height_ratio 1.0
        if {$cached_width > 0 && $cached_height > 0} {
            set width_ratio [expr {abs($canvasWidth - $cached_width) / double($cached_width)}]
            set height_ratio [expr {abs($canvasHeight - $cached_height) / double($cached_height)}]
        }

        set size_similar [expr {$width_ratio < $resize_threshold && $height_ratio < $resize_threshold}]

        # Use cache if: data unchanged, cache valid, and size similar
        if {$image_cache_valid && $data_unchanged && $size_similar && $cached_image ne ""} {
            # Reuse cached image - just redraw decorations
            # Clear the canvas before redrawing with cached image
            $canvas_autofit delete all

            # Reset canvas scrollregion and view
            $canvas_autofit configure -scrollregion {}
            $canvas_autofit xview moveto 0
            $canvas_autofit yview moveto 0

            set residues [::RMSDTK::Data::retrieve residues]
            set windows  [::RMSDTK::Data::retrieve heatmap_windows]
            set nResidues [llength $residues]
            set nWindows [llength $windows]

            # Calculate margins and placement (same as full render) - scaled
            set scale_factor [::RMSDTK::Theme::get_scale_factor]
            set marginLeft [expr {int(70 * $scale_factor)}]
            set marginRight [expr {int(20 * $scale_factor)}]
            set marginTop [expr {int(35 * $scale_factor)}]
            set marginBottom [expr {int(40 * $scale_factor)}]

            set availableWidth [expr {$canvasWidth - $marginLeft - $marginRight}]
            set availableHeight [expr {$canvasHeight - $marginTop - $marginBottom}]

            if {$availableWidth < 100} { set availableWidth 100 }
            if {$availableHeight < 100} { set availableHeight 100 }

            # Guard against division by zero
            if {$nWindows == 0 || $nResidues == 0} {
                puts "Error: Cannot draw heatmap with zero windows or residues"
                return
            }

            set cellWidth [expr {double($availableWidth) / $nWindows}]
            set cellHeight [expr {double($availableHeight) / $nResidues}]

            set heatmapWidth [expr {int($cellWidth * $nWindows)}]
            set heatmapHeight [expr {int($cellHeight * $nResidues)}]

            set offsetX [expr {($availableWidth - $heatmapWidth) / 2}]
            set offsetY [expr {($availableHeight - $heatmapHeight) / 2}]

            set actualMarginX [expr {$marginLeft + $offsetX}]
            set actualMarginY [expr {$marginTop + $offsetY}]

            # Place cached image
            $canvas_autofit create image $actualMarginX $actualMarginY -image $cached_image -anchor nw -tags "heatmap_image image_mode"

            # Redraw decorations
            draw_border $canvas_autofit $actualMarginX $actualMarginY $heatmapWidth $heatmapHeight
            draw_axes_image $canvas_autofit $actualMarginX $actualMarginY $heatmapWidth $heatmapHeight \
                $nWindows $nResidues $cellWidth $cellHeight

            # Update color bar
            set valueRange [get_value_range $data]
            draw_vertical_colorbar $colorBar_autofit [dict get $valueRange min] [dict get $valueRange max]

            puts "Heatmap: Using cached image (${cached_width}x${cached_height})"
            return
        }

        # Cache miss - need full redraw
        # Clear the entire canvas before redrawing
        $canvas_autofit delete all

        # Reset canvas scrollregion and view for image mode
        $canvas_autofit configure -scrollregion {}
        $canvas_autofit xview moveto 0
        $canvas_autofit yview moveto 0

        # Update data hash for image mode
        set last_data_hash_autofit $current_hash
        
        set residues [::RMSDTK::Data::retrieve residues]
        set windows  [::RMSDTK::Data::retrieve heatmap_windows]
        
        set nResidues [llength $residues]
        set nWindows [llength $windows]
        
        puts "$residues"
        puts "Drawing heatmap image: $nResidues residues x $nWindows windows"

        # Get canvas dimensions
        set dims [get_canvas_dimensions $canvas_autofit]
        set canvasWidth [lindex $dims 0]
        set canvasHeight [lindex $dims 1]
        
        # Calculate margins based on scale factor
        set scale_factor [::RMSDTK::Theme::get_scale_factor]
        set marginLeft [expr {int(70 * $scale_factor)}]    ;# Space for residue labels
        set marginRight [expr {int(20 * $scale_factor)}]
        set marginTop [expr {int(35 * $scale_factor)}]     ;# Space for window labels
        set marginBottom [expr {int(40 * $scale_factor)}]  ;# Space for info text
        
        # Calculate available area for heatmap
        set availableWidth [expr {$canvasWidth - $marginLeft - $marginRight}]
        set availableHeight [expr {$canvasHeight - $marginTop - $marginBottom}]

        # Ensure minimum sizes
        if {$availableWidth < 100} { set availableWidth 100 }
        if {$availableHeight < 100} { set availableHeight 100 }

        # Guard against division by zero
        if {$nWindows == 0 || $nResidues == 0} {
            puts "Error: Cannot draw heatmap with zero windows or residues"
            $canvas_autofit delete all
            draw_no_data_message $canvas_autofit
            return
        }

        # Calculate cell dimensions to fill available area
        set cellWidth [expr {double($availableWidth) / $nWindows}]
        set cellHeight [expr {double($availableHeight) / $nResidues}]
        
        # Calculate actual heatmap size (may be slightly smaller due to integer rounding)
        set heatmapWidth [expr {int($cellWidth * $nWindows)}]
        set heatmapHeight [expr {int($cellHeight * $nResidues)}]
        
        # Center the heatmap if there's extra space
        set offsetX [expr {($availableWidth - $heatmapWidth) / 2}]
        set offsetY [expr {($availableHeight - $heatmapHeight) / 2}]
        
        set actualMarginX [expr {$marginLeft + $offsetX}]
        set actualMarginY [expr {$marginTop + $offsetY}]
        
        # Get value range
        set valueRange [get_value_range $data]
        set minVal [dict get $valueRange min]
        set maxVal [dict get $valueRange max]
        set range [dict get $valueRange range]

        # Guard against zero range (all values are identical)
        if {$range == 0} {
            puts "Warning: All heatmap values are identical, using default color"
            set range 1.0  ;# Avoid division by zero, will result in all cells same color
        }

        # Delete old cached image if it exists
        if {$cached_image ne "" && [image type $cached_image] ne ""} {
            image delete $cached_image
        }

        # Validate image dimensions before creation to prevent crashes
        # Tcl photo images typically have a limit of ~16000x16000 pixels
        set max_dimension 16000
        set max_pixels 100000000  ;# 100 million pixels (~10000x10000)

        if {$heatmapWidth > $max_dimension || $heatmapHeight > $max_dimension} {
            puts "Error: Heatmap dimensions (${heatmapWidth}x${heatmapHeight}) exceed maximum allowed ($max_dimension pixels)"
            $canvas_autofit delete all
            $canvas_autofit create text [expr {$canvasWidth / 2}] [expr {$canvasHeight / 2}] \
                -text "Error: Image too large\nDimensions: ${heatmapWidth}x${heatmapHeight}\nMax dimension: $max_dimension pixels" \
                -font {Helvetica 12} -fill red -anchor center
            return
        }

        set total_pixels [expr {$heatmapWidth * $heatmapHeight}]
        if {$total_pixels > $max_pixels} {
            puts "Error: Heatmap size (${heatmapWidth}x${heatmapHeight} = $total_pixels pixels) exceeds maximum ($max_pixels pixels)"
            $canvas_autofit delete all
            $canvas_autofit create text [expr {$canvasWidth / 2}] [expr {$canvasHeight / 2}] \
                -text "Error: Image too large\n${heatmapWidth}x${heatmapHeight} = $total_pixels pixels\nMax: $max_pixels pixels\n\nReduce window count or residue count" \
                -font {Helvetica 12} -fill red -anchor center
            return
        }

        # Create new image that fills the calculated area
        set img [image create photo -width $heatmapWidth -height $heatmapHeight]

        # Draw cells - TRANSPOSED: residues on Y, windows on X
        # OPTIMIZED: Loop over windows first to fetch each window's data only once
        for {set w 0} {$w < $nWindows} {incr w} {
            set windowData [lindex $data $w]
            set x1 [expr {int($w * $cellWidth)}]
            set x2 [expr {int(($w + 1) * $cellWidth)}]

            for {set r 0} {$r < $nResidues} {incr r} {
                set value [lindex $windowData $r]

                set y1 [expr {int($r * $cellHeight)}]
                set y2 [expr {int(($r + 1) * $cellHeight)}]

                set normalizedValue [expr {($value - $minVal) / $range}]
                set color [::RMSDTK::ColorMap::value_to_color $normalizedValue]

                $img put $color -to $x1 $y1 $x2 $y2
            }
        }

        # Cache the newly created image
        set cached_image $img
        set cached_dimensions [list $canvasWidth $canvasHeight]
        set image_cache_valid 1

        # Place image on canvas
        $canvas_autofit create image $actualMarginX $actualMarginY -image $cached_image -anchor nw -tags "heatmap_image image_mode"

        # Draw decorations
        draw_border $canvas_autofit $actualMarginX $actualMarginY $heatmapWidth $heatmapHeight
        draw_axes_image $canvas_autofit $actualMarginX $actualMarginY $heatmapWidth $heatmapHeight \
            $nWindows $nResidues $cellWidth $cellHeight

        # Update vertical color bar
        draw_vertical_colorbar $colorBar_autofit $minVal $maxVal

        puts "Heatmap Auto-fit: Created new image (${heatmapWidth}x${heatmapHeight}) for canvas (${canvasWidth}x${canvasHeight})"
    }

    proc calculate_data_hash {data} {
        # Create a simple but effective hash of the data
        set hash [llength $data]
        
        if {[llength $data] > 0} {
            # Add dimensions
            append hash "_" [llength [lindex $data 0]]
            
            # Add checksum of first, middle, and last values
            set firstWindow [lindex $data 0]
            set lastWindow [lindex $data end]
            set middleWindow [lindex $data [expr {[llength $data] / 2}]]
            
            if {[llength $firstWindow] > 0} {
                append hash "_" [format "%.4f" [lindex $firstWindow 0]]
                append hash "_" [format "%.4f" [lindex $firstWindow end]]
            }
            
            if {[llength $middleWindow] > 0} {
                append hash "_" [format "%.4f" [lindex $middleWindow 0]]
                append hash "_" [format "%.4f" [lindex $middleWindow end]]
            }
            
            if {[llength $lastWindow] > 0} {
                append hash "_" [format "%.4f" [lindex $lastWindow 0]]
                append hash "_" [format "%.4f" [lindex $lastWindow end]]
            }
        }
        
        return $hash
    }
    
    proc get_value_range {data} {
        set allValues {}
        foreach windowData $data {
            foreach value $windowData {
                lappend allValues $value
            }
        }
        
        if {[llength $allValues] == 0} {
            return [dict create min 0 max 1 range 1]
        }
        
        set minmax [::RMSDTK::Math::find_min_max $allValues]
        set minVal [lindex $minmax 0]
        set maxVal [lindex $minmax 1]
        set range [expr {$maxVal - $minVal}]
        
        if {$range == 0} { set range 1 }  ;# Avoid division by zero
        
        return [dict create min $minVal max $maxVal range $range]
    }
    
    proc draw_axes_image {canvas marginX marginY width height nWindows nResidues cellWidth cellHeight} {
        # Get the actual residue numbers
        set residues [::RMSDTK::Data::retrieve residues]

        # Get scaled font sizes
        set scale_factor [::RMSDTK::Theme::get_scale_factor]
        set title_size [expr {int(11 * $scale_factor)}]
        set label_size [expr {int(9 * $scale_factor)}]
        set title_offset [expr {int(18 * $scale_factor)}]
        set y_title_offset [expr {int(55 * $scale_factor)}]

        # X-axis title (Windows)
        $canvas create text [expr {$marginX + $width/2}] [expr {$marginY - $title_offset}] \
            -text "Time Window" -font [list -size $title_size -weight bold] -anchor s \
            -tags "image_mode"

        # Y-axis title (Residues)
        $canvas create text [expr {$marginX - $y_title_offset}] [expr {$marginY + $height/2}] \
            -text "Residue Number" -font [list -size $title_size -weight bold] -anchor s -angle 90 \
            -tags "image_mode"

        # X-axis labels (Windows)
        set windowStep [expr {max(1, int($nWindows / 15.0))}]
        if {$windowStep < 5} { set windowStep 5 }
        if {$windowStep < 10 && $nWindows > 50} { set windowStep 10 }

        for {set w 0} {$w < $nWindows} {incr w $windowStep} {
            set x [expr {$marginX + $w * $cellWidth + $cellWidth/2}]
            set y [expr {$marginY + $height + 5}]
            $canvas create text $x $y -text $w -font [list -size $label_size] -anchor n \
                -tags "image_mode"
        }

        # Add last window label if not already shown
        if {[expr {($nWindows - 1) % $windowStep}] != 0} {
            set x [expr {$marginX + ($nWindows - 1) * $cellWidth + $cellWidth/2}]
            set y [expr {$marginY + $height + 5}]
            $canvas create text $x $y -text [expr {$nWindows - 1}] -font [list -size $label_size] -anchor n \
                -tags "image_mode"
        }

        # Y-axis labels (Residues)
        set residueStep [expr {max(1, int($nResidues / 20.0))}]
        if {$residueStep < 5} { set residueStep 5 }
        if {$residueStep < 10 && $nResidues > 100} { set residueStep 10 }
        if {$residueStep < 20 && $nResidues > 200} { set residueStep 20 }

        for {set r 0} {$r < $nResidues} {incr r $residueStep} {
            set x [expr {$marginX - 5}]
            set y [expr {$marginY + $r * $cellHeight + $cellHeight/2}]
            # Use the actual residue number from the list
            set residueNum [lindex $residues $r]
            $canvas create text $x $y -text $residueNum -font [list -size $label_size] -anchor e \
                -tags "image_mode"
        }

        # Add last residue label if not already shown
        if {[expr {($nResidues - 1) % $residueStep}] != 0} {
            set x [expr {$marginX - 5}]
            set y [expr {$marginY + ($nResidues - 1) * $cellHeight + $cellHeight/2}]
            # Use the actual last residue number from the list
            set lastResidueNum [lindex $residues [expr {$nResidues - 1}]]
            $canvas create text $x $y -text $lastResidueNum -font [list -size $label_size] -anchor e \
                -tags "image_mode"
        }
    }

    proc draw_no_data_message {canvas} {
        set dims [get_canvas_dimensions $canvas]
        set cx [expr {[lindex $dims 0] / 2}]
        set cy [expr {[lindex $dims 1] / 2}]

        # Use scaled font size
        set scale_factor [::RMSDTK::Theme::get_scale_factor]
        set font_size [expr {int(12 * $scale_factor)}]

        $canvas create text $cx $cy \
            -text "No plot available\n\nRun analysis to view heatmap" \
            -font [list -size $font_size] -fill "#666666" -justify center
    }

    proc draw_border {canvas marginX marginY width height} {
        $canvas create rectangle $marginX $marginY \
            [expr {$marginX + $width}] [expr {$marginY + $height}] \
            -outline black -width 1 -tags "heatmap_border image_mode"
    }

    proc draw_vertical_colorbar {colorBar minVal maxVal} {

        if {$colorBar eq "" || ![winfo exists $colorBar]} {
            return
        }

        $colorBar delete all

        # Get scaled dimensions
        set scale_factor [::RMSDTK::Theme::get_scale_factor]
        set default_width [::RMSDTK::Theme::get_colorbar_width]

        set width [$colorBar cget -width]
        if {$width == 0} {set width $default_width}
        set height [$colorBar cget -height]
        if {$height == 0} {set height [expr {int(300 * $scale_factor)}]}

        # Get scaled font size
        set label_size [expr {int(9 * $scale_factor)}]
        set bar_margin [expr {int(10 * $scale_factor)}]

        # Draw vertical gradient (top = high value, bottom = low value)
        for {set i 0} {$i < $height} {incr i 3} {
            # Invert the normalized value so high values are at top
            set normalizedValue [expr {1.0 - (double($i) / $height)}]
            set color [::RMSDTK::ColorMap::value_to_color $normalizedValue]
            $colorBar create rectangle $bar_margin $i [expr {$width-$bar_margin}] [expr {$i+3}] \
                -fill $color -outline ""
        }

        # Add border around gradient
        $colorBar create rectangle $bar_margin 0 [expr {$width-$bar_margin}] $height \
            -outline black -width 1

        # Add labels (top = max, bottom = min, middle = avg)
        # Max value at top
        $colorBar create text [expr {$width/2}] 5 \
            -text [format "%.2f" $maxVal] -font [list -size $label_size -weight bold] -anchor n

        # Min value at bottom
        $colorBar create text [expr {$width/2}] [expr {$height-5}] \
            -text [format "%.2f" $minVal] -font [list -size $label_size -weight bold] -anchor s

        # Middle value
        $colorBar create text [expr {$width/2}] [expr {$height/2}] \
            -text [format "%.2f" [expr {($minVal+$maxVal)/2}]] -font [list -size $label_size] -anchor center

        # Add tick marks
        set tick_margin [expr {int(8 * $scale_factor)}]
        set tick_inner [expr {int(12 * $scale_factor)}]
        for {set i 0.25} {$i < 1.0} {set i [expr {$i + 0.25}]} {
            set y [expr {$height * (1.0 - $i)}]
            $colorBar create line [expr {$bar_margin - 2}] $y [expr {$bar_margin + 2}] $y -width 1
            $colorBar create line [expr {$width - $bar_margin - 2}] $y [expr {$width - $bar_margin + 2}] $y -width 1
        }
    }
    
    
    proc show_tooltip {window residue value x y} {
        # Get the actual residue numbers
        # puts "Showing tooltip for window $window, residue $residue, value $value"
        # set residue [lindex [::RMSDTK::Data::retrieve residues] $residue ]
        set resinfo [lindex [::RMSDTK::Data::retrieve resinfo] $residue]
        set residue [lindex $resinfo 0]
        set resid   [lindex $resinfo 1]
        set resname [lindex $resinfo 2]
        set chain   [lindex $resinfo 3]
 
        set windows [::RMSDTK::Data::retrieve heatmap_windows]
        set windowLabel [lindex $windows $window]
        set tooltipText "Residue: $residue\nResid: $resid\nName: $resname\nChain: $chain\n$windowLabel\nRMSF: [format "%.3f" $value] Å"
        ::RMSDTK::Tooltip::show $x $y $tooltipText
    }
    
    proc redraw_autofit {} {
        variable image_cache_valid

        # Force invalidate cache when explicitly redrawing
        # This ensures color scheme changes, etc. take effect
        set image_cache_valid 0

        if {[::RMSDTK::Data::exists heatmap_data]} {
            draw_autofit
        }
    }

    proc invalidate_cache {} {
        variable image_cache_valid
        variable cached_image

        set image_cache_valid 0

        # Delete cached image to free memory and force regeneration
        if {$cached_image ne ""} {
            catch {image delete $cached_image}
            set cached_image ""
        }
    }
}