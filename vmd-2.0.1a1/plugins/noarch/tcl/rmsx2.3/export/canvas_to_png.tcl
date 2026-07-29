################################################################################
# Canvas to PNG Export Module
#
# A pure-Tcl solution for exporting Tk canvas contents to PNG format.
# Works with any Tk canvas including VMD's multiplot.
#
# Usage:
#   source canvas_to_png.tcl
#   ::CanvasPNG::export $canvas_path $filename ?-scale factor? ?-background color?
#
# Or get the multiplot canvas and export:
#   set canvas [[$plothandle getpath].f.cf]  ;# multiplot canvas path
#   ::CanvasPNG::export $canvas "output.png"
#
################################################################################

package provide canvas_to_png 1.0

namespace eval ::CanvasPNG {
    # Bitmap font data - 8x16 fixed width font (ASCII 32-126)
    # Each character is 16 bytes, one byte per row, MSB on left
    variable font_data
    variable font_width 8
    variable font_height 16

    # Initialize the bitmap font
    proc init_font {} {
        variable font_data
        variable font_initialized

        if {[info exists font_initialized] && $font_initialized} {
            return
        }

        # Simplified 8x16 bitmap font for ASCII 32-126
        # Format: list of hex strings, each char is 16 bytes
        array set font_data {}

        # Space (32)
        set font_data(32) {00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00}
        # ! (33)
        set font_data(33) {00 00 18 3C 3C 3C 18 18 18 00 18 18 00 00 00 00}
        # " (34)
        set font_data(34) {00 66 66 66 24 00 00 00 00 00 00 00 00 00 00 00}
        # # (35)
        set font_data(35) {00 00 00 36 36 7F 36 36 36 7F 36 36 00 00 00 00}
        # $ (36)
        set font_data(36) {00 00 18 18 3E 63 60 3E 03 63 3E 18 18 00 00 00}
        # % (37)
        set font_data(37) {00 00 00 00 00 61 63 06 0C 18 33 63 00 00 00 00}
        # & (38)
        set font_data(38) {00 00 00 1C 36 36 1C 3B 6E 66 66 3B 00 00 00 00}
        # ' (39)
        set font_data(39) {00 0C 0C 0C 18 00 00 00 00 00 00 00 00 00 00 00}
        # ( (40)
        set font_data(40) {00 00 0C 18 30 30 30 30 30 30 18 0C 00 00 00 00}
        # ) (41)
        set font_data(41) {00 00 30 18 0C 0C 0C 0C 0C 0C 18 30 00 00 00 00}
        # * (42)
        set font_data(42) {00 00 00 00 00 66 3C FF 3C 66 00 00 00 00 00 00}
        # + (43)
        set font_data(43) {00 00 00 00 00 18 18 7E 18 18 00 00 00 00 00 00}
        # , (44)
        set font_data(44) {00 00 00 00 00 00 00 00 00 18 18 18 30 00 00 00}
        # - (45)
        set font_data(45) {00 00 00 00 00 00 00 7E 00 00 00 00 00 00 00 00}
        # . (46)
        set font_data(46) {00 00 00 00 00 00 00 00 00 00 18 18 00 00 00 00}
        # / (47)
        set font_data(47) {00 00 00 00 01 03 06 0C 18 30 60 40 00 00 00 00}
        # 0 (48)
        set font_data(48) {00 00 3E 63 67 6F 7B 73 63 63 63 3E 00 00 00 00}
        # 1 (49)
        set font_data(49) {00 00 0C 1C 3C 0C 0C 0C 0C 0C 0C 3F 00 00 00 00}
        # 2 (50)
        set font_data(50) {00 00 3E 63 03 03 06 0C 18 30 63 7F 00 00 00 00}
        # 3 (51)
        set font_data(51) {00 00 3E 63 03 03 1E 03 03 03 63 3E 00 00 00 00}
        # 4 (52)
        set font_data(52) {00 00 06 0E 1E 36 66 66 7F 06 06 0F 00 00 00 00}
        # 5 (53)
        set font_data(53) {00 00 7F 60 60 60 7E 03 03 03 63 3E 00 00 00 00}
        # 6 (54)
        set font_data(54) {00 00 1E 30 60 60 7E 63 63 63 63 3E 00 00 00 00}
        # 7 (55)
        set font_data(55) {00 00 7F 63 03 06 06 0C 0C 18 18 18 00 00 00 00}
        # 8 (56)
        set font_data(56) {00 00 3E 63 63 63 3E 63 63 63 63 3E 00 00 00 00}
        # 9 (57)
        set font_data(57) {00 00 3E 63 63 63 63 3F 03 03 06 3C 00 00 00 00}
        # : (58)
        set font_data(58) {00 00 00 00 18 18 00 00 00 18 18 00 00 00 00 00}
        # ; (59)
        set font_data(59) {00 00 00 00 18 18 00 00 00 18 18 30 00 00 00 00}
        # < (60)
        set font_data(60) {00 00 00 06 0C 18 30 60 30 18 0C 06 00 00 00 00}
        # = (61)
        set font_data(61) {00 00 00 00 00 00 7E 00 00 7E 00 00 00 00 00 00}
        # > (62)
        set font_data(62) {00 00 00 60 30 18 0C 06 0C 18 30 60 00 00 00 00}
        # ? (63)
        set font_data(63) {00 00 3E 63 63 06 0C 0C 0C 00 0C 0C 00 00 00 00}
        # @ (64)
        set font_data(64) {00 00 00 3E 63 63 6F 6F 6F 6E 60 3E 00 00 00 00}
        # A (65)
        set font_data(65) {00 00 08 1C 36 63 63 7F 63 63 63 63 00 00 00 00}
        # B (66)
        set font_data(66) {00 00 7E 33 33 33 3E 33 33 33 33 7E 00 00 00 00}
        # C (67)
        set font_data(67) {00 00 1E 33 61 60 60 60 60 61 33 1E 00 00 00 00}
        # D (68)
        set font_data(68) {00 00 7C 36 33 33 33 33 33 33 36 7C 00 00 00 00}
        # E (69)
        set font_data(69) {00 00 7F 33 31 34 3C 34 30 31 33 7F 00 00 00 00}
        # F (70)
        set font_data(70) {00 00 7F 33 31 34 3C 34 30 30 30 78 00 00 00 00}
        # G (71)
        set font_data(71) {00 00 1E 33 61 60 60 6F 63 63 37 1D 00 00 00 00}
        # H (72)
        set font_data(72) {00 00 63 63 63 63 7F 63 63 63 63 63 00 00 00 00}
        # I (73)
        set font_data(73) {00 00 3C 18 18 18 18 18 18 18 18 3C 00 00 00 00}
        # J (74)
        set font_data(74) {00 00 0F 06 06 06 06 06 06 66 66 3C 00 00 00 00}
        # K (75)
        set font_data(75) {00 00 73 33 36 36 3C 3C 36 36 33 73 00 00 00 00}
        # L (76)
        set font_data(76) {00 00 78 30 30 30 30 30 30 31 33 7F 00 00 00 00}
        # M (77)
        set font_data(77) {00 00 63 77 7F 7F 6B 63 63 63 63 63 00 00 00 00}
        # N (78)
        set font_data(78) {00 00 63 63 73 7B 7F 6F 67 63 63 63 00 00 00 00}
        # O (79)
        set font_data(79) {00 00 3E 63 63 63 63 63 63 63 63 3E 00 00 00 00}
        # P (80)
        set font_data(80) {00 00 7E 33 33 33 3E 30 30 30 30 78 00 00 00 00}
        # Q (81)
        set font_data(81) {00 00 3E 63 63 63 63 63 63 6B 6F 3E 06 03 00 00}
        # R (82)
        set font_data(82) {00 00 7E 33 33 33 3E 36 33 33 33 73 00 00 00 00}
        # S (83)
        set font_data(83) {00 00 3E 63 63 30 1C 06 03 63 63 3E 00 00 00 00}
        # T (84)
        set font_data(84) {00 00 7E 5A 18 18 18 18 18 18 18 3C 00 00 00 00}
        # U (85)
        set font_data(85) {00 00 63 63 63 63 63 63 63 63 63 3E 00 00 00 00}
        # V (86)
        set font_data(86) {00 00 63 63 63 63 63 63 63 36 1C 08 00 00 00 00}
        # W (87)
        set font_data(87) {00 00 63 63 63 63 63 6B 6B 7F 36 36 00 00 00 00}
        # X (88)
        set font_data(88) {00 00 63 63 36 36 1C 1C 36 36 63 63 00 00 00 00}
        # Y (89)
        set font_data(89) {00 00 66 66 66 66 3C 18 18 18 18 3C 00 00 00 00}
        # Z (90)
        set font_data(90) {00 00 7F 63 43 06 0C 18 30 61 63 7F 00 00 00 00}
        # [ (91)
        set font_data(91) {00 00 3C 30 30 30 30 30 30 30 30 3C 00 00 00 00}
        # \ (92)
        set font_data(92) {00 00 00 40 60 30 18 0C 06 03 01 00 00 00 00 00}
        # ] (93)
        set font_data(93) {00 00 3C 0C 0C 0C 0C 0C 0C 0C 0C 3C 00 00 00 00}
        # ^ (94)
        set font_data(94) {08 1C 36 63 00 00 00 00 00 00 00 00 00 00 00 00}
        # _ (95)
        set font_data(95) {00 00 00 00 00 00 00 00 00 00 00 00 FF 00 00 00}
        # ` (96)
        set font_data(96) {18 18 0C 00 00 00 00 00 00 00 00 00 00 00 00 00}
        # a (97)
        set font_data(97) {00 00 00 00 00 3C 06 3E 66 66 66 3B 00 00 00 00}
        # b (98)
        set font_data(98) {00 00 70 30 30 3C 36 33 33 33 33 6E 00 00 00 00}
        # c (99)
        set font_data(99) {00 00 00 00 00 3E 63 60 60 60 63 3E 00 00 00 00}
        # d (100)
        set font_data(100) {00 00 0E 06 06 1E 36 66 66 66 66 3B 00 00 00 00}
        # e (101)
        set font_data(101) {00 00 00 00 00 3E 63 63 7F 60 63 3E 00 00 00 00}
        # f (102)
        set font_data(102) {00 00 1C 36 32 30 7C 30 30 30 30 78 00 00 00 00}
        # g (103)
        set font_data(103) {00 00 00 00 00 3B 66 66 66 66 3E 06 66 3C 00 00}
        # h (104)
        set font_data(104) {00 00 70 30 30 36 3B 33 33 33 33 73 00 00 00 00}
        # i (105)
        set font_data(105) {00 00 0C 0C 00 1C 0C 0C 0C 0C 0C 1E 00 00 00 00}
        # j (106)
        set font_data(106) {00 00 06 06 00 0E 06 06 06 06 06 66 66 3C 00 00}
        # k (107)
        set font_data(107) {00 00 70 30 30 33 36 3C 3C 36 33 73 00 00 00 00}
        # l (108)
        set font_data(108) {00 00 1C 0C 0C 0C 0C 0C 0C 0C 0C 1E 00 00 00 00}
        # m (109)
        set font_data(109) {00 00 00 00 00 6E 7F 6B 6B 6B 63 63 00 00 00 00}
        # n (110)
        set font_data(110) {00 00 00 00 00 6E 33 33 33 33 33 33 00 00 00 00}
        # o (111)
        set font_data(111) {00 00 00 00 00 3E 63 63 63 63 63 3E 00 00 00 00}
        # p (112)
        set font_data(112) {00 00 00 00 00 6E 33 33 33 33 3E 30 30 78 00 00}
        # q (113)
        set font_data(113) {00 00 00 00 00 3B 66 66 66 66 3E 06 06 0F 00 00}
        # r (114)
        set font_data(114) {00 00 00 00 00 6E 3B 33 30 30 30 78 00 00 00 00}
        # s (115)
        set font_data(115) {00 00 00 00 00 3E 63 30 1C 06 63 3E 00 00 00 00}
        # t (116)
        set font_data(116) {00 00 08 18 18 7E 18 18 18 18 1B 0E 00 00 00 00}
        # u (117)
        set font_data(117) {00 00 00 00 00 66 66 66 66 66 66 3B 00 00 00 00}
        # v (118)
        set font_data(118) {00 00 00 00 00 63 63 63 63 36 1C 08 00 00 00 00}
        # w (119)
        set font_data(119) {00 00 00 00 00 63 63 6B 6B 6B 7F 36 00 00 00 00}
        # x (120)
        set font_data(120) {00 00 00 00 00 63 36 1C 1C 1C 36 63 00 00 00 00}
        # y (121)
        set font_data(121) {00 00 00 00 00 63 63 63 63 63 3F 03 06 3C 00 00}
        # z (122)
        set font_data(122) {00 00 00 00 00 7F 66 0C 18 30 63 7F 00 00 00 00}
        # { (123)
        set font_data(123) {00 00 0E 18 18 18 70 18 18 18 18 0E 00 00 00 00}
        # | (124)
        set font_data(124) {00 00 18 18 18 18 00 18 18 18 18 18 00 00 00 00}
        # } (125)
        set font_data(125) {00 00 70 18 18 18 0E 18 18 18 18 70 00 00 00 00}
        # ~ (126)
        set font_data(126) {00 00 3B 6E 00 00 00 00 00 00 00 00 00 00 00 00}

        set font_initialized 1
    }

