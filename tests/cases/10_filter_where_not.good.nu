[[name]; [a.csv] [b.txt]] | where ($in.name | str ends-with ".csv") == false | to json -r
