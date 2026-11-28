[[a b]; [2 3] [5 6]] | where {|row| $row.a > 1 and $row.b > 2} | to json -r