    #---------------------------------------------------------------------------
    # Main export procedure
    #---------------------------------------------------------------------------
    proc export {canvas filename args} {
        # Parse options
        array set opts {
            -scale 1
            -background white
            -width 0
            -height 0
        }
        foreach {key val} $args {
            if {[info exists opts($key)]} {
                set opts($key) $val
            }
        }

        # Initialize font
        init_font

        # Get canvas dimensions
        set bbox [$canvas bbox all]
        if {$bbox eq ""} {
            # Empty canvas
            set bbox {0 0 100 100}
        }

        # Use scrollregion if available, otherwise use bbox
        set scrollregion [$canvas cget -scrollregion]
        if {$scrollregion ne ""} {
            lassign $scrollregion x1 y1 x2 y2
            set cwidth [expr {int($x2 - $x1)}]
            set cheight [expr {int($y2 - $y1)}]
        } else {
            lassign $bbox x1 y1 x2 y2
            set cwidth [expr {int($x2 - $x1 + 20)}]
            set cheight [expr {int($y2 - $y1 + 20)}]
        }

        # Override with explicit dimensions
        if {$opts(-width) > 0} { set cwidth $opts(-width) }
        if {$opts(-height) > 0} { set cheight $opts(-height) }

        # Apply scale
        set width [expr {int($cwidth * $opts(-scale))}]
        set height [expr {int($cheight * $opts(-scale))}]
        set scale $opts(-scale)

        # Create photo image
        set img [image create photo -width $width -height $height]

        # Fill background
        $img put $opts(-background) -to 0 0 $width $height

        # Get all canvas items in display order
        set items [$canvas find all]

        # Process each item
        foreach id $items {
            set type [$canvas type $id]
            set coords [$canvas coords $id]

            # Scale coordinates
            set scaled_coords {}
            foreach c $coords {
                lappend scaled_coords [expr {$c * $scale}]
            }

            switch $type {
                line {
                    render_line $img $canvas $id $scaled_coords $scale
                }
                rectangle {
                    render_rectangle $img $canvas $id $scaled_coords
                }
                oval {
                    render_oval $img $canvas $id $scaled_coords
                }
                polygon {
                    render_polygon $img $canvas $id $scaled_coords
                }
                text {
                    render_text $img $canvas $id $scaled_coords $scale
                }
            }
        }

        # Write to file
        $img write $filename -format PNG
        image delete $img

        puts "PNG exported: $filename (${width}x${height})"
        return $filename
    }

