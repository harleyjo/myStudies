$ErrorActionPreference = "Stop"

$apiKey = $env:OPENROUTER_API_KEY
$model = $env:OPENROUTER_MODEL
$clerkPublishableKey = $env:NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY
$clerkSecretKey = $env:CLERK_SECRET_KEY

if ([string]::IsNullOrWhiteSpace($apiKey) -or $apiKey.StartsWith("op://")) {
    throw "OPENROUTER_API_KEY is missing or unresolved. Start the server with 1Password CLI."
}
if ([string]::IsNullOrWhiteSpace($model)) {
    throw "OPENROUTER_MODEL is required."
}
if ([string]::IsNullOrWhiteSpace($clerkPublishableKey) -or [string]::IsNullOrWhiteSpace($clerkSecretKey) -or $clerkSecretKey.StartsWith("op://")) {
    throw "NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY and CLERK_SECRET_KEY are required. Start the server with 1Password CLI."
}
if ($clerkPublishableKey -notmatch '^pk_(test|live)_([A-Za-z0-9+/_=-]+)$') {
    throw "NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY is not a valid Clerk publishable key."
}

$encodedClerkDomain = $Matches[2].Replace('-', '+').Replace('_', '/')
switch ($encodedClerkDomain.Length % 4) {
    1 { throw "NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY contains an invalid frontend domain." }
    2 { $encodedClerkDomain += "==" }
    3 { $encodedClerkDomain += "=" }
}
try {
    $clerkDomain = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encodedClerkDomain)).TrimEnd('$')
}
catch {
    throw "NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY contains an invalid frontend domain."
}
if ($clerkDomain -notmatch '^[A-Za-z0-9.-]+$') {
    throw "NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY contains an invalid frontend domain."
}
$clerkIssuer = "https://$clerkDomain"

$apiKey = $apiKey.Trim()
$model = $model.Trim()
$clerkSecretKey = $clerkSecretKey.Trim()

$port = 8000
if (-not [string]::IsNullOrWhiteSpace($env:PORT)) {
    if (-not [int]::TryParse($env:PORT, [ref]$port) -or $port -lt 1 -or $port -gt 65535) {
        throw "PORT must be a valid TCP port."
    }
}

$publicOrigin = $env:PUBLIC_ORIGIN
if ([string]::IsNullOrWhiteSpace($publicOrigin)) {
    $publicOrigin = "http://127.0.0.1:$port"
}
[System.Uri]$publicUri = $null
$publicOriginIsValid = [System.Uri]::TryCreate($publicOrigin.Trim(), [System.UriKind]::Absolute, [ref]$publicUri)
if (-not $publicOriginIsValid) {
    throw "PUBLIC_ORIGIN must be an HTTPS origin, or an HTTP loopback origin for local development."
}
$invalidPublicOrigin = (
    $publicUri.Scheme -notin @("http", "https") -or
    $publicUri.AbsolutePath -ne "/" -or
    -not [string]::IsNullOrEmpty($publicUri.Query) -or
    -not [string]::IsNullOrEmpty($publicUri.Fragment) -or
    -not [string]::IsNullOrEmpty($publicUri.UserInfo) -or
    ($publicUri.Scheme -eq "http" -and -not $publicUri.IsLoopback)
)
if ($invalidPublicOrigin) {
    throw "PUBLIC_ORIGIN must be an HTTPS origin, or an HTTP loopback origin for local development."
}
$publicOrigin = $publicUri.GetLeftPart([System.UriPartial]::Authority)

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$indexPath = Join-Path $root "index.html"
$logoPath = Join-Path (Join-Path $root "assets") "suffolk-new-college-mark.svg"
if (-not (Test-Path -LiteralPath $indexPath -PathType Leaf)) {
    throw "index.html was not found beside server.ps1."
}
if (-not (Test-Path -LiteralPath $logoPath -PathType Leaf)) {
    throw "The Suffolk New College logo was not found at assets\suffolk-new-college-mark.svg."
}

try {
    Add-Type -Path (Join-Path $root "ClerkJwtVerifier.cs")
}
catch {
    throw "The Clerk JWT verifier could not be loaded."
}

function ConvertFrom-Base64Url {
    param([string]$Value)

    $base64 = $Value.Replace('-', '+').Replace('_', '/')
    switch ($base64.Length % 4) {
        1 { throw "Invalid base64url value." }
        2 { $base64 += "==" }
        3 { $base64 += "=" }
    }
    return ,([Convert]::FromBase64String($base64))
}

