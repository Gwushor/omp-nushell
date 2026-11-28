[[name]; [a.csv] [b.txt]] | where not ($in.name | str ends-with ".csv") | to json -r