    #---------------------------------------------------------------------------
    # Line rendering using Bresenham's algorithm
    #---------------------------------------------------------------------------
    proc render_line {img canvas id coords scale} {
        set fill [$canvas itemcget $id -fill]
        if {$fill eq ""} { set fill black }

        set width_val [$canvas itemcget $id -width]
        if {$width_val eq ""} { set width_val 1 }
        set width_val [expr {max(1, int($width_val * $scale))}]

        # Get dash pattern
        set dash [$canvas itemcget $id -dash]

        # Draw line segments
        set n [llength $coords]
        for {set i 0} {$i < $n - 2} {incr i 2} {
            set x1 [expr {int([lindex $coords $i])}]
            set y1 [expr {int([lindex $coords [expr {$i+1}]])}]
            set x2 [expr {int([lindex $coords [expr {$i+2}]])}]
            set y2 [expr {int([lindex $coords [expr {$i+3}]])}]

            draw_thick_line $img $x1 $y1 $x2 $y2 $fill $width_val $dash
        }
    }

    proc draw_thick_line {img x1 y1 x2 y2 color width {dash ""}} {
        set imgwidth [image width $img]
        set imgheight [image height $img]

        # For thick lines, draw multiple parallel lines
        set half [expr {$width / 2}]

        # Calculate perpendicular offset direction
        set dx [expr {$x2 - $x1}]
        set dy [expr {$y2 - $y1}]
        set len [expr {sqrt($dx*$dx + $dy*$dy)}]

        if {$len < 0.001} {
            # Single point
            put_pixel_safe $img $x1 $y1 $color $imgwidth $imgheight
            return
        }

        # Perpendicular unit vector
        set px [expr {-$dy / $len}]
        set py [expr {$dx / $len}]

        # Parse dash pattern
        set use_dash [expr {$dash ne "" && $dash ne "{}"}]
        set dash_pattern {5 5}  ;# default dash
        if {$use_dash} {
            # Convert dash spec to on/off lengths
            switch -glob $dash {
                "-" - "." - "," - "_" {
                    switch $dash {
                        "-" { set dash_pattern {8 4} }
                        "." { set dash_pattern {2 4} }
                        "," { set dash_pattern {4 4} }
                        "_" { set dash_pattern {12 4} }
                    }
                }
                default {
                    # Try to parse as list of numbers
                    if {[catch {set dash_pattern $dash}]} {
                        set dash_pattern {5 5}
                    }
                }
            }
        }

        # Draw parallel lines to create thickness
        for {set offset [expr {-$half}]} {$offset <= $half} {incr offset} {
            set ox [expr {int($px * $offset)}]
            set oy [expr {int($py * $offset)}]

            draw_line_bresenham $img \
                [expr {$x1 + $ox}] [expr {$y1 + $oy}] \
                [expr {$x2 + $ox}] [expr {$y2 + $oy}] \
                $color $imgwidth $imgheight $use_dash $dash_pattern
        }
    }

