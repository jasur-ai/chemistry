#!/usr/bin/env wish
################################################################################
# Standalone test for canvas_to_png module (no VMD required)
################################################################################

package require Tk

# Load the canvas_to_png module
set script_dir [file dirname [info script]]
source [file join $script_dir canvas_to_png.tcl]

# Create output directory
set output_dir [file join $script_dir "test_output"]
file mkdir $output_dir

puts "============================================"
puts "Canvas to PNG Standalone Tests"
puts "Output directory: $output_dir"
puts "============================================"

#-------------------------------------------------------------------------------
# Test 1: Basic shapes
#-------------------------------------------------------------------------------
proc test_basic_shapes {} {
    global output_dir

    puts "\n--- Test 1: Basic Shapes ---"

    set w .test1
    catch {destroy $w}
    toplevel $w
    wm title $w "Test 1: Basic Shapes"

    canvas $w.c -width 400 -height 300 -bg white
    pack $w.c -fill both -expand yes

    # Rectangle
    $w.c create rectangle 20 20 120 80 -fill "#FF6B6B" -outline black -width 2
    $w.c create text 70 90 -text "Rectangle" -anchor n

    # Oval
    $w.c create oval 150 20 280 100 -fill "#4ECDC4" -outline black -width 2
    $w.c create text 215 110 -text "Oval" -anchor n

    # Circle
    $w.c create oval 300 20 380 100 -fill "#45B7D1" -outline navy -width 2
    $w.c create text 340 110 -text "Circle" -anchor n

    # Lines
    $w.c create line 20 150 380 150 -fill black -width 3
    $w.c create line 20 170 100 200 180 170 260 200 340 170 380 190 -fill "#96CEB4" -width 2

    # Text samples
    $w.c create text 200 230 -text "Hello World!" -font {Helvetica 16} -fill black
    $w.c create text 200 260 -text "ABCDEFGHIJKLMNOPQRSTUVWXYZ" -font {Courier 10} -fill "#666666"
    $w.c create text 200 280 -text "0123456789 +-*/=" -font {Courier 10} -fill "#666666"

    update idletasks

    set outfile [file join $output_dir "test1_shapes.png"]
    if {[catch {
        ::CanvasPNG::export $w.c $outfile
        puts "  SUCCESS: $outfile"
    } err]} {
        puts "  FAILED: $err"
    }

    return $w
}

#-------------------------------------------------------------------------------
# Test 2: Line styles
#-------------------------------------------------------------------------------
proc test_line_styles {} {
    global output_dir

    puts "\n--- Test 2: Line Styles ---"

    set w .test2
    catch {destroy $w}
    toplevel $w
    wm title $w "Test 2: Line Styles"

    canvas $w.c -width 450 -height 250 -bg white
    pack $w.c -fill both -expand yes

    set y 30
    set colors {black red blue green purple orange}
    set widths {1 2 3 4 5 6}

    # Solid lines with different widths
    foreach color $colors width $widths {
        $w.c create line 20 $y 200 $y -fill $color -width $width
        $w.c create text 220 $y -text "width=$width" -anchor w -font {Helvetica 10}
        incr y 35
    }

    # Dashed lines
    set y 30
    set dashes {"-" "." "," "_"}
    set dash_names {"dash -" "dash ." "dash ," "dash _"}
    foreach dash $dashes name $dash_names {
        $w.c create line 280 $y 420 $y -fill black -width 2 -dash $dash
        $w.c create text 430 $y -text $name -anchor w -font {Helvetica 9}
        incr y 35
    }

    # Polyline
    $w.c create line 50 200 100 180 150 220 200 190 250 210 -fill "#E74C3C" -width 3
    $w.c create text 150 235 -text "Polyline" -anchor n

    update idletasks

    set outfile [file join $output_dir "test2_lines.png"]
    if {[catch {
        ::CanvasPNG::export $w.c $outfile
        puts "  SUCCESS: $outfile"
    } err]} {
        puts "  FAILED: $err"
    }

    return $w
}

