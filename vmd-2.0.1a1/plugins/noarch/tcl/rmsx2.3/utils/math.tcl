################################################################################
# Mathematical Utilities Module
################################################################################

namespace eval ::RMSDTK::Math {
    proc range {start end step} {
        set result {}
        for {set i $start} {$i <= $end} {incr i $step} {
            lappend result $i
        }
        return $result
    }

    proc calculate_mean {values} {
        if {[llength $values] == 0} {return 0}
        set sum 0.0
        foreach val $values {
            set sum [expr {$sum + $val}]
        }
        return [expr {$sum / [llength $values]}]
    }

    proc calculate_median {values} {
        set n [llength $values]
        if {$n == 0} {return 0}
        set sorted [lsort -real $values]
        set mid [expr {$n / 2}]
        if {$n % 2 == 0} {
            return [expr {([lindex $sorted [expr {$mid - 1}]] + [lindex $sorted $mid]) / 2.0}]
        } else {
            return [lindex $sorted $mid]
        }
    }

    proc calculate_stddev {values} {
        set n [llength $values]
        if {$n <= 1} {return 0}

        set mean [calculate_mean $values]
        set sumSq 0.0
        foreach val $values {
            set diff [expr {$val - $mean}]
            set sumSq [expr {$sumSq + $diff * $diff}]
        }
        return [expr {sqrt($sumSq / $n)}]
    }

    proc calculate_correlation {data1 data2} {
        set n [llength $data1]
        if {$n != [llength $data2]} {
            return 0
        }

        set mean1 [calculate_mean $data1]
        set mean2 [calculate_mean $data2]

        set numerator 0.0
        set denom1 0.0
        set denom2 0.0
        foreach v1 $data1 v2 $data2 {
            set diff1 [expr {$v1 - $mean1}]
            set diff2 [expr {$v2 - $mean2}]
            set numerator [expr {$numerator + $diff1 * $diff2}]
            set denom1 [expr {$denom1 + $diff1 * $diff1}]
            set denom2 [expr {$denom2 + $diff2 * $diff2}]
        }

        if {$denom1 == 0 || $denom2 == 0} {
            return 0
        }

        return [expr {$numerator / sqrt($denom1 * $denom2)}]
    }

    proc find_min_max {values} {
        if {[llength $values] == 0} {
            return [list 0 0]
        }
        set sorted [lsort -real $values]
        return [list [lindex $sorted 0] [lindex $sorted end]]
    }

    proc find_min {values} {
        if {[llength $values] == 0} {
            return 0
        }
        set sorted [lsort -real $values]
        return [lindex $sorted 0]
    }

    proc find_max {values} {
        if {[llength $values] == 0} {
            return 0
        }
        set sorted [lsort -real $values]
        return [lindex $sorted end]
    }
}