    proc draw_line_bresenham {img x1 y1 x2 y2 color imgw imgh use_dash dash_pattern} {
        set dx [expr {abs($x2 - $x1)}]
        set dy [expr {abs($y2 - $y1)}]
        set sx [expr {$x1 < $x2 ? 1 : -1}]
        set sy [expr {$y1 < $y2 ? 1 : -1}]
        set err [expr {$dx - $dy}]

        set x $x1
        set y $y1

        # Dash state
        set dash_idx 0
        set dash_count 0
        set dash_on 1
        set dash_len [lindex $dash_pattern 0]

        while {1} {
            # Draw pixel if dash is "on" or not using dash
            if {!$use_dash || $dash_on} {
                put_pixel_safe $img $x $y $color $imgw $imgh
            }

            # Update dash state
            if {$use_dash} {
                incr dash_count
                if {$dash_count >= $dash_len} {
                    set dash_count 0
                    set dash_idx [expr {($dash_idx + 1) % [llength $dash_pattern]}]
                    set dash_len [lindex $dash_pattern $dash_idx]
                    set dash_on [expr {!$dash_on}]
                }
            }

            if {$x == $x2 && $y == $y2} break

            set e2 [expr {2 * $err}]
            if {$e2 > -$dy} {
                set err [expr {$err - $dy}]
                set x [expr {$x + $sx}]
            }
            if {$e2 < $dx} {
                set err [expr {$err + $dx}]
                set y [expr {$y + $sy}]
            }
        }
    }

