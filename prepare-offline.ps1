$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

Set-Location $PSScriptRoot
$assets = Join-Path $PSScriptRoot 'offline-assets'
New-Item -ItemType Directory -Force -Path $assets | Out-Null
$id = [Guid]::NewGuid().ToString('N')
$name = "centos7-offline-prepare-$id"
$temp = Join-Path $assets "rootfs-$id.tar"
$containerCreated = $false

function Invoke-Podman {
    & podman @args
    if ($LASTEXITCODE -ne 0) {
        throw "podman failed with exit code $LASTEXITCODE"
    }
}

try {
    Invoke-Podman run --detach --name $name --platform linux/amd64 `
        docker.io/library/rockylinux:8 sleep infinity
    $containerCreated = $true
    Invoke-Podman cp (Join-Path $PSScriptRoot 'crosstool-ng.config') "${name}:/tmp/crosstool-ng.config"
    Invoke-Podman cp (Join-Path $PSScriptRoot 'prepare-offline.sh') "${name}:/tmp/prepare-offline.sh"
    Invoke-Podman exec $name bash -c "sed -i 's/\r$//' /tmp/prepare-offline.sh; bash /tmp/prepare-offline.sh"
    Invoke-Podman export --output $temp $name
    Move-Item -Force $temp (Join-Path $assets 'rootfs.tar')
    Write-Host 'Offline assets are ready: offline-assets/rootfs.tar'
}
finally {
    if (Test-Path -LiteralPath $temp) {
        Remove-Item -LiteralPath $temp -Force
    }
    if ($containerCreated) {
        & podman rm --force $name
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to remove preparation container $name"
        }
    }
}
