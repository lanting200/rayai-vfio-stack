$ErrorActionPreference='Stop'
$os=Get-CimInstance Win32_OperatingSystem
Write-Output ('OS={0}, build={1}, bootUTC={2:o}, queryUTC={3:o}' -f $os.Caption,$os.BuildNumber,$os.LastBootUpTime.ToUniversalTime(),[datetime]::UtcNow)
$ds=@(Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'PCI\VEN_10DE*' })
foreach ($d in $ds) {
 $ver=(Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName DEVPKEY_Device_DriverVersion -ErrorAction SilentlyContinue).Data
 Write-Output ('PNP={0} name={1} status={2} code={3} service={4} version={5}' -f $d.InstanceId,$d.FriendlyName,$d.Status,[int]$d.Problem,$d.Service,$ver)
}
Get-CimInstance Win32_VideoController | Where-Object {$_.PNPDeviceID -like 'PCI\VEN_10DE*'} | ForEach-Object {Write-Output ('CIM={0} problem={1} version={2} status={3}' -f $_.Name,$_.ConfigManagerErrorCode,$_.DriverVersion,$_.Status)}
$smi=(Get-Command nvidia-smi.exe -CommandType Application).Source
Write-Output ('SMI_BINARY='+$smi)
$ErrorActionPreference='Continue'
& $smi --query-gpu=name,uuid,pci.bus_id,driver_version,memory.total,pstate,temperature.gpu --format=csv
$rc=$LASTEXITCODE
Write-Output ('NVIDIA_SMI_RC='+$rc)
if ($rc -ne 0) {exit 9}
if ($ds.Count -ne 4 -or @($ds | Where-Object { [int]$_.Problem -ne 0 -or $_.Status -ne 'OK' }).Count -ne 0) {exit 3}