    proc put_pixel_safe {img x y color imgw imgh} {
        if {$x >= 0 && $x < $imgw && $y >= 0 && $y < $imgh} {
            catch {$img put $color -to $x $y}
        }
    }

    #---------------------------------------------------------------------------
    # Rectangle rendering
    #---------------------------------------------------------------------------
    proc render_rectangle {img canvas id coords} {
        lassign $coords x1 y1 x2 y2
        set x1 [expr {int($x1)}]
        set y1 [expr {int($y1)}]
        set x2 [expr {int($x2)}]
        set y2 [expr {int($y2)}]

        # Ensure proper order
        if {$x1 > $x2} { lassign [list $x2 $x1] x1 x2 }
        if {$y1 > $y2} { lassign [list $y2 $y1] y1 y2 }

        set fill [$canvas itemcget $id -fill]
        set outline [$canvas itemcget $id -outline]

        set imgw [image width $img]
        set imgh [image height $img]

        # Clip to image bounds
        set x1 [expr {max(0, $x1)}]
        set y1 [expr {max(0, $y1)}]
        set x2 [expr {min($imgw, $x2)}]
        set y2 [expr {min($imgh, $y2)}]

        # Fill
        if {$fill ne ""} {
            catch {$img put $fill -to $x1 $y1 $x2 $y2}
        }

        # Outline
        if {$outline ne ""} {
            # Top and bottom
            catch {$img put $outline -to $x1 $y1 $x2 [expr {$y1+1}]}
            catch {$img put $outline -to $x1 [expr {$y2-1}] $x2 $y2}
            # Left and right
            catch {$img put $outline -to $x1 $y1 [expr {$x1+1}] $y2}
            catch {$img put $outline -to [expr {$x2-1}] $y1 $x2 $y2}
        }
    }

