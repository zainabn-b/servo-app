# Creates clearly marked, fictional ServO test accounts through Supabase Auth Admin API.
# Password is intentionally shared for classroom testing; it is never written to Postgres.
$ErrorActionPreference = 'Stop'
$seedMarker = 'servo-final-project-v1'
$password = $env:SERVO_DEMO_PASSWORD
$catalogPath = Join-Path $PSScriptRoot '..\supabase\demo\servo_customer_panel_technicians.json'
$technicians = Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json
$projectUrl = $env:SUPABASE_URL
$serviceRoleKey = $env:SUPABASE_SERVICE_ROLE_KEY
$parsedUrl = $null
if ([string]::IsNullOrWhiteSpace($projectUrl) -or
    -not [Uri]::TryCreate($projectUrl.Trim(), [UriKind]::Absolute, [ref]$parsedUrl) -or
    $parsedUrl.Scheme -ne 'https' -or $parsedUrl.AbsolutePath -ne '/') {
  throw 'Set SUPABASE_URL to the intended HTTPS Supabase project URL.'
}
if ([string]::IsNullOrWhiteSpace($serviceRoleKey)) {
  throw 'Set SUPABASE_SERVICE_ROLE_KEY in the operator environment. Never put it in Flutter or source control.'
}
if ([string]::IsNullOrWhiteSpace($password)) {
  throw 'Set SERVO_DEMO_PASSWORD in the operator environment. Never put demo passwords in source control.'
}
$headers = @{ apikey = $serviceRoleKey; Authorization = "Bearer $serviceRoleKey"; 'Content-Type' = 'application/json' }
$baseUrl = $projectUrl.TrimEnd('/')

# Refuse to proceed until the reviewed schema and active Admin reviewer are present.
$null = Invoke-RestMethod -Method Get -Uri "$baseUrl/rest/v1/profiles?select=id,is_test_account&limit=0" -Headers $headers
$admins = @(Invoke-RestMethod -Method Get -Uri "$baseUrl/rest/v1/profiles?role=eq.admin&select=id&limit=1" -Headers $headers)
if ($admins.Count -ne 1) { throw 'An Admin profile is required to approve these test profiles.' }
$adminId = [string]$admins[0].id

$users = @{}
$page = 1
do {
  $response = Invoke-RestMethod -Method Get -Uri "$baseUrl/auth/v1/admin/users?page=$page&per_page=1000" -Headers $headers
  $pageUsers = @($response.users)
  foreach ($user in $pageUsers) { if ($user.email) { $users[$user.email.ToLowerInvariant()] = $user } }
  $page++
} while ($pageUsers.Count -eq 1000)

foreach ($technician in $technicians) {
  $email = "technician$($technician.id)@example.com"
  $old = $users[$email]
  if ($null -ne $old) {
    if ($old.app_metadata.servo_demo_seed -ne $seedMarker -or $old.user_metadata.role -ne 'professional') {
      throw "Refusing to change existing unmarked account $email."
    }
    if ($old.user_metadata.name -ne $technician.name) { throw "Marked account details conflict for $email." }
    $resetBody = @{ password=$password; email_confirm=$true } | ConvertTo-Json -Compress
    $created = Invoke-RestMethod -Method Put -Uri "$baseUrl/auth/v1/admin/users/$($old.id)" -Headers $headers -Body $resetBody
  } else {
    $body = @{
      email = $email; password = $password; email_confirm = $true
      user_metadata = @{ role='professional'; name=$technician.name; whatsapp=$technician.phone; city=$technician.city; area=$technician.area; experience_years=3; skills=@($technician.category); is_test_account=$true }
      app_metadata = @{ servo_demo_seed=$seedMarker }
    } | ConvertTo-Json -Depth 8 -Compress
    $created = Invoke-RestMethod -Method Post -Uri "$baseUrl/auth/v1/admin/users" -Headers $headers -Body $body
  }
  $id = [string]$created.id
  if ($id -notmatch '^[0-9a-fA-F-]{36}$') { throw "Auth did not return a valid user ID for $email." }

  $profileBody = @{ name=$technician.name; whatsapp=$technician.phone; city=$technician.city; area=$technician.area; is_test_account=$true } | ConvertTo-Json -Compress
  $null = Invoke-RestMethod -Method Patch -Uri "$baseUrl/rest/v1/profiles?id=eq.$id" -Headers ($headers + @{ Prefer='return=minimal' }) -Body $profileBody
  $professionalBody = @{ base_price=1500; approval_status='approved'; approval_reviewed_at=(Get-Date).ToUniversalTime().ToString('o'); approval_reviewed_by=$adminId; approval_rejection_reason=$null; experience_years=3; skills=@($technician.category); availability_status='available' } | ConvertTo-Json -Depth 5 -Compress
  $null = Invoke-RestMethod -Method Patch -Uri "$baseUrl/rest/v1/professionals?profile_id=eq.$id" -Headers ($headers + @{ Prefer='return=minimal' }) -Body $professionalBody
  $numberRows = @(Invoke-RestMethod -Method Get -Uri "$baseUrl/rest/v1/professionals?profile_id=eq.$id&select=professional_number,approval_status" -Headers $headers)
  if ($numberRows.Count -ne 1 -or [int]$numberRows[0].professional_number -ne [int]$technician.id -or $numberRows[0].approval_status -ne 'approved') {
    throw "Test profile verification failed for $email; expected approved technician ID $($technician.id)."
  }
  Write-Host "Ready test technician $($technician.id): $email"
}
Write-Host 'Accounts are email-confirmed and approved. Apply seed_customer_panel_services.sql to publish bookable services.'