function Update-ClerkSigningKeys {
    try {
        $jwks = Invoke-RestMethod `
            -Uri "https://api.clerk.com/v1/jwks" `
            -Headers @{ Authorization = "Bearer $clerkSecretKey" } `
            -TimeoutSec 15
    }
    catch {
        $statusCode = $null
        if ($_.Exception.Response) {
            $statusCode = [int]$_.Exception.Response.StatusCode
        }
        if ($null -ne $statusCode) {
            throw "Clerk signing-key request failed with HTTP $statusCode. Check CLERK_SECRET_KEY."
        }
        throw "Clerk signing keys could not be reached. Check the network and CLERK_SECRET_KEY."
    }

    $keys = @($jwks.keys | Where-Object { $_.kty -eq "RSA" -and $_.alg -eq "RS256" -and $_.kid -and $_.n -and $_.e })
    if ($keys.Count -eq 0) {
        throw "Clerk did not return any usable RS256 signing keys."
    }
    $script:clerkSigningKeys = $keys
    $script:clerkSigningKeysExpireAt = [DateTimeOffset]::UtcNow.AddHours(1)
}

function Get-ClerkSigningKey {
    param([string]$KeyId)

    if ($null -eq $script:clerkSigningKeys -or [DateTimeOffset]::UtcNow -ge $script:clerkSigningKeysExpireAt) {
        Update-ClerkSigningKeys
    }
    $key = $script:clerkSigningKeys | Where-Object { $_.kid -eq $KeyId } | Select-Object -First 1
    if ($null -eq $key) {
        Update-ClerkSigningKeys
        $key = $script:clerkSigningKeys | Where-Object { $_.kid -eq $KeyId } | Select-Object -First 1
    }
    return $key
}

function Get-ClerkSessionClaims {
    param(
        [string]$Token,
        [string]$RequestOrigin
    )

    if ([string]::IsNullOrWhiteSpace($Token) -or $Token.Length -gt 16384) {
        return $null
    }

    $parts = $Token.Split('.')
    if ($parts.Length -ne 3) {
        return $null
    }

    try {
        $headerJson = [System.Text.Encoding]::UTF8.GetString((ConvertFrom-Base64Url $parts[0]))
        $payloadJson = [System.Text.Encoding]::UTF8.GetString((ConvertFrom-Base64Url $parts[1]))
        $header = ConvertFrom-Json -InputObject $headerJson
        $claims = ConvertFrom-Json -InputObject $payloadJson
    }
    catch {
        return $null
    }
    if ($header.alg -ne "RS256" -or [string]::IsNullOrWhiteSpace($header.kid)) {
        return $null
    }
    $key = Get-ClerkSigningKey -KeyId $header.kid
    if ($null -eq $key) {
        return $null
    }

    try {
        $modulus = ConvertFrom-Base64Url $key.n
        $exponent = ConvertFrom-Base64Url $key.e
        if (-not [ClerkJwtVerifier]::VerifyRs256("$($parts[0]).$($parts[1])", $parts[2], $modulus, $exponent)) {
            return $null
        }

        $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        if ($null -eq $claims.exp -or [long]$claims.exp -le $now) {
            return $null
        }
        if ($null -ne $claims.nbf -and [long]$claims.nbf -gt ($now + 30)) {
            return $null
        }
        if ($claims.iss -ne $clerkIssuer -or [string]::IsNullOrWhiteSpace($claims.sub)) {
            return $null
        }
        if ([string]::IsNullOrWhiteSpace($claims.azp) -or $claims.azp -ne $RequestOrigin) {
            return $null
        }
        if ($claims.sts -eq "pending") {
            return $null
        }
        return $claims
    }
    catch {
        return $null
    }
}

function Get-StudentProfile {
    param([string]$UserId)

    $now = [DateTimeOffset]::UtcNow
    if ($script:studentProfiles.ContainsKey($UserId) -and $script:studentProfiles[$UserId].expiresAt -gt $now) {
        return $script:studentProfiles[$UserId].profile
    }

    try {
        $user = Invoke-RestMethod `
            -Uri ("https://api.clerk.com/v1/users/" + [Uri]::EscapeDataString($UserId)) `
            -Headers @{ Authorization = "Bearer $clerkSecretKey" } `
            -TimeoutSec 15
    }
    catch {
        throw "Clerk could not verify the signed-in user."
    }

    $allowedProvider = @(
        $user.external_accounts |
            Where-Object { $_.provider -in @("google", "microsoft", "oauth_google", "oauth_microsoft") }
    ).Count -gt 0
    $schoolEmails = @($user.email_addresses |
        Where-Object {
            $_.verification.status -eq "verified" -and
            $_.email_address -match '^[^@\s]+@(suffolk\.ac\.uk|gapps\.suffolk\.ac\.uk)$'
        })
    $schoolEmail = $schoolEmails |
        Where-Object { $_.id -eq $user.primary_email_address_id } |
        Select-Object -First 1
    if ($null -eq $schoolEmail) {
        $schoolEmail = $schoolEmails | Select-Object -First 1
    }

    $profile = $null
    if ($allowedProvider -and $null -ne $schoolEmail -and
        $schoolEmail.email_address -match '^(?<username>[^@\s]+)@(suffolk\.ac\.uk|gapps\.suffolk\.ac\.uk)$') {
        $username = $Matches.username
        $displayParts = @()
        if (-not [string]::IsNullOrWhiteSpace($user.first_name)) {
            $displayParts += [string]$user.first_name
        }
        if (-not [string]::IsNullOrWhiteSpace($user.last_name)) {
            $displayParts += [string]$user.last_name
        }
        $displayName = $displayParts -join " "
        $profile = @{
            username = $username
            displayName = $displayName
        }
    }

    $script:studentProfiles[$UserId] = @{
        profile = $profile
        expiresAt = $now.AddMinutes(1)
    }
    return $profile
}

