(Get-Counter '\Process(zebra-crosslink_v23_win32)\% Processor Time' -SampleInterval 2 -MaxSamples 3).CounterSamples.CookedValue