#-------------------------------------------------------------------------------
# Test 3: Plot-like chart
#-------------------------------------------------------------------------------
proc test_plot_chart {} {
    global output_dir

    puts "\n--- Test 3: Plot-like Chart ---"

    set w .test3
    catch {destroy $w}
    toplevel $w
    wm title $w "Test 3: Simulated Plot"

    canvas $w.c -width 500 -height 350 -bg white
    pack $w.c -fill both -expand yes

    # Plot area
    set margin_left 60
    set margin_right 20
    set margin_top 40
    set margin_bottom 50
    set plot_width [expr {500 - $margin_left - $margin_right}]
    set plot_height [expr {350 - $margin_top - $margin_bottom}]

    # Title
    $w.c create text 250 15 -text "Sample Data Plot" -font {Helvetica 14 bold} -anchor n

    # Axes
    $w.c create line $margin_left $margin_top $margin_left [expr {350-$margin_bottom}] -width 2
    $w.c create line $margin_left [expr {350-$margin_bottom}] [expr {500-$margin_right}] [expr {350-$margin_bottom}] -width 2

    # Axis labels
    $w.c create text 250 335 -text "X Axis (frames)" -font {Helvetica 10} -anchor n
    $w.c create text 15 175 -text "Y Axis" -font {Helvetica 10} -anchor w

    # Y-axis tics
    for {set i 0} {$i <= 5} {incr i} {
        set y [expr {$margin_top + $plot_height - ($i * $plot_height / 5)}]
        set val [expr {$i * 20}]
        $w.c create line [expr {$margin_left-5}] $y $margin_left $y -width 1
        $w.c create text [expr {$margin_left-8}] $y -text $val -anchor e -font {Helvetica 9}
    }

    # X-axis tics
    for {set i 0} {$i <= 10} {incr i} {
        set x [expr {$margin_left + ($i * $plot_width / 10)}]
        set val [expr {$i * 10}]
        $w.c create line $x [expr {350-$margin_bottom}] $x [expr {350-$margin_bottom+5}] -width 1
        $w.c create text $x [expr {350-$margin_bottom+8}] -text $val -anchor n -font {Helvetica 9}
    }

    # Generate sample data (sine wave + noise)
    set data1 {}
    set data2 {}
    for {set i 0} {$i <= 100} {incr i} {
        set x [expr {$margin_left + ($i * $plot_width / 100.0)}]
        set y1 [expr {$margin_top + $plot_height/2 - sin($i * 0.1) * $plot_height/3}]
        set y2 [expr {$margin_top + $plot_height/2 - cos($i * 0.08) * $plot_height/4 - 20}]
        lappend data1 $x $y1
        lappend data2 $x $y2
    }

    # Draw data lines
    eval $w.c create line $data1 -fill "#E74C3C" -width 2
    eval $w.c create line $data2 -fill "#3498DB" -width 2

    # Legend
    $w.c create rectangle 380 50 490 90 -fill white -outline gray
    $w.c create line 390 60 420 60 -fill "#E74C3C" -width 2
    $w.c create text 425 60 -text "Series 1" -anchor w -font {Helvetica 9}
    $w.c create line 390 78 420 78 -fill "#3498DB" -width 2
    $w.c create text 425 78 -text "Series 2" -anchor w -font {Helvetica 9}

    # Add markers at some points
    foreach {x y} [lrange $data1 0 19] {
        $w.c create oval [expr {$x-3}] [expr {$y-3}] [expr {$x+3}] [expr {$y+3}] \
            -fill "#E74C3C" -outline "#C0392B"
    }

    update idletasks

    set outfile [file join $output_dir "test3_plot.png"]
    if {[catch {
        ::CanvasPNG::export $w.c $outfile
        puts "  SUCCESS: $outfile"
    } err]} {
        puts "  FAILED: $err"
    }

    return $w
}

#-------------------------------------------------------------------------------
# Test 4: Scale test (2x)
#-------------------------------------------------------------------------------
proc test_scaled {} {
    global output_dir

    puts "\n--- Test 4: Scaled Export (2x) ---"

    set w .test4
    catch {destroy $w}
    toplevel $w
    wm title $w "Test 4: Scale Test"

    canvas $w.c -width 200 -height 150 -bg white
    pack $w.c -fill both -expand yes

    $w.c create rectangle 20 20 80 60 -fill "#9B59B6" -outline black
    $w.c create oval 100 20 180 80 -fill "#F39C12" -outline black
    $w.c create line 20 100 180 100 -fill black -width 2
    $w.c create text 100 120 -text "2x Scale" -font {Helvetica 12}

    update idletasks

    # Export at 1x
    set outfile1 [file join $output_dir "test4_scale_1x.png"]
    if {[catch {
        ::CanvasPNG::export $w.c $outfile1 -scale 1
        puts "  SUCCESS (1x): $outfile1"
    } err]} {
        puts "  FAILED (1x): $err"
    }

    # Export at 2x
    set outfile2 [file join $output_dir "test4_scale_2x.png"]
    if {[catch {
        ::CanvasPNG::export $w.c $outfile2 -scale 2
        puts "  SUCCESS (2x): $outfile2"
    } err]} {
        puts "  FAILED (2x): $err"
    }

    return $w
}

#-------------------------------------------------------------------------------
# Test 5: Text anchors
#-------------------------------------------------------------------------------
proc test_text_anchors {} {
    global output_dir

    puts "\n--- Test 5: Text Anchors ---"

    set w .test5
    catch {destroy $w}
    toplevel $w
    wm title $w "Test 5: Text Anchors"

    canvas $w.c -width 400 -height 300 -bg white
    pack $w.c -fill both -expand yes

    # Draw anchor point markers and text with different anchors
    set anchors {nw n ne w center e sw s se}
    set positions {
        {100 50} {200 50} {300 50}
        {100 150} {200 150} {300 150}
        {100 250} {200 250} {300 250}
    }

    foreach anchor $anchors pos $positions {
        lassign $pos x y
        # Draw crosshair at anchor point
        $w.c create line [expr {$x-10}] $y [expr {$x+10}] $y -fill red -width 1
        $w.c create line $x [expr {$y-10}] $x [expr {$y+10}] -fill red -width 1
        # Draw text with anchor
        $w.c create text $x $y -text "anchor=$anchor" -anchor $anchor -font {Helvetica 10}
    }

    update idletasks

    set outfile [file join $output_dir "test5_anchors.png"]
    if {[catch {
        ::CanvasPNG::export $w.c $outfile
        puts "  SUCCESS: $outfile"
    } err]} {
        puts "  FAILED: $err"
    }

    return $w
}

#-------------------------------------------------------------------------------
# Run all tests
#-------------------------------------------------------------------------------
proc run_all {} {
    puts ""

    test_basic_shapes
    after 200

    test_line_styles
    after 200

    test_plot_chart
    after 200

    test_scaled
    after 200

    test_text_anchors
    after 200

    global output_dir
    puts "\n============================================"
    puts "All tests complete!"
    puts "Check output files in: $output_dir"
    puts "============================================"

    # List output files
    puts "\nGenerated files:"
    foreach f [glob -nocomplain [file join $output_dir "*.png"]] {
        set size [file size $f]
        puts "  [file tail $f] ($size bytes)"
    }
}

# Run tests
run_all

# Keep window open
puts "\nClose any window or press Ctrl+C to exit"