    #---------------------------------------------------------------------------
    # Oval/circle rendering using midpoint algorithm
    #---------------------------------------------------------------------------
    proc render_oval {img canvas id coords} {
        lassign $coords x1 y1 x2 y2
        set x1 [expr {int($x1)}]
        set y1 [expr {int($y1)}]
        set x2 [expr {int($x2)}]
        set y2 [expr {int($y2)}]

        set fill [$canvas itemcget $id -fill]
        set outline [$canvas itemcget $id -outline]
        if {$outline eq ""} { set outline black }

        # Center and radii
        set cx [expr {($x1 + $x2) / 2}]
        set cy [expr {($y1 + $y2) / 2}]
        set rx [expr {abs($x2 - $x1) / 2}]
        set ry [expr {abs($y2 - $y1) / 2}]

        set imgw [image width $img]
        set imgh [image height $img]

        # Fill the ellipse using scanlines
        if {$fill ne ""} {
            for {set y [expr {$cy - $ry}]} {$y <= $cy + $ry} {incr y} {
                # Calculate x extent at this y
                set dy [expr {double($y - $cy) / max(1, $ry)}]
                if {abs($dy) <= 1.0} {
                    set dx [expr {$rx * sqrt(1.0 - $dy*$dy)}]
                    set xl [expr {int($cx - $dx)}]
                    set xr [expr {int($cx + $dx)}]

                    # Clip and draw
                    set xl [expr {max(0, $xl)}]
                    set xr [expr {min($imgw-1, $xr)}]
                    set yc [expr {max(0, min($imgh-1, $y))}]

                    if {$xl < $xr && $yc >= 0 && $yc < $imgh} {
                        catch {$img put $fill -to $xl $yc [expr {$xr+1}] [expr {$yc+1}]}
                    }
                }
            }
        }

        # Draw outline using midpoint ellipse algorithm
        if {$outline ne ""} {
            draw_ellipse_outline $img $cx $cy $rx $ry $outline $imgw $imgh
        }
    }

