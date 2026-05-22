param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Args,

    [switch]$AllowScripts,
    [switch]$Yes,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

function Write-Info($Message) {
    Write-Host "[info] $Message" -ForegroundColor Cyan
}

function Write-Warn($Message) {
    Write-Host "[warn] $Message" -ForegroundColor Yellow
}

function Write-Bad($Message) {
    Write-Host "[risk] $Message" -ForegroundColor Red
}

function Invoke-NpmJson($PackageSpec) {
    $json = npm --fetch-timeout=15000 --fetch-retries=1 view $PackageSpec name version description repository maintainers time scripts dependencies dist-tags deprecated --json 2>$null
    if (-not $json) {
        throw "npm no devolvio metadatos para '$PackageSpec'. Revisa el nombre o tu conexion."
    }

    return $json | ConvertFrom-Json
}

function Get-PropertyNames($Object) {
    if ($null -eq $Object) {
        return @()
    }

    return @($Object.PSObject.Properties | ForEach-Object { $_.Name })
}

function Get-PackageRiskReport($PackageSpec) {
    $meta = Invoke-NpmJson $PackageSpec
    if ($meta -is [array]) {
        $meta = $meta[-1]
    }
    $risks = New-Object System.Collections.Generic.List[string]
    $notes = New-Object System.Collections.Generic.List[string]

    if ($meta.deprecated) {
        $risks.Add("El paquete esta DEPRECADO: $($meta.deprecated)") | Out-Null
    }

    $scriptNames = Get-PropertyNames $meta.scripts
    $installScriptNames = @("preinstall", "install", "postinstall", "prepare", "prepublish", "prepublishOnly") |
        Where-Object { $scriptNames -contains $_ }

    if ($installScriptNames.Count -gt 0) {
        $risks.Add("Tiene scripts automaticos: $($installScriptNames -join ', ')") | Out-Null
    }

    $maintainerCount = @($meta.maintainers).Count
    if ($maintainerCount -eq 0) {
        $risks.Add("No muestra maintainers en npm view") | Out-Null
    } elseif ($maintainerCount -eq 1) {
        $notes.Add("Solo aparece 1 maintainer") | Out-Null
    }

    if (-not $meta.repository) {
        $notes.Add("No muestra repositorio") | Out-Null
    }

    $dependencyCount = (Get-PropertyNames $meta.dependencies).Count
    if ($dependencyCount -ge 30) {
        $notes.Add("Tiene muchas dependencias directas: $dependencyCount") | Out-Null
    }

    $version = [string]$meta.version
    $publishedAt = $null
    if ($meta.time -and $version -and $meta.time.PSObject.Properties[$version]) {
        $publishedAt = [datetime]$meta.time.$version
        $ageDays = ((Get-Date) - $publishedAt).TotalDays
        if ($ageDays -lt 14) {
            $risks.Add("La version $version fue publicada hace menos de 14 dias") | Out-Null
        } elseif ($ageDays -lt 45) {
            $notes.Add("La version $version es reciente: $([math]::Round($ageDays, 1)) dias") | Out-Null
        }
    }

    [PSCustomObject]@{
        Name = [string]$meta.name
        Version = $version
        Description = [string]$meta.description
        Maintainers = $maintainerCount
        DependencyCount = $dependencyCount
        Scripts = $scriptNames
        PublishedAt = $publishedAt
        Risks = @($risks)
        Notes = @($notes)
    }
}

if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
    throw "No encuentro npm en PATH."
}

if (-not $Args -or $Args.Count -eq 0) {
    Write-Host "Uso:"
    Write-Host "  .\safe-npm-install.ps1 paquete [otro-paquete] [--save-dev]"
    Write-Host ""
    Write-Host "Opciones del script:"
    Write-Host "  -AllowScripts   Permite scripts de npm durante la instalacion"
    Write-Host "  -Yes            No pregunta confirmacion si no hay riesgos altos"
    Write-Host "  -DryRun         Revisa sin instalar"
    Write-Host ""
    Write-Host "Tambien acepta: --allow-scripts, --yes, --dry-run"
    exit 1
}

$packages = @()
$npmFlags = @()
foreach ($arg in $Args) {
    if ($arg -eq "--allow-scripts") {
        $AllowScripts = $true
    } elseif ($arg -eq "--yes") {
        $Yes = $true
    } elseif ($arg -eq "--dry-run") {
        $DryRun = $true
    } elseif ($arg.StartsWith("-")) {
        $npmFlags += $arg
    } else {
        $packages += $arg
    }
}

if ($packages.Count -eq 0) {
    throw "No veo ningun paquete para instalar."
}

Write-Info "Revisando metadatos de npm..."
$reports = @()
foreach ($pkg in $packages) {
    try {
        $reports += Get-PackageRiskReport $pkg
    } catch {
        Write-Bad $_.Exception.Message
        exit 2
    }
}

$hasRisks = $false
foreach ($report in $reports) {
    Write-Host ""
    Write-Host "$($report.Name)@$($report.Version)" -ForegroundColor White
    if ($report.Description) {
        Write-Host "  $($report.Description)"
    }
    Write-Host "  Maintainers: $($report.Maintainers) | Dependencias directas: $($report.DependencyCount)"
    if ($report.PublishedAt) {
        Write-Host "  Publicado: $($report.PublishedAt.ToString('yyyy-MM-dd HH:mm'))"
    }

    if ($report.Scripts.Count -gt 0) {
        Write-Host "  Scripts: $($report.Scripts -join ', ')"
    } else {
        Write-Host "  Scripts: ninguno declarado"
    }

    foreach ($risk in $report.Risks) {
        $hasRisks = $true
        Write-Bad "  $risk"
    }
    foreach ($note in $report.Notes) {
        Write-Warn "  $note"
    }
}

$installArgs = @("install") + $packages + $npmFlags
if (-not $AllowScripts) {
    $installArgs += "--ignore-scripts"
}

Write-Host ""
Write-Info "Comando preparado: npm $($installArgs -join ' ')"
if (-not $AllowScripts) {
    Write-Warn "Los scripts automaticos se bloquearan con --ignore-scripts."
}

if ($DryRun) {
    Write-Info "Dry run activado: no se instalara nada."
    exit 0
}

if (-not $Yes -or $hasRisks) {
    $answer = Read-Host "Continuar con la instalacion? Escribe SI para confirmar"
    if ($answer -ne "SI") {
        Write-Warn "Instalacion cancelada."
        exit 3
    }
}

& npm @installArgs
exit $LASTEXITCODE
