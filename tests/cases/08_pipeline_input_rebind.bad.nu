[[a b]; [2 3] [5 6]] | where ($in.a > 1) and ($in.b > 2) | to json -r