function Get-MockTutorReply {
    $replies = @(
        "Try breaking your task into smaller steps, then choose one short action to start with.",
        "A quick checklist can help. Write down what is due first, then pick one item to work on for 15 minutes.",
        "If you feel stuck, write down what you already understand and the specific part you want help with.",
        "Set a small goal for your next study session. Finishing one manageable step is a good start.",
        "Try taking a short break, then come back and focus on the next thing you can control."
    )
    return (Get-Random -InputObject $replies)
}

function Send-JsonResponse {
    param(
        [System.Net.HttpListenerContext]$Context,
        [int]$StatusCode,
        [object]$Payload
    )

    $json = ConvertTo-Json -InputObject $Payload -Compress -Depth 8
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $Context.Response.StatusCode = $StatusCode
    $Context.Response.ContentType = "application/json; charset=utf-8"
    $Context.Response.ContentLength64 = $bytes.Length
    $Context.Response.Headers["Cache-Control"] = "no-store"
    $Context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $Context.Response.Close()
}

$script:clerkSigningKeys = $null
$script:clerkSigningKeysExpireAt = [DateTimeOffset]::MinValue
$script:studentProfiles = @{}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Update-ClerkSigningKeys

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://127.0.0.1:$port/")
$listener.Start()
$requestTimes = @{}
Write-Host "Student hub is running at http://127.0.0.1:$port/"
Write-Host "Clerk authorized origin: $publicOrigin"
Write-Host "Press Ctrl+C to stop the local server."

