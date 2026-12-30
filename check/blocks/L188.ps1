$cookie = (Get-Content "$env:LOCALAPPDATA\zebra\.cookie" -Raw).Trim()
$basic = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($cookie))
$PSDefaultParameterValues['Invoke-RestMethod:Headers'] = @{ Authorization = "Basic $basic" }
