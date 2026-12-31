<#
.SYNOPSIS
  Operator helper for the QA deployment. Secret values are never printed.
.EXAMPLE
  .\infra\scripts\qa-ops.ps1 -Action InitSecrets
  .\infra\scripts\qa-ops.ps1 -Action PublishBundle -Service identity-service -Tag qa-3157155 -Bucket my-bucket
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('InitSecrets', 'BootstrapInventoryDb', 'PublishBundle', 'SetEndpoints', 'BootstrapKeycloak', 'Smoke')]
    [string]$Action,
    [ValidateSet('identity-service', 'catalog-service', 'config-service', 'inventory-service', 'order-service')][string]$Service,
    [string]$Tag,
    [string]$Bucket,
    [switch]$WithE2EClient,
    [string]$Prefix = 'omnisync-qa',
    [string]$Region = 'us-east-1'
)

$ErrorActionPreference = 'Stop'
if (Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue) {
    $PSNativeCommandUseErrorActionPreference = $false
}
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$stack = Join-Path $root 'infra\terraform\stacks\qa_services'
$env:PATH += ';C:\Program Files\Amazon\SessionManagerPlugin\bin'

function Invoke-Aws {
    $output = & aws @args
    if ($LASTEXITCODE -ne 0) { throw "aws $($args[0]) $($args[1]) failed" }
    return $output
}

function Get-SecretMap([string]$id) {
    $map = [ordered]@{}
    $previousErrorActionPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $json = & aws secretsmanager get-secret-value --region $Region --secret-id $id --query SecretString --output text 2>$null
    } finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    if ($LASTEXITCODE -eq 0 -and $json) {
        ($json | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $map[$_.Name] = $_.Value }
    }
    return $map
}

function Set-SecretMap([string]$id, $map) {
    $file = Join-Path $env:TEMP ("omnisync-secret-" + [guid]::NewGuid().ToString('N') + '.json')
    try {
        [IO.File]::WriteAllText($file, ($map | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding $false))
        Invoke-Aws secretsmanager put-secret-value --region $Region --secret-id $id --secret-string "file://$file" --query VersionId --output text | Out-Null
    } finally {
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
    }
}

