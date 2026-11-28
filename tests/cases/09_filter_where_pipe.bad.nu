[[name]; [a.csv] [b.txt]] | where name | str ends-with ".csv" | to json -r