    proc draw_ellipse_outline {img cx cy rx ry color imgw imgh} {
        if {$rx < 1} { set rx 1 }
        if {$ry < 1} { set ry 1 }

        set rx2 [expr {$rx * $rx}]
        set ry2 [expr {$ry * $ry}]
        set tworx2 [expr {2 * $rx2}]
        set twory2 [expr {2 * $ry2}]

        # Region 1
        set x 0
        set y $ry
        set px 0
        set py [expr {$tworx2 * $y}]

        # Plot initial points
        plot_ellipse_points $img $cx $cy $x $y $color $imgw $imgh

        # Region 1: dy/dx < 1
        set p [expr {round($ry2 - ($rx2 * $ry) + (0.25 * $rx2))}]
        while {$px < $py} {
            incr x
            set px [expr {$px + $twory2}]
            if {$p < 0} {
                set p [expr {$p + $ry2 + $px}]
            } else {
                incr y -1
                set py [expr {$py - $tworx2}]
                set p [expr {$p + $ry2 + $px - $py}]
            }
            plot_ellipse_points $img $cx $cy $x $y $color $imgw $imgh
        }

        # Region 2: dy/dx >= 1
        set p [expr {round($ry2 * ($x + 0.5) * ($x + 0.5) + $rx2 * ($y - 1) * ($y - 1) - $rx2 * $ry2)}]
        while {$y > 0} {
            incr y -1
            set py [expr {$py - $tworx2}]
            if {$p > 0} {
                set p [expr {$p + $rx2 - $py}]
            } else {
                incr x
                set px [expr {$px + $twory2}]
                set p [expr {$p + $rx2 - $py + $px}]
            }
            plot_ellipse_points $img $cx $cy $x $y $color $imgw $imgh
        }
    }

    proc plot_ellipse_points {img cx cy x y color imgw imgh} {
        put_pixel_safe $img [expr {$cx + $x}] [expr {$cy + $y}] $color $imgw $imgh
        put_pixel_safe $img [expr {$cx - $x}] [expr {$cy + $y}] $color $imgw $imgh
        put_pixel_safe $img [expr {$cx + $x}] [expr {$cy - $y}] $color $imgw $imgh
        put_pixel_safe $img [expr {$cx - $x}] [expr {$cy - $y}] $color $imgw $imgh
    }

    #---------------------------------------------------------------------------
    # Polygon rendering
    #---------------------------------------------------------------------------
    proc render_polygon {img canvas id coords} {
        set fill [$canvas itemcget $id -fill]
        set outline [$canvas itemcget $id -outline]
        if {$outline eq ""} { set outline black }

        set imgw [image width $img]
        set imgh [image height $img]

        # For now, just draw the outline
        set n [llength $coords]
        for {set i 0} {$i < $n} {incr i 2} {
            set x1 [expr {int([lindex $coords $i])}]
            set y1 [expr {int([lindex $coords [expr {$i+1}]])}]
            set x2 [expr {int([lindex $coords [expr {($i+2) % $n}]])}]
            set y2 [expr {int([lindex $coords [expr {($i+3) % $n}]])}]

            if {$outline ne ""} {
                draw_line_bresenham $img $x1 $y1 $x2 $y2 $outline $imgw $imgh 0 {}
            }
        }
    }

