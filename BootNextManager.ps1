<#
.SYNOPSIS
    One-Click Boot Switcher — UEFI or Legacy, fully automated
.DESCRIPTION
    Two buttons: "Boot UEFI" / "Boot Legacy". Click → auto-detect → set BootNext → reboot.
    Self-elevates to Administrator. Zero manual steps.
.NOTES
    powershell -ExecutionPolicy Bypass -File BootNextManager.ps1
#>

# ── Self-Elevate ───────────────────────────────────────────────────────
if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell -Verb RunAs -ArgumentList "-ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# ── Scan firmware entries ──────────────────────────────────────────────
function Scan-BootEntries {
    $raw = & bcdedit /enum firmware 2>&1
    if ($LASTEXITCODE -ne 0) { return @() }

    $entries = @()
    $rawText = $raw -join "`n"
    $blocks = $rawText -split '(?:\r?\n){2,}'

    foreach ($block in $blocks) {
        $lines = $block.Trim() -split "`n"
        $id = ''; $desc = ''; $path = ''

        foreach ($line in $lines) {
            $line = $line.Trim()
            if ($line -match '^identifier\s+(.+)$') { $id = $Matches[1].Trim() }
            elseif ($line -match '^description\s+(.+)$') { $desc = $Matches[1].Trim() }
            elseif ($line -match '^path\s+(.+)$') { $path = $Matches[1].Trim() }
        }

        if (-not $id -or $id -eq '{fwbootmgr}' -or -not $desc) { continue }

        # Classify: UEFI vs Legacy
        $mode = 'UEFI'  # default assume UEFI
        if ($path) {
            if ($path -match '\.efi' -or $path -match 'EFI\\') { $mode = 'UEFI' }
            elseif ($path -match 'BBS\(' -or $path -match '\\bootmgr$') { $mode = 'Legacy' }
        }
        $descLower = $desc.ToLower()
        # Legacy heuristics for entries without .efi path
        if ($mode -eq 'UEFI' -and -not ($path -match '\.efi')) {
            if ($descLower -match 'legacy|bios|csm|ide|ata(?!pi)') { $mode = 'Legacy' }
        }
        # UEFI heuristics
        if ($descLower -match 'uefi:' -or $descLower -match '^uefi\s') { $mode = 'UEFI' }
        if ($descLower -match 'legacy:' -or $descLower -match '^legacy\s') { $mode = 'Legacy' }

        $entries += [PSCustomObject]@{
            GUID = $id
            Description = $desc
            Path = $path
            Mode = $mode
        }
    }
    return $entries
}

# ── Detect current boot mode ──────────────────────────────────────────
function Get-CurrentMode {
    try {
        $fw = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'PEFirmwareType' -EA SilentlyContinue).PEFirmwareType
        if ($fw -eq 2) { return 'UEFI' }
        if ($fw -eq 1) { return 'Legacy' }
    } catch {}
    return 'Unknown'
}