function New-RandomSecret {
    $bytes = New-Object byte[] 32
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    return (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Set-IfMissing($map, [string]$key, $value) {
    if (-not $map.Contains($key) -or [string]::IsNullOrEmpty([string]$map[$key])) { $map[$key] = $value }
}

function Get-StackOutputs {
    $json = & terraform "-chdir=$stack" output -json
    if ($LASTEXITCODE -ne 0) { throw 'Could not read the qa_services outputs; apply the stack first.' }
    return $json | ConvertFrom-Json
}

switch ($Action) {
    'InitSecrets' {
        $identity = Get-SecretMap "$Prefix/identity-service"
        $catalog = Get-SecretMap "$Prefix/catalog-service"
        $config = Get-SecretMap "$Prefix/config-service"
        $inventory = Get-SecretMap "$Prefix/inventory-service"
        $keycloak = Get-SecretMap "$Prefix/keycloak"
        if (-not $identity.Contains('DB_PASSWORD') -or -not $keycloak.Contains('DB_PASSWORD')) {
            throw 'The database credentials are missing; complete the PostgreSQL steps first.'
        }

        $internalKey = if ($identity.Contains('INTERNAL_API_KEY')) { $identity['INTERNAL_API_KEY'] } else { New-RandomSecret }
        Set-IfMissing $identity 'INTERNAL_API_KEY' $internalKey
        Set-IfMissing $identity 'KEYCLOAK_ADMIN_CLIENT_SECRET' (New-RandomSecret)
        Set-IfMissing $identity 'IDENTITY_JWT_AUDIENCE' 'omnisync-identity'
        Set-IfMissing $identity 'KEYCLOAK_REALM' 'omnisync'
        Set-IfMissing $identity 'KEYCLOAK_ADMIN_CLIENT_ID' 'identity-service'
        Set-IfMissing $identity 'KEYCLOAK_ISSUER_URI' 'https://pending.invalid/realms/omnisync'
        Set-IfMissing $identity 'KEYCLOAK_SERVER_URL' 'http://pending.invalid'

        Set-IfMissing $catalog 'INTERNAL_API_KEY' $internalKey
        Set-IfMissing $catalog 'CATALOG_JWT_AUDIENCE' 'omnisync-catalog'
        Set-IfMissing $catalog 'KEYCLOAK_ISSUER_URI' 'https://pending.invalid/realms/omnisync'
        Set-IfMissing $catalog 'IDENTITY_SERVICE_BASE_URL' 'http://pending.invalid'
        $mongoUriPattern = '^mongodb(\+srv)?://[^/\s]+/[^/?\s]+(\?.*)?$'
        if (-not $catalog.Contains('MONGODB_ATLAS_URI') -or [string]$catalog['MONGODB_ATLAS_URI'] -notmatch $mongoUriPattern) {
            $secure = Read-Host 'MongoDB Atlas connection string including database name (input is hidden)' -AsSecureString
            $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
            try { $uri = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer) }
            finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
            if ($uri -notmatch $mongoUriPattern) { throw 'The MongoDB connection string must include a database name after the host.' }
            $catalog['MONGODB_ATLAS_URI'] = $uri
        }

        Set-IfMissing $config 'INTERNAL_API_KEY' $internalKey
        Set-IfMissing $config 'CONFIG_JWT_AUDIENCE' 'omnisync-config'
        Set-IfMissing $config 'CONFIG_TABLE_NAME' "$Prefix-config"
        Set-IfMissing $config 'KEYCLOAK_ISSUER_URI' 'https://pending.invalid/realms/omnisync'
        Set-IfMissing $config 'IDENTITY_SERVICE_BASE_URL' 'http://pending.invalid'

        Set-IfMissing $inventory 'INTERNAL_API_KEY' $internalKey
        Set-IfMissing $inventory 'INVENTORY_JWT_AUDIENCE' 'omnisync-inventory'
        Set-IfMissing $inventory 'KEYCLOAK_ISSUER_URI' 'https://pending.invalid/realms/omnisync'
        Set-IfMissing $inventory 'IDENTITY_SERVICE_BASE_URL' 'http://pending.invalid'

        Set-IfMissing $keycloak 'KEYCLOAK_ADMIN_USERNAME' 'kcadmin'
        Set-IfMissing $keycloak 'KEYCLOAK_ADMIN_PASSWORD' (New-RandomSecret)
        Set-IfMissing $keycloak 'QA_PLATFORM_ADMIN_PASSWORD' (New-RandomSecret)

        Set-SecretMap "$Prefix/identity-service" $identity
        Set-SecretMap "$Prefix/catalog-service" $catalog
        Set-SecretMap "$Prefix/config-service" $config
        Set-SecretMap "$Prefix/inventory-service" $inventory
        Set-SecretMap "$Prefix/keycloak" $keycloak
        Write-Output 'Secrets updated (values not shown).'
    }

    'BootstrapInventoryDb' {
        $database = Join-Path $root 'infra\terraform\modules\mariadb_private'
        $address = & terraform "-chdir=$database" output -raw address
        $masterArn = & terraform "-chdir=$database" output -raw master_secret_arn
        $node = & terraform "-chdir=$(Join-Path $root 'infra\terraform\modules\session_access')" output -raw instance_id
        if ($LASTEXITCODE -ne 0 -or $node -notmatch '^i-[a-f0-9]+$' -or -not $address -or -not $masterArn) {
            throw 'Could not read the MariaDB or access node outputs.'
        }
        $body = (Get-Content -Raw (Join-Path $root 'infra\scripts\inventory-db-bootstrap.sh')) -replace "`r", ''
        $exports = "export AWS_REGION=$Region DB_HOST=$address MASTER_SECRET_ARN=$masterArn SERVICE_SECRET_ID=$Prefix/inventory-service"
        $file = Join-Path $env:TEMP ("omnisync-ssm-" + [guid]::NewGuid().ToString('N') + '.json')
        try {
            [IO.File]::WriteAllText($file, (@{ commands = @($exports, $body) } | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding $false))
            $id = Invoke-Aws ssm send-command --region $Region --instance-ids $node --document-name AWS-RunShellScript --parameters "file://$file" --query Command.CommandId --output text
        } finally {
            Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
        }
        $status = 'InProgress'
        for ($i = 0; $i -lt 60 -and $status -in 'Pending', 'InProgress', 'Delayed'; $i++) {
            Start-Sleep -Seconds 5
            $status = Invoke-Aws ssm get-command-invocation --region $Region --command-id $id --instance-id $node --query Status --output text
        }
        Invoke-Aws ssm get-command-invocation --region $Region --command-id $id --instance-id $node --query '[StandardOutputContent,StandardErrorContent]' --output text
        if ($status -ne 'Success') { throw "Inventory database bootstrap finished with status $status." }
    }

    'PublishBundle' {
        if (-not $Service -or -not $Tag -or -not $Bucket) { throw '-Service, -Tag and -Bucket are required.' }
        $account = Invoke-Aws sts get-caller-identity --query Account --output text
        $digest = Invoke-Aws ecr describe-images --region $Region --repository-name "$Prefix/$Service" --image-ids "imageTag=$Tag" --query 'imageDetails[0].imageDigest' --output text
        if ($digest -notmatch '^sha256:[a-f0-9]{64}$') { throw 'Could not resolve the image digest.' }
        $image = "$account.dkr.ecr.$Region.amazonaws.com/$Prefix/$Service@$digest"

        $work = Join-Path $env:TEMP ("omnisync-bundle-" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $work | Out-Null
        try {
            & node (Join-Path $root 'infra\beanstalk\create-dockerrun.mjs') $Service $image $work --no-platform
            if ($LASTEXITCODE -ne 0) { throw 'Could not create the Dockerrun file.' }
            $zip = Join-Path $env:TEMP "$Service-$Tag.zip"
            Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
            Compress-Archive -Path (Join-Path $work 'Dockerrun.aws.json') -DestinationPath $zip
            $previousErrorActionPreference = $ErrorActionPreference
            try {
                $ErrorActionPreference = 'Continue'
                & aws s3api head-bucket --bucket $Bucket 2>$null
            } finally {
                $ErrorActionPreference = $previousErrorActionPreference
            }
            if ($LASTEXITCODE -ne 0) {
                Invoke-Aws s3api create-bucket --bucket $Bucket --region $Region | Out-Null
                Invoke-Aws s3api put-public-access-block --bucket $Bucket --public-access-block-configuration 'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true' | Out-Null
            }
            $key = "bundles/$Service/$Tag.zip"
            Invoke-Aws s3 cp $zip "s3://$Bucket/$key" --only-show-errors | Out-Null
            Remove-Item -LiteralPath $zip -Force
            Write-Output "Uploaded s3://$Bucket/$key (image pinned by digest)."
        } finally {
            Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    'SetEndpoints' {
        $outputs = Get-StackOutputs
        $identity = Get-SecretMap "$Prefix/identity-service"
        $catalog = Get-SecretMap "$Prefix/catalog-service"
        $inventory = Get-SecretMap "$Prefix/inventory-service"
        $inventory['KEYCLOAK_ISSUER_URI'] = $outputs.jwt_issuer.value
        $inventory['IDENTITY_SERVICE_BASE_URL'] = $outputs.identity_alb_url.value
        $config = Get-SecretMap "$Prefix/config-service"
        $config['KEYCLOAK_ISSUER_URI'] = $outputs.jwt_issuer.value
        $config['IDENTITY_SERVICE_BASE_URL'] = $outputs.identity_alb_url.value
        $identity['KEYCLOAK_ISSUER_URI'] = $outputs.jwt_issuer.value
        $identity['KEYCLOAK_SERVER_URL'] = $outputs.keycloak_alb_url.value
        $catalog['KEYCLOAK_ISSUER_URI'] = $outputs.jwt_issuer.value
        $catalog['IDENTITY_SERVICE_BASE_URL'] = $outputs.identity_alb_url.value
        Set-SecretMap "$Prefix/identity-service" $identity
        Set-SecretMap "$Prefix/catalog-service" $catalog
        Set-SecretMap "$Prefix/config-service" $config
        Set-SecretMap "$Prefix/inventory-service" $inventory
        foreach ($name in $outputs.environment_names.value.PSObject.Properties.Value) {
            Invoke-Aws elasticbeanstalk restart-app-server --region $Region --environment-name $name | Out-Null
            Write-Output "Restart requested for $name."
        }
    }

    'BootstrapKeycloak' {
        $outputs = Get-StackOutputs
        $node = & terraform "-chdir=$(Join-Path $root 'infra\terraform\modules\session_access')" output -raw instance_id
        if ($LASTEXITCODE -ne 0 -or $node -notmatch '^i-[a-f0-9]+$') { throw 'Could not read the access node.' }
        $albHost = $outputs.keycloak_alb_url.value -replace '^http://', ''
        $session = Start-Process aws -PassThru -WindowStyle Hidden -ArgumentList @(
            'ssm', 'start-session', '--region', $Region, '--target', $node,
            '--document-name', 'AWS-StartPortForwardingSessionToRemoteHost',
            '--parameters', "host=$albHost,portNumber=80,localPortNumber=18080")
        try {
            $ready = $false
            for ($i = 0; $i -lt 90 -and -not $ready; $i++) {
                try { $ready = (Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 'http://localhost:18080/realms/master').StatusCode -eq 200 }
                catch { Start-Sleep -Seconds 5 }
            }
            if (-not $ready) { throw 'Keycloak did not answer through the tunnel within 7 minutes.' }
            $keycloak = Get-SecretMap "$Prefix/keycloak"
            $identity = Get-SecretMap "$Prefix/identity-service"
            $env:KEYCLOAK_URL = 'http://localhost:18080'
            $env:KEYCLOAK_ADMIN_USER = $keycloak['KEYCLOAK_ADMIN_USERNAME']
            $env:KEYCLOAK_ADMIN_PASSWORD = $keycloak['KEYCLOAK_ADMIN_PASSWORD']
            $env:IDENTITY_CLIENT_SECRET = $identity['KEYCLOAK_ADMIN_CLIENT_SECRET']
            $env:PLATFORM_ADMIN_PASSWORD = $keycloak['QA_PLATFORM_ADMIN_PASSWORD']
            if ($WithE2EClient) { $env:QA_E2E_CLIENT = 'true' }
            & node (Join-Path $root 'infra\keycloak\bootstrap-qa-realm.mjs')
            if ($LASTEXITCODE -ne 0) { throw 'Realm bootstrap failed.' }
        } finally {
            Remove-Item Env:KEYCLOAK_ADMIN_PASSWORD, Env:IDENTITY_CLIENT_SECRET, Env:PLATFORM_ADMIN_PASSWORD, Env:QA_E2E_CLIENT -ErrorAction SilentlyContinue
            if ($session -and -not $session.HasExited) { Stop-Process -Id $session.Id }
        }
    }

    'Smoke' {
        $outputs = Get-StackOutputs
        $env:API_URL = $outputs.api_url.value
        $env:QA_ADMIN_PASSWORD = (Get-SecretMap "$Prefix/keycloak")['QA_PLATFORM_ADMIN_PASSWORD']
        try {
            & node (Join-Path $root 'infra\scripts\qa-smoke.mjs')
            if ($LASTEXITCODE -ne 0) { throw 'Smoke test failed.' }
        } finally {
            Remove-Item Env:QA_ADMIN_PASSWORD -ErrorAction SilentlyContinue
        }
    }
}