try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()

        try {
            $request = $context.Request
            $response = $context.Response
            $response.Headers["X-Content-Type-Options"] = "nosniff"
            $response.Headers["Referrer-Policy"] = "no-referrer"
            $clerkOrigin = "https://$clerkDomain"
            $response.Headers["Content-Security-Policy"] = "default-src 'self'; script-src 'self' 'unsafe-inline' $clerkOrigin https://challenges.cloudflare.com https://*.protect.clerk.com; worker-src 'self' blob: $clerkOrigin; style-src 'self' 'unsafe-inline' $clerkOrigin; connect-src 'self' $clerkOrigin https://clerk-telemetry.com https://challenges.cloudflare.com https://*.protect.clerk.com:*; img-src 'self' data: $clerkOrigin https://img.clerk.com; font-src 'self' $clerkOrigin; frame-src $clerkOrigin https://challenges.cloudflare.com https://*.protect.clerk.com; object-src 'none'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'"
            $response.Headers["Cache-Control"] = "no-store"

            if ($request.HttpMethod -eq "GET" -and $request.Url.AbsolutePath -eq "/api/config") {
                Send-JsonResponse -Context $context -StatusCode 200 -Payload @{
                    publishableKey = $clerkPublishableKey
                    clerkDomain = $clerkDomain
                }
                continue
            }

            if ($request.Url.AbsolutePath -eq "/api/session") {
                if ($request.HttpMethod -ne "GET") {
                    Send-JsonResponse -Context $context -StatusCode 405 -Payload @{ error = "Method not allowed." }
                    continue
                }

                $authorization = $request.Headers["Authorization"]
                if ($authorization -notmatch '^Bearer\s+(.+)$') {
                    Send-JsonResponse -Context $context -StatusCode 401 -Payload @{ error = "Sign in to continue." }
                    continue
                }
                $claims = Get-ClerkSessionClaims -Token $Matches[1].Trim() -RequestOrigin $publicOrigin
                if ($null -eq $claims) {
                    Send-JsonResponse -Context $context -StatusCode 401 -Payload @{ error = "Your sign-in session is invalid or expired. Please sign in again." }
                    continue
                }
                try {
                    $studentProfile = Get-StudentProfile -UserId $claims.sub
                }
                catch {
                    Write-Warning "Clerk could not verify the signed-in user."
                    Send-JsonResponse -Context $context -StatusCode 502 -Payload @{ error = "Your school account could not be verified right now. Please try again." }
                    continue
                }
                if ($null -eq $studentProfile) {
                    Send-JsonResponse -Context $context -StatusCode 403 -Payload @{ error = "Use a Google or Microsoft account with a verified @suffolk.ac.uk or @gapps.suffolk.ac.uk email address." }
                    continue
                }
                Send-JsonResponse -Context $context -StatusCode 200 -Payload $studentProfile
                continue
            }

            if ($request.HttpMethod -eq "GET" -and ($request.Url.AbsolutePath -eq "/" -or $request.Url.AbsolutePath -eq "/index.html")) {
                $bytes = [System.IO.File]::ReadAllBytes($indexPath)
                $response.ContentType = "text/html; charset=utf-8"
                $response.ContentLength64 = $bytes.Length
                $response.OutputStream.Write($bytes, 0, $bytes.Length)
                $response.Close()
                continue
            }

            if ($request.HttpMethod -eq "GET" -and $request.Url.AbsolutePath -eq "/assets/suffolk-new-college-mark.svg") {
                $bytes = [System.IO.File]::ReadAllBytes($logoPath)
                $response.ContentType = "image/svg+xml; charset=utf-8"
                $response.ContentLength64 = $bytes.Length
                $response.OutputStream.Write($bytes, 0, $bytes.Length)
                $response.Close()
                continue
            }

            if ($request.Url.AbsolutePath -ne "/api/chat") {
                Send-JsonResponse -Context $context -StatusCode 404 -Payload @{ error = "Not found." }
                continue
            }

            if ($request.HttpMethod -ne "POST") {
                Send-JsonResponse -Context $context -StatusCode 405 -Payload @{ error = "Method not allowed." }
                continue
            }

            $authorization = $request.Headers["Authorization"]
            if ($authorization -notmatch '^Bearer\s+(.+)$') {
                Send-JsonResponse -Context $context -StatusCode 401 -Payload @{ error = "Sign in to use the virtual tutor." }
                continue
            }
            $claims = Get-ClerkSessionClaims -Token $Matches[1].Trim() -RequestOrigin $publicOrigin
            if ($null -eq $claims) {
                Send-JsonResponse -Context $context -StatusCode 401 -Payload @{ error = "Your sign-in session is invalid or expired. Please sign in again." }
                continue
            }
            try {
                $studentProfile = Get-StudentProfile -UserId $claims.sub
            }
            catch {
                Write-Warning "Clerk could not verify the signed-in user."
                Send-JsonResponse -Context $context -StatusCode 502 -Payload @{ error = "Your school account could not be verified right now. Please try again." }
                continue
            }
            if ($null -eq $studentProfile) {
                Send-JsonResponse -Context $context -StatusCode 403 -Payload @{ error = "Use a Google or Microsoft account with a verified @suffolk.ac.uk or @gapps.suffolk.ac.uk email address." }
                continue
            }

            if ($request.ContentType -notlike "application/json*" -or $request.ContentLength64 -le 0 -or $request.ContentLength64 -gt 32768) {
                Send-JsonResponse -Context $context -StatusCode 400 -Payload @{ error = "Send a JSON conversation under 32 KB." }
                continue
            }

            $clientAddress = $claims.sub
            $now = [DateTimeOffset]::UtcNow
            $windowStart = $now.AddMinutes(-1)
            $recentRequests = @()
            if ($requestTimes.ContainsKey($clientAddress)) {
                $recentRequests = @($requestTimes[$clientAddress] | Where-Object { $_ -gt $windowStart })
            }
            if ($recentRequests.Count -ge 20) {
                Send-JsonResponse -Context $context -StatusCode 429 -Payload @{ error = "Too many messages. Please wait a minute and try again." }
                continue
            }
            $requestTimes[$clientAddress] = @($recentRequests) + @($now)

            try {
                $reader = New-Object System.IO.StreamReader($request.InputStream, $request.ContentEncoding)
                $body = $reader.ReadToEnd()
                $reader.Dispose()
                $payload = ConvertFrom-Json -InputObject $body
            }
            catch {
                Send-JsonResponse -Context $context -StatusCode 400 -Payload @{ error = "The chat request was not valid JSON." }
                continue
            }

            if ($null -eq $payload.messages -or $payload.messages -isnot [System.Array] -or $payload.messages.Count -lt 1 -or $payload.messages.Count -gt 20) {
                Send-JsonResponse -Context $context -StatusCode 400 -Payload @{ error = "Send between 1 and 20 chat messages." }
                continue
            }

            $chatMessages = @(
                @{
                    role = "system"
                    content = "You are a supportive study assistant for college students. Be clear, encouraging, and practical. Help students break assignments into manageable steps. You are not a college staff member and must not imply that you are. For personal, wellbeing, safeguarding, or urgent concerns, encourage the student to contact their tutor or Student Services; for immediate danger, encourage contacting emergency services or a trusted adult."
                }
            )
            $validMessages = $true
            foreach ($message in $payload.messages) {
                if ($null -eq $message -or $message.role -notin @("user", "assistant") -or $message.content -isnot [string] -or [string]::IsNullOrWhiteSpace($message.content) -or $message.content.Length -gt 1500) {
                    $validMessages = $false
                    break
                }
                $chatMessages += @{
                    role = $message.role
                    content = $message.content
                }
            }
            if (-not $validMessages) {
                Send-JsonResponse -Context $context -StatusCode 400 -Payload @{ error = "Each message must be text under 1,500 characters." }
                continue
            }

            $openRouterBody = @{
                model = $model
                models = @(
                    "google/gemma-4-26b-a4b-it:free",
                    "nvidia/nemotron-3.5-lightning:free"
                )
                messages = $chatMessages
                temperature = 0.4
                max_tokens = 600
            } | ConvertTo-Json -Compress -Depth 8

            try {
                $result = Invoke-RestMethod `
                    -Uri "https://openrouter.ai/api/v1/chat/completions" `
                    -Method Post `
                    -Headers @{
                        Authorization = "Bearer $apiKey"
                        "HTTP-Referer" = $publicOrigin
                        "X-Title" = "Suffolk Student Hub"
                    } `
                    -ContentType "application/json; charset=utf-8" `
                    -Body $openRouterBody `
                    -TimeoutSec 45

                $answer = $result.choices[0].message.content
                if ($answer -isnot [string] -or [string]::IsNullOrWhiteSpace($answer)) {
                    throw "The tutor returned an empty response."
                }
                Send-JsonResponse -Context $context -StatusCode 200 -Payload @{ reply = $answer }
            }
            catch {
                $upstreamStatus = $null
                if ($_.Exception.Response) {
                    $upstreamStatus = [int]$_.Exception.Response.StatusCode
                    Write-Warning "OpenRouter returned HTTP $upstreamStatus."
                }
                else {
                    Write-Warning "OpenRouter request failed before receiving an HTTP response."
                }

                $mockReason = if ($upstreamStatus -eq 429) { "rate_limit" } else { "provider_error" }
                Send-JsonResponse -Context $context -StatusCode 200 -Payload @{
                    reply = Get-MockTutorReply
                    mock = $true
                    mockReason = $mockReason
                }
            }
        }
        catch {
            Write-Warning "A request failed. Request content and credentials were not logged."
            try {
                Send-JsonResponse -Context $context -StatusCode 500 -Payload @{ error = "The server could not complete that request. Please try again." }
            }
            catch {
                if ($context.Response.OutputStream) {
                    $context.Response.Close()
                }
            }
        }
    }
}
finally {
    $listener.Stop()
    $listener.Close()
}