# ── XAML ───────────────────────────────────────────────────────────────
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Boot Switcher"
        Width="520" Height="480"
        WindowStartupLocation="CenterScreen"
        ResizeMode="NoResize"
        Background="#0f0f1a">

    <Grid Margin="30">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Title -->
        <StackPanel Grid.Row="0" Margin="0,0,0,8" HorizontalAlignment="Center">
            <TextBlock Text="⚡ BOOT SWITCHER" FontSize="28" FontWeight="Bold"
                       Foreground="#e94560" HorizontalAlignment="Center"/>
            <TextBlock x:Name="tbCurrentMode" Text="" FontSize="13"
                       Foreground="#7f8fa6" HorizontalAlignment="Center" Margin="0,4,0,0"/>
        </StackPanel>

        <!-- Current mode indicator -->
        <Border Grid.Row="1" Background="#16213e" CornerRadius="8" Padding="12,8"
                Margin="0,0,0,20" HorizontalAlignment="Center">
            <TextBlock x:Name="tbInfo" Text="Scanning..." FontSize="12" Foreground="#aab0c0"/>
        </Border>

        <!-- Two big buttons -->
        <Grid Grid.Row="2">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="20"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- UEFI Button -->
            <Button x:Name="btnUEFI" Grid.Column="0" Cursor="Hand">
                <Button.Template>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="16" Padding="20"
                                Background="#0f3460" BorderBrush="#1a5276" BorderThickness="2">
                            <Border.Effect>
                                <DropShadowEffect BlurRadius="25" ShadowDepth="3" Opacity="0.4" Color="#0f3460"/>
                            </Border.Effect>
                            <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                                <TextBlock Text="🔵" FontSize="48" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                                <TextBlock Text="BOOT UEFI" FontSize="20" FontWeight="Bold"
                                           Foreground="#64b5f6" HorizontalAlignment="Center"/>
                                <TextBlock x:Name="tbUefiDesc" Text="" FontSize="11"
                                           Foreground="#7f8fa6" HorizontalAlignment="Center"
                                           TextAlignment="Center" TextWrapping="Wrap" Margin="0,8,0,0"/>
                                <ComboBox x:Name="cbUefi" Visibility="Collapsed" Margin="0,10,0,0"
                                          MinWidth="160" FontSize="12"/>
                            </StackPanel>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#1a5276"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#3498db"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#2980b9"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bd" Property="Background" Value="#1a1a2e"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#2a2a3e"/>
                                <Setter TargetName="bd" Property="Opacity" Value="0.5"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Button.Template>
            </Button>

            <!-- Legacy Button -->
            <Button x:Name="btnLegacy" Grid.Column="2" Cursor="Hand">
                <Button.Template>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="16" Padding="20"
                                Background="#4a1942" BorderBrush="#6c2463" BorderThickness="2">
                            <Border.Effect>
                                <DropShadowEffect BlurRadius="25" ShadowDepth="3" Opacity="0.4" Color="#4a1942"/>
                            </Border.Effect>
                            <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
                                <TextBlock Text="🟠" FontSize="48" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                                <TextBlock Text="BOOT LEGACY" FontSize="20" FontWeight="Bold"
                                           Foreground="#e67e22" HorizontalAlignment="Center"/>
                                <TextBlock x:Name="tbLegacyDesc" Text="" FontSize="11"
                                           Foreground="#7f8fa6" HorizontalAlignment="Center"
                                           TextAlignment="Center" TextWrapping="Wrap" Margin="0,8,0,0"/>
                                <ComboBox x:Name="cbLegacy" Visibility="Collapsed" Margin="0,10,0,0"
                                          MinWidth="160" FontSize="12"/>
                            </StackPanel>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#6c2463"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#9b59b6"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#8e44ad"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bd" Property="Background" Value="#1a1a2e"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#2a2a3e"/>
                                <Setter TargetName="bd" Property="Opacity" Value="0.5"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Button.Template>
            </Button>
        </Grid>

        <!-- Status -->
        <Border Grid.Row="3" Background="#16213e" CornerRadius="8" Padding="12,10" Margin="0,16,0,8">
            <TextBlock x:Name="tbStatus" Text="Click a button to set next boot target and reboot."
                       FontSize="12" Foreground="#7f8fa6" TextWrapping="Wrap" TextAlignment="Center"/>
        </Border>

        <!-- Bottom options -->
        <StackPanel Grid.Row="4" Orientation="Horizontal" HorizontalAlignment="Center">
            <CheckBox x:Name="chkAutoReboot" Content="Auto-reboot after setting"
                      IsChecked="True" Foreground="#8888aa" FontSize="12"
                      VerticalContentAlignment="Center" Margin="0,0,20,0"/>
            <Button x:Name="btnRefresh" Content="🔄 Rescan" Cursor="Hand"
                    FontSize="11" Foreground="#7f8fa6" Background="Transparent"
                    BorderThickness="0" Padding="8,4"/>
        </StackPanel>
    </Grid>
</Window>
"@

# ── Build Window ───────────────────────────────────────────────────────
$reader = [System.Xml.XmlNodeReader]::new($xaml)
$window = [System.Windows.Markup.XamlReader]::Load($reader)

$btnUEFI        = $window.FindName('btnUEFI')
$btnLegacy      = $window.FindName('btnLegacy')
$tbStatus       = $window.FindName('tbStatus')
$tbCurrentMode  = $window.FindName('tbCurrentMode')
$tbInfo         = $window.FindName('tbInfo')
$chkAutoReboot  = $window.FindName('chkAutoReboot')
$btnRefresh     = $window.FindName('btnRefresh')

# Access named elements inside button templates (after render)
$window.Add_ContentRendered({
    $script:tbUefiDesc  = $btnUEFI.Template.FindName('tbUefiDesc', $btnUEFI)
    $script:tbLegacyDesc = $btnLegacy.Template.FindName('tbLegacyDesc', $btnLegacy)
    $script:cbUefi      = $btnUEFI.Template.FindName('cbUefi', $btnUEFI)
    $script:cbLegacy    = $btnLegacy.Template.FindName('cbLegacy', $btnLegacy)
    Load-Entries
})

# ── State ──────────────────────────────────────────────────────────────
$script:uefiEntries = @()
$script:legacyEntries = @()