    #---------------------------------------------------------------------------
    # Text rendering using bitmap font
    #---------------------------------------------------------------------------
    proc render_text {img canvas id coords scale} {
        variable font_data
        variable font_width
        variable font_height

        lassign $coords tx ty
        set tx [expr {int($tx)}]
        set ty [expr {int($ty)}]

        set text [$canvas itemcget $id -text]
        set fill [$canvas itemcget $id -fill]
        if {$fill eq ""} { set fill black }

        set anchor [$canvas itemcget $id -anchor]
        if {$anchor eq ""} { set anchor center }

        # Get Tk font and estimate scale factor
        set tkfont [$canvas itemcget $id -font]
        set font_scale 1.0
        if {$tkfont ne ""} {
            # Try to get font size
            if {[catch {
                set fsize [font actual $tkfont -size]
                if {$fsize > 0} {
                    set font_scale [expr {$fsize / 12.0}]
                }
            }]} {
                # Fallback: parse font spec
                if {[regexp {(\d+)} $tkfont match size]} {
                    set font_scale [expr {$size / 12.0}]
                }
            }
        }

        # Apply overall scale
        set font_scale [expr {$font_scale * $scale}]
        set char_width [expr {int($font_width * $font_scale)}]
        set char_height [expr {int($font_height * $font_scale)}]

        # Calculate text dimensions
        set text_width [expr {[string length $text] * $char_width}]
        set text_height $char_height

        # Adjust position based on anchor
        switch -glob $anchor {
            n* {
                set ty $ty
                if {[string match "*w" $anchor]} {
                    # nw - keep tx
                } elseif {[string match "*e" $anchor]} {
                    set tx [expr {$tx - $text_width}]
                } else {
                    set tx [expr {$tx - $text_width/2}]
                }
            }
            s* {
                set ty [expr {$ty - $text_height}]
                if {[string match "*w" $anchor]} {
                    # sw - keep tx
                } elseif {[string match "*e" $anchor]} {
                    set tx [expr {$tx - $text_width}]
                } else {
                    set tx [expr {$tx - $text_width/2}]
                }
            }
            e {
                set tx [expr {$tx - $text_width}]
                set ty [expr {$ty - $text_height/2}]
            }
            w {
                # keep tx
                set ty [expr {$ty - $text_height/2}]
            }
            center - c - "" {
                set tx [expr {$tx - $text_width/2}]
                set ty [expr {$ty - $text_height/2}]
            }
        }

        set imgw [image width $img]
        set imgh [image height $img]

        # Render each character
        set cx $tx
        foreach char [split $text ""] {
            set ascii [scan $char %c]

            # Check if we have glyph data for this character
            if {$ascii >= 32 && $ascii <= 126 && [info exists font_data($ascii)]} {
                render_char $img $cx $ty $font_data($ascii) $fill $font_scale $imgw $imgh
            }

            set cx [expr {$cx + $char_width}]
        }
    }

    proc render_char {img x y glyph_data color scale imgw imgh} {
        variable font_width
        variable font_height

        set row 0
        foreach byte_hex $glyph_data {
            set byte [scan $byte_hex %x]

            for {set bit 7} {$bit >= 0} {incr bit -1} {
                if {$byte & (1 << $bit)} {
                    # Pixel is set - draw it (with scaling)
                    set px [expr {int($x + (7 - $bit) * $scale)}]
                    set py [expr {int($y + $row * $scale)}]

                    # Draw scaled pixel (small rectangle)
                    set px2 [expr {int($px + $scale)}]
                    set py2 [expr {int($py + $scale)}]

                    if {$px >= 0 && $py >= 0 && $px2 <= $imgw && $py2 <= $imgh} {
                        catch {$img put $color -to $px $py $px2 $py2}
                    }
                }
            }
            incr row
        }
    }

    #---------------------------------------------------------------------------
    # Utility: Export multiplot to PNG
    #---------------------------------------------------------------------------
    proc export_multiplot {plothandle filename args} {
        # Get the canvas widget from multiplot
        set widget_path [$plothandle getpath]
        set canvas "${widget_path}.f.cf"

        if {![winfo exists $canvas]} {
            error "Cannot find multiplot canvas at $canvas"
        }

        # Export with provided options
        eval export $canvas $filename $args
    }
}

# Package initialization
::CanvasPNG::init_font
