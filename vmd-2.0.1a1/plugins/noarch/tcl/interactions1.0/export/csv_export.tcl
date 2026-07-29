################################################################################
# CSV Export Module
# Export interaction data to CSV format
################################################################################

namespace eval ::Interactions::Export::CSV {
}

proc ::Interactions::Export::csv_escape {value} {
    # Escape CSV fields: wrap in quotes if contains comma, quote, or newline
    if {[string first "," $value] >= 0 ||
        [string first "\"" $value] >= 0 ||
        [string first "\n" $value] >= 0} {
        set value [string map {"\"" "\"\""} $value]
        return "\"$value\""
    }
    return $value
}

################################################################################
# Table Export
################################################################################

proc ::Interactions::Export::CSV::export_table {filename} {
    set interactions [::Interactions::Data::retrieve interactions]

    if {[llength $interactions] == 0} {
        error "No interaction data to export"
    }

    set fp [open $filename w]

    try {
        # Header
        puts $fp "Type,ResidA,ChainA,ResnameA,ResidB,ChainB,ResnameB,Persistence,ContactType"

        foreach interaction $interactions {
            set type [dict get $interaction type]
            set residA [dict get $interaction residA]
            set chainA [dict get $interaction chainA]
            set resnameA [dict get $interaction resnameA]
            set residB [dict get $interaction residB]
            set chainB [dict get $interaction chainB]
            set resnameB [dict get $interaction resnameB]

            set persistence ""
            if {[dict exists $interaction persistence]} {
                set persistence [dict get $interaction persistence]
            }

            set contact_type ""
            if {[dict exists $interaction contact_type]} {
                set contact_type [dict get $interaction contact_type]
            }

            puts $fp "[::Interactions::Export::csv_escape $type],[::Interactions::Export::csv_escape $residA],[::Interactions::Export::csv_escape $chainA],[::Interactions::Export::csv_escape $resnameA],[::Interactions::Export::csv_escape $residB],[::Interactions::Export::csv_escape $chainB],[::Interactions::Export::csv_escape $resnameB],[::Interactions::Export::csv_escape $persistence],[::Interactions::Export::csv_escape $contact_type]"
        }

    } finally {
        close $fp
    }

    return $filename
}

################################################################################
# Timeline Export
################################################################################

proc ::Interactions::Export::CSV::export_timeline {filename} {
    set hbonds [::Interactions::Data::retrieve timeline_hbonds]
    set salt [::Interactions::Data::retrieve timeline_salt]
    set contacts [::Interactions::Data::retrieve timeline_contacts]

    set n_frames [llength $hbonds]
    if {$n_frames == 0} {
        error "No timeline data to export"
    }

    set fp [open $filename w]

    try {
        # Header
        puts $fp "Frame,H-bonds,Salt_bridges,Contacts,Total"

        for {set i 0} {$i < $n_frames} {incr i} {
            set hb [lindex $hbonds $i]
            set sb [lindex $salt $i]
            set ct [lindex $contacts $i]
            set total [expr {$hb + $sb + $ct}]

            puts $fp "$i,$hb,$sb,$ct,$total"
        }

    } finally {
        close $fp
    }

    return $filename
}

################################################################################
# Heatmap Matrix Export
################################################################################

proc ::Interactions::Export::CSV::export_heatmap {filename} {
    set heatmap_data [::Interactions::Data::retrieve heatmap_data]
    set resinfo_a [::Interactions::Data::retrieve resinfo_a]
    set resinfo_b [::Interactions::Data::retrieve resinfo_b]

    if {[llength $heatmap_data] == 0} {
        error "No heatmap data to export"
    }

    set fp [open $filename w]

    try {
        # Header row with residue B labels
        set header [::Interactions::Export::csv_escape "Residue"]
        foreach label $resinfo_b {
            append header ",[::Interactions::Export::csv_escape $label]"
        }
        puts $fp $header

        # Data rows
        set row_idx 0
        foreach row $heatmap_data {
            set row_label [lindex $resinfo_a $row_idx]
            set line [::Interactions::Export::csv_escape $row_label]

            foreach val $row {
                append line ",[::Interactions::Export::csv_escape [format %.1f $val]]"
            }
            puts $fp $line

            incr row_idx
        }

    } finally {
        close $fp
    }

    return $filename
}

puts "Interactions::Export::CSV module loaded"