function Load-Entries {
    $currentMode = Get-CurrentMode
    $tbCurrentMode.Text = "Currently booted: $currentMode"

    $allEntries = Scan-BootEntries
    $script:uefiEntries = @($allEntries | Where-Object { $_.Mode -eq 'UEFI' })
    $script:legacyEntries = @($allEntries | Where-Object { $_.Mode -eq 'Legacy' })

    $totalU = $script:uefiEntries.Count
    $totalL = $script:legacyEntries.Count

    # UEFI button
    if ($totalU -gt 0) {
        $btnUEFI.IsEnabled = $true
        if ($totalU -eq 1) {
            if ($script:tbUefiDesc) { $script:tbUefiDesc.Text = $script:uefiEntries[0].Description }
        } else {
            if ($script:tbUefiDesc) { $script:tbUefiDesc.Text = "$totalU entries found" }
            if ($script:cbUefi) {
                $script:cbUefi.Visibility = 'Visible'
                $script:cbUefi.ItemsSource = ($script:uefiEntries | ForEach-Object { $_.Description })
                $script:cbUefi.SelectedIndex = 0
            }
        }
    } else {
        $btnUEFI.IsEnabled = $false
        if ($script:tbUefiDesc) { $script:tbUefiDesc.Text = "No UEFI entries found" }
    }

    # Legacy button
    if ($totalL -gt 0) {
        $btnLegacy.IsEnabled = $true
        if ($totalL -eq 1) {
            if ($script:tbLegacyDesc) { $script:tbLegacyDesc.Text = $script:legacyEntries[0].Description }
        } else {
            if ($script:tbLegacyDesc) { $script:tbLegacyDesc.Text = "$totalL entries found" }
            if ($script:cbLegacy) {
                $script:cbLegacy.Visibility = 'Visible'
                $script:cbLegacy.ItemsSource = ($script:legacyEntries | ForEach-Object { $_.Description })
                $script:cbLegacy.SelectedIndex = 0
            }
        }
    } else {
        $btnLegacy.IsEnabled = $false
        if ($script:tbLegacyDesc) { $script:tbLegacyDesc.Text = "No Legacy entries`n(Enable CSM in BIOS)" }
    }

    $tbInfo.Text = "UEFI: $totalU entries | Legacy: $totalL entries | Total: $($totalU + $totalL)"
    $tbStatus.Text = "Click a button to set next boot target."
    $tbStatus.Foreground = [System.Windows.Media.Brushes]::SlateGray
}

function Do-Boot {
    param([string]$Mode)

    $entries = if ($Mode -eq 'UEFI') { $script:uefiEntries } else { $script:legacyEntries }
    $cb = if ($Mode -eq 'UEFI') { $script:cbUefi } else { $script:cbLegacy }

    if ($entries.Count -eq 0) { return }

    $idx = 0
    if ($entries.Count -gt 1 -and $cb) {
        $idx = $cb.SelectedIndex
        if ($idx -lt 0) { $idx = 0 }
    }

    $target = $entries[$idx]
    $guid = $target.GUID
    $desc = $target.Description

    $tbStatus.Text = "⏳ Setting BootNext → $desc ..."
    $tbStatus.Foreground = [System.Windows.Media.Brushes]::Gold
    [System.Windows.Forms.Application]::DoEvents() 2>$null

    try {
        $result = & bcdedit /set '{fwbootmgr}' bootsequence $guid 2>&1
        if ($LASTEXITCODE -ne 0) { throw "$result" }

        $tbStatus.Text = "✅ Next boot → $desc [$Mode]"
        $tbStatus.Foreground = [System.Windows.Media.Brushes]::LightGreen

        if ($chkAutoReboot.IsChecked) {
            $confirm = [System.Windows.MessageBox]::Show(
                "Next boot: $desc ($Mode)`n`nReboot now?",
                "Confirm Reboot",
                [System.Windows.MessageBoxButton]::YesNo,
                [System.Windows.MessageBoxImage]::Question
            )
            if ($confirm -eq 'Yes') {
                & shutdown /r /t 2 /f
                $tbStatus.Text = "🔄 Rebooting → $desc ..."
                $tbStatus.Foreground = [System.Windows.Media.Brushes]::OrangeRed
            }
        } else {
            [System.Windows.MessageBox]::Show(
                "✅ BootNext set to: $desc ($Mode)`n`nWill boot into this target on next restart (one-time only).",
                "Success", "OK", "Information"
            )
        }
    } catch {
        $tbStatus.Text = "❌ $($_.Exception.Message)"
        $tbStatus.Foreground = [System.Windows.Media.Brushes]::Red
        [System.Windows.MessageBox]::Show("Failed to set BootNext:`n$($_.Exception.Message)", "Error", "OK", "Error")
    }
}

# ── Events ─────────────────────────────────────────────────────────────
$btnUEFI.Add_Click({ Do-Boot -Mode 'UEFI' })
$btnLegacy.Add_Click({ Do-Boot -Mode 'Legacy' })
$btnRefresh.Add_Click({ Load-Entries })

# Prevent ComboBox clicks from triggering parent button
$window.Add_ContentRendered({
    if ($script:cbUefi) {
        $script:cbUefi.Add_PreviewMouseDown({ param($s,$e) $e.Handled = $false })
        $script:cbUefi.Add_DropDownOpened({ param($s,$e)  })
    }
    if ($script:cbLegacy) {
        $script:cbLegacy.Add_PreviewMouseDown({ param($s,$e) $e.Handled = $false })
    }
})

# ── Launch ─────────────────────────────────────────────────────────────
$window.ShowDialog() | Out-Null
