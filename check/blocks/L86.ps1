$expected = "61882fc610d81357dab6318f4b361c3055b6578a4b626a84472e06d811b7f33c"
$actual = (Get-FileHash .\zebra-crosslink_v23_win32.exe -Algorithm SHA256).Hash.ToLower()
if ($actual -eq $expected) { "OK" } else { "MISMATCH" }
