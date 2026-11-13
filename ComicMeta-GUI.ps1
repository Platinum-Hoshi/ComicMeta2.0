Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic

# --- Einstellungen ---
$SevenZip = "C:\Program Files\7-Zip\7z.exe"

# --- Vorlage für einen Eintrag in der Liste ---
if (-not ('ComicMeta.ComicEntry' -as [type])) {
    Add-Type -TypeDefinition @"
using System.ComponentModel;

namespace ComicMeta
{
    public class ComicEntry : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler PropertyChanged;
        private void Changed(string name)
        {
            if (PropertyChanged != null) PropertyChanged(this, new PropertyChangedEventArgs(name));
        }

        private int _number;
        public int Number { get { return _number; } set { _number = value; Changed("Number"); } }

        private string _arcNumber;
        public string ArcNumber { get { return _arcNumber; } set { _arcNumber = value; Changed("ArcNumber"); } }

        private string _filePath;
        public string FilePath
        {
            get { return _filePath; }
            set { _filePath = value; Changed("FilePath"); Changed("FileName"); }
        }
        public string FileName { get { return System.IO.Path.GetFileName(_filePath ?? ""); } }

        private string _date;
        public string Date { get { return _date; } set { _date = value; Changed("Date"); } }

        private string _newName;
        public string NewName { get { return _newName; } set { _newName = value; Changed("NewName"); } }
    }
}
"@
}

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ComicMeta" Width="1100" Height="760"
        WindowStartupLocation="CenterScreen">
        <Window.Resources>
            <Style TargetType="TextBlock">
                <Setter Property="VerticalAlignment" Value="Center"/>
                <Setter Property="Margin" Value="0,0,8,0"/>
            </Style>
            <Style TargetType="TextBox">
                <Setter Property="Margin" Value="0,4,16,4"/>
                <Setter Property="Padding" Value="4,3"/>
            </Style>
            <Style TargetType="Button">
                <Setter Property="Margin" Value="0,0,6,0"/>
                <Setter Property="Padding" Value="10,4"/>
                <Setter Property="MinWidth" Value="34"/>
            </Style>
        </Window.Resources>

        <Grid Margin="12">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>  <!-- 0: Allgemein -->
                <RowDefinition Height="*"/>     <!-- 1: Dateiliste -->
                <RowDefinition Height="140"/>   <!-- 2: Log + Ausführen -->
            </Grid.RowDefinitions>

            <GroupBox Grid.Row="0" Header="Allgemein (gilt für alle Comics)" Padding="8">
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="Auto"/> <!-- Beschriftung links -->
                        <ColumnDefinition Width="*"/>    <!-- Feld links -->
                        <ColumnDefinition Width="Auto"/> <!-- Beschriftung rechts -->
                        <ColumnDefinition Width="*"/>    <!-- Feld rechts -->
                    </Grid.ColumnDefinitions>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>

                    <TextBlock Grid.Row="0" Grid.Column="0" Text="Universum *"/>
                    <TextBox   Grid.Row="0" Grid.Column="1" x:Name="TxtUniverse"/>
                    <TextBlock Grid.Row="0" Grid.Column="2" Text="Serie *"/>
                    <TextBox   Grid.Row="0" Grid.Column="3" x:Name="TxtSerie"/>

                    <TextBlock Grid.Row="1" Grid.Column="0" Text="Arc (optional)"/>
                    <TextBox   Grid.Row="1" Grid.Column="1" x:Name="TxtArc"/>
                    <TextBlock Grid.Row="1" Grid.Column="2" Text="Publisher *"/>
                    <TextBox   Grid.Row="1" Grid.Column="3" x:Name="TxtPublisher"/>

                    <TextBlock Grid.Row="2" Grid.Column="0" Text="Genre *"/>
                    <TextBox   Grid.Row="2" Grid.Column="1" x:Name="TxtGenre"/>
                    <TextBlock Grid.Row="2" Grid.Column="2" Text="Sprache (ISO)"/>
                    <TextBox   Grid.Row="2" Grid.Column="3" x:Name="TxtLanguage" Text="en"/>

                    <TextBlock Grid.Row="3" Grid.Column="0" Text="Start-Nr. Serie"/>
                    <TextBox   Grid.Row="3" Grid.Column="1" x:Name="TxtStartNumber" Text="1"
                               Width="80" HorizontalAlignment="Left"/>
                    <TextBlock Grid.Row="3" Grid.Column="2" Text="Start-Nr. Arc"/>
                    <TextBox   Grid.Row="3" Grid.Column="3" x:Name="TxtStartArcNumber" Text="1"
                               Width="80" HorizontalAlignment="Left"/>
                    <TextBlock Grid.Row="4" Grid.Column="0" Text="Zielordner (optional)"/>
                    <DockPanel Grid.Row="4" Grid.Column="1" Grid.ColumnSpan="3">
                        <Button DockPanel.Dock="Right" x:Name="BtnBrowseTarget" Content="..."
                                Margin="0,4,16,4" ToolTip="Zielordner wählen"/>
                        <TextBox x:Name="TxtTarget" Margin="0,4,6,4"
                                ToolTip="Leer = Dateien werden im selben Ordner umbenannt"/>
                    </DockPanel>
                </Grid>
            </GroupBox>
            <GroupBox Grid.Row="1" Header="Dateien" Padding="8" Margin="0,10,0,10">
                <DockPanel>
                    <!-- Knöpfe unter der Liste -->
                    <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" Margin="0,8,0,0">
                        <Button x:Name="BtnAdd"     Content="+" FontWeight="Bold" ToolTip="Datei hinzufügen"/>
                        <Button x:Name="BtnAddMany" Content="Mehrere hinzufügen..."/>
                        <Button x:Name="BtnUp"      Content="&#x2191;" ToolTip="Nach oben"/>
                        <Button x:Name="BtnDown"    Content="&#x2193;" ToolTip="Nach unten"/>
                        <Button x:Name="BtnRemove"  Content="Entfernen"/>
                    </StackPanel>

                    <!-- Die Liste selbst -->
                    <DataGrid x:Name="FileGrid" AutoGenerateColumns="False" CanUserAddRows="False"
                              CanUserSortColumns="False" CanUserDeleteRows="False" SelectionMode="Single"
                              HeadersVisibility="Column" GridLinesVisibility="Horizontal" RowHeight="26">
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Nr."     Binding="{Binding Number}"    IsReadOnly="True" Width="50"/>
                            <DataGridTextColumn Header="Arc-Nr." Binding="{Binding ArcNumber}" IsReadOnly="True" Width="60"/>
                            <DataGridTextColumn Header="Datei"   Binding="{Binding FileName}"  IsReadOnly="True" Width="2*"/>
                            <DataGridTextColumn Header="Datum (dd.MM.yyyy)" Binding="{Binding Date, UpdateSourceTrigger=PropertyChanged}" Width="140"/>
                            <DataGridTextColumn Header="Neuer Name" Binding="{Binding NewName}" IsReadOnly="True" Width="3*"/>
                        </DataGrid.Columns>
                    </DataGrid>
                </DockPanel>
            </GroupBox>
            <Grid Grid.Row="2">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <TextBox Grid.Column="0" x:Name="TxtLog" IsReadOnly="True" TextWrapping="Wrap"
                         VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12"
                         Margin="0,0,10,0"/>
                <DockPanel Grid.Column="1" Width="280">
                    <Button DockPanel.Dock="Bottom" x:Name="BtnRun" Content="Ausführen" IsEnabled="False"
                            Padding="20,8" FontWeight="Bold" Margin="0"/>
                    <ScrollViewer VerticalScrollBarVisibility="Auto" Margin="0,0,0,8">
                        <TextBlock x:Name="TxtStatus" TextWrapping="Wrap" VerticalAlignment="Top"/>
                    </ScrollViewer>
                </DockPanel>
            </Grid>
        </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [System.Windows.Markup.XamlReader]::Load($reader)

# --- Alle Controls mit x:Name einsammeln ---
$ui = @{}
$xaml.SelectNodes("//*[@*[local-name()='Name']]") | ForEach-Object {
    $name = $_.GetAttribute("Name", "http://schemas.microsoft.com/winfx/2006/xaml")
    $ui[$name] = $window.FindName($name)
}

# --- Hilfsfunktion: Meldung ins Log schreiben ---
function Write-Log([string]$msg) {
    $line = "[{0:HH:mm:ss}] {1}" -f (Get-Date), $msg
    $ui.TxtLog.AppendText($line + "`r`n")
    $ui.TxtLog.ScrollToEnd()
    # Fenster kurz neu zeichnen lassen (sonst erscheint das Log erst am Ende)
    $window.Dispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
}

# --- Die Liste mit allen Einträgen ---
$entries = New-Object 'System.Collections.ObjectModel.ObservableCollection[ComicMeta.ComicEntry]'
$ui.FileGrid.ItemsSource = $entries

# --- Titel berechnen (gleiche Regel wie im alten Skript) ---
function Get-ComicTitle($entry) {
    $serie = $ui.TxtSerie.Text.Trim()
    $arc   = $ui.TxtArc.Text.Trim()

    if ($arc) {
        return "{0} - {1} - {2}" -f $serie, $arc, $entry.ArcNumber
    } else {
        return "{0} - {1:D2}" -f $serie, $entry.Number
    }
}

# --- Jahr aus dem Datum lesen. Gibt $null zurück, wenn das Datum ungültig ist ---
function Get-Year([string]$dateText) {
    $date = [datetime]::MinValue
    if ([datetime]::TryParseExact($dateText, 'dd.MM.yyyy', $null, 'None', [ref]$date)) {
        return $date.Year
    }
    return $null
}

# --- Alle Eingaben prüfen. Gibt eine Liste mit Problemen zurück (leer = alles ok) ---
function Get-Problems {
    $problems = @()
    $invalidChars = '[\\/:*?"<>|]'

    # Pflichtfelder
    if ([string]::IsNullOrWhiteSpace($ui.TxtUniverse.Text))  { $problems += "Universum fehlt" }
    if ([string]::IsNullOrWhiteSpace($ui.TxtSerie.Text))     { $problems += "Serie fehlt" }
    if ([string]::IsNullOrWhiteSpace($ui.TxtPublisher.Text)) { $problems += "Publisher fehlt" }
    if ([string]::IsNullOrWhiteSpace($ui.TxtGenre.Text))     { $problems += "Genre fehlt" }

    # Ungültige Zeichen (nur Serie und Arc landen im Dateinamen)
    if ($ui.TxtSerie.Text -match $invalidChars) { $problems += 'Serie enthält ungültige Zeichen: \ / : * ? " < > |' }
    if ($ui.TxtArc.Text   -match $invalidChars) { $problems += 'Arc enthält ungültige Zeichen: \ / : * ? " < > |' }

    # Startnummern
    $n = 0
    if (-not [int]::TryParse($ui.TxtStartNumber.Text, [ref]$n) -or $n -lt 0) {
        $problems += "Start-Nr. Serie muss eine Zahl >= 0 sein"
    }
    if (-not [string]::IsNullOrWhiteSpace($ui.TxtArc.Text)) {
        if (-not [int]::TryParse($ui.TxtStartArcNumber.Text, [ref]$n) -or $n -lt 0) {
            $problems += "Start-Nr. Arc muss eine Zahl >= 0 sein"
        }
    }

    # Zielordner (nur wenn angegeben)
    $target = $ui.TxtTarget.Text.Trim()
    if ($target -and -not (Test-Path -LiteralPath $target -PathType Container)) {
        $problems += "Zielordner existiert nicht"
    }

    # Dateiliste
    if ($entries.Count -eq 0) {
        $problems += "Keine Dateien in der Liste"
    } else {
        $badDates = @($entries | Where-Object { $null -eq (Get-Year $_.Date) } | ForEach-Object { $_.Number })
        if ($badDates.Count -gt 0) {
            $problems += "Datum fehlt/ungültig bei Nr. " + ($badDates -join ", ")
        }
    }

    return $problems
}

# --- Statusanzeige und "Ausführen"-Knopf aktualisieren ---
function Update-State {
    $problems = @(Get-Problems)

    if ($problems.Count -eq 0) {
        $ui.TxtStatus.Text       = "Alles bereit."
        $ui.TxtStatus.Foreground = [System.Windows.Media.Brushes]::ForestGreen
        $ui.BtnRun.IsEnabled     = $true
    } else {
        $ui.TxtStatus.Text       = ($problems | ForEach-Object { "- $_" }) -join "`n"
        $ui.TxtStatus.Foreground = [System.Windows.Media.Brushes]::Firebrick
        $ui.BtnRun.IsEnabled     = $false
    }
}

# --- Neuen Dateinamen für alle Einträge berechnen ---
function Update-Names {
    foreach ($entry in $entries) {
        $title = Get-ComicTitle $entry
        $year  = Get-Year $entry.Date
        if ($null -eq $year) { $year = "????" }

        $entry.NewName = "{0}. {1} ({2}).cbz" -f $entry.Number, $title, $year
    }
    Update-State
}

# --- Nummern neu berechnen ---
function Update-Numbers {
    $start = 0
    [void][int]::TryParse($ui.TxtStartNumber.Text, [ref]$start)
    $arcStart = 0
    [void][int]::TryParse($ui.TxtStartArcNumber.Text, [ref]$arcStart)
    $hasArc = -not [string]::IsNullOrWhiteSpace($ui.TxtArc.Text)

    for ($i = 0; $i -lt $entries.Count; $i++) {
        $entries[$i].Number = $start + $i
        if ($hasArc) {
            $entries[$i].ArcNumber = "{0:D2}" -f ($arcStart + $i)
        } else {
            $entries[$i].ArcNumber = ""
        }
    }

    Update-Names
}

# Nummern auch neu berechnen, wenn Startnummern oder Arc geändert werden
$ui.TxtStartNumber.Add_TextChanged({ Update-Numbers })
$ui.TxtStartArcNumber.Add_TextChanged({ Update-Numbers })
$ui.TxtArc.Add_TextChanged({ Update-Numbers })
$ui.TxtSerie.Add_TextChanged({ Update-Names })
$ui.TxtUniverse.Add_TextChanged({ Update-State })
$ui.TxtPublisher.Add_TextChanged({ Update-State })
$ui.TxtGenre.Add_TextChanged({ Update-State })
$ui.TxtTarget.Add_TextChanged({ Update-State })

# --- Eine Datei als Eintrag hinzufügen (benutzt von "+" und "Mehrere") ---
# $position = -1 heisst: ans Ende anhängen
function Add-ComicFile([string]$path, [int]$position) {
    if ($entries | Where-Object { $_.FilePath -eq $path }) {
        Write-Log "Schon in der Liste: $([System.IO.Path]::GetFileName($path))"
        return $null
    }

    $entry = New-Object ComicMeta.ComicEntry
    $entry.FilePath = $path

    # Wenn das Datum dieses Eintrags geändert wird, Namen neu berechnen
    $entry.Add_PropertyChanged({
        param($s, $ev)
        if ($ev.PropertyName -eq 'Date') { Update-Names }
    })

    if ($position -ge 0 -and $position -le $entries.Count) {
        $entries.Insert($position, $entry)
    } else {
        $entries.Add($entry)
    }

    Write-Log "Hinzugefügt: $($entry.FileName)"
    return $entry
}

# =====================================================================
#  Verarbeitung (Logik aus dem alten Skript)
# =====================================================================

# --- Hilfsfunktionen ---
function Get-Median([int[]]$values) {
    $sorted = $values | Sort-Object
    $n = $sorted.Count
    if ($n -eq 0) { return 0 }
    if ($n % 2 -eq 1) { return $sorted[[int][Math]::Floor($n / 2)] }
    return [int](($sorted[$n / 2 - 1] + $sorted[$n / 2]) / 2)
}

function Escape-Xml([string]$s) {
    if ($null -eq $s) { return "" }
    return [System.Security.SecurityElement]::Escape($s)
}

# --- 1) Seiten aus der CBZ lesen (Breite, Höhe, Grösse) ---
function Get-ComicPages([string]$cbzPath) {
    $zip = [System.IO.Compression.ZipFile]::OpenRead($cbzPath)
    try {
        $imageEntries = @($zip.Entries |
            Where-Object { $_.FullName -match '\.(jpe?g|png|webp|gif|bmp)$' } |
            Sort-Object FullName)

        if ($imageEntries.Count -eq 0) { throw "Keine Bilddateien im CBZ gefunden." }

        $pages = @()
        for ($i = 0; $i -lt $imageEntries.Count; $i++) {
            $e = $imageEntries[$i]
            $stream = $e.Open()
            try {
                $img = [System.Drawing.Image]::FromStream($stream, $true, $true)
                try {
                    $pages += [PSCustomObject]@{
                        Index     = $i
                        Width     = [int]$img.Width
                        Height    = [int]$img.Height
                        SizeBytes = [long]$e.CompressedLength
                    }
                } finally { $img.Dispose() }
            } finally { $stream.Dispose() }
        }
        return $pages
    }
    finally {
        $zip.Dispose()
    }
}

# --- 2) ComicInfo.xml als Text zusammenbauen ---
function New-ComicInfoXml {
    param(
        [string]$Series,
        [int]$Number,
        [string]$Title,
        [string]$Genre,
        [string]$Publisher,
        [datetime]$Date,
        [string]$LanguageIso,
        $Pages
    )

    $medianWidth = Get-Median ($Pages | ForEach-Object { $_.Width })
    $doublePageThreshold = 1.25

    $xml  = "<?xml version='1.0' encoding='utf-8'?>`n"
    $xml += "<ComicInfo xmlns:xsi=""http://www.w3.org/2001/XMLSchema-instance"" xmlns:xsd=""http://www.w3.org/2001/XMLSchema"">`n"
    $xml += "  <Series>$(Escape-Xml $Series)</Series>`n"
    $xml += "  <Number>$Number</Number>`n"
    $xml += "  <Title>$(Escape-Xml $Title)</Title>`n"
    $xml += "  <Genre>$(Escape-Xml $Genre)</Genre>`n"
    $xml += "  <Publisher>$(Escape-Xml $Publisher)</Publisher>`n"
    $xml += "  <Day>$($Date.Day)</Day>`n"
    $xml += "  <Month>$($Date.Month)</Month>`n"
    $xml += "  <Year>$($Date.Year)</Year>`n"
    $xml += "  <LanguageISO>$(Escape-Xml $LanguageIso)</LanguageISO>`n"
    $xml += "  <PageCount>$($Pages.Count)</PageCount>`n"
    $xml += "  <Pages>`n"

    foreach ($p in $Pages) {
        $isDouble = ($medianWidth -gt 0 -and $p.Width -gt [int]($medianWidth * $doublePageThreshold))
        $doubleText = if ($isDouble) { "True" } else { "False" }
        $typeAttr   = if ($p.Index -eq 0) { ' Type="FrontCover"' } else { '' }

        $xml += "    <Page DoublePage=""$doubleText"" Image=""$($p.Index)"" ImageHeight=""$($p.Height)"" ImageSize=""$($p.SizeBytes)"" ImageWidth=""$($p.Width)""$typeAttr />`n"
    }

    $xml += "  </Pages>`n"
    $xml += "</ComicInfo>`n"
    return $xml
}

# --- 3) ComicInfo.xml in die CBZ schreiben (alte ersetzen) ---
function Write-ComicInfo([string]$cbzPath, [string]$xml) {
    $zip = [System.IO.Compression.ZipFile]::Open($cbzPath, [System.IO.Compression.ZipArchiveMode]::Update)
    try {
        $existing = $zip.GetEntry("ComicInfo.xml")
        if ($existing) { $existing.Delete() }

        $entry  = $zip.CreateEntry("ComicInfo.xml")
        $writer = New-Object System.IO.StreamWriter($entry.Open(), [System.Text.Encoding]::UTF8)
        try { $writer.Write($xml) } finally { $writer.Dispose() }
    }
    finally {
        $zip.Dispose()
    }

    # Prüfen, ob es wirklich drin ist
    $check = [System.IO.Compression.ZipFile]::OpenRead($cbzPath)
    try {
        if ($null -eq $check.GetEntry("ComicInfo.xml")) {
            throw "ComicInfo.xml wurde nicht ins CBZ geschrieben."
        }
    }
    finally {
        $check.Dispose()
    }
}

# --- Erkennen, was die Datei wirklich ist (anhand der ersten Bytes) ---
function Get-ArchiveType([string]$path) {
    $buf = New-Object byte[] 4
    $fs = [System.IO.File]::OpenRead($path)
    try { $n = $fs.Read($buf, 0, 4) } finally { $fs.Dispose() }

    if ($n -ge 2 -and $buf[0] -eq 0x50 -and $buf[1] -eq 0x4B) { return 'zip' }   # "PK"
    if ($n -ge 4 -and $buf[0] -eq 0x52 -and $buf[1] -eq 0x61 -and
                      $buf[2] -eq 0x72 -and $buf[3] -eq 0x21) { return 'rar' }    # "Rar!"
    return 'unknown'
}

# --- RAR entpacken und als CBZ (ZIP) neu packen ---
function Convert-RarToCbz([string]$rarPath, [string]$cbzPath) {
    if (-not (Test-Path -LiteralPath $SevenZip)) {
        throw "7-Zip nicht gefunden: $SevenZip"
    }

    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("ComicMeta_" + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        & $SevenZip x $rarPath "-o$tmp" -y | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "7-Zip konnte die Datei nicht entpacken (Code $LASTEXITCODE)." }

        [System.IO.Compression.ZipFile]::CreateFromDirectory($tmp, $cbzPath)
    }
    finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# --- Knopf "+" : eine Datei hinzufügen ---
$ui.BtnAdd.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title  = "Comic hinzufügen"
    $dlg.Filter = "Comics (*.cbz;*.cbr)|*.cbz;*.cbr"

    if ($dlg.ShowDialog() -eq $true) {
        # Ist eine Zeile markiert, kommt der neue Eintrag direkt darunter
        $pos = -1
        if ($ui.FileGrid.SelectedIndex -ge 0) { $pos = $ui.FileGrid.SelectedIndex + 1 }

        $entry = Add-ComicFile $dlg.FileName $pos
        if ($entry) {
            Update-Numbers
            $ui.FileGrid.SelectedItem = $entry
        }
    }
})

# --- Knopf "Mehrere hinzufügen..." ---
$ui.BtnAddMany.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title       = "Mehrere Comics hinzufügen"
    $dlg.Filter      = "Comics (*.cbz;*.cbr)|*.cbz;*.cbr"
    $dlg.Multiselect = $true

    if ($dlg.ShowDialog() -eq $true) {
        # "Natürlich" sortieren: 2 vor 10 (nicht 10 vor 2)
        $sorted = $dlg.FileNames | Sort-Object {
            $name = [System.IO.Path]::GetFileName($_)
            [regex]::Replace($name, '\d+', { $args[0].Value.PadLeft(10, '0') })
        }

        $pos = -1
        if ($ui.FileGrid.SelectedIndex -ge 0) { $pos = $ui.FileGrid.SelectedIndex + 1 }

        $count = 0
        $last  = $null
        foreach ($file in $sorted) {
            $entry = Add-ComicFile $file $pos
            if ($entry) {
                $count++
                $last = $entry
                if ($pos -ge 0) { $pos++ }   # nächste Datei eine Position weiter unten
            }
        }

        Update-Numbers
        if ($last) { $ui.FileGrid.SelectedItem = $last }
        Write-Log "$count Datei(en) hinzugefügt."
    }
})

# --- Knopf "↑" : markierten Eintrag nach oben ---
$ui.BtnUp.Add_Click({
    [void]$ui.FileGrid.CommitEdit('Row', $true)
    $idx = $ui.FileGrid.SelectedIndex
    if ($idx -le 0) { return }          # nichts markiert oder schon ganz oben

    $entries.Move($idx, $idx - 1)
    Update-Numbers
    $ui.FileGrid.SelectedIndex = $idx - 1
})

# --- Knopf "↓" : markierten Eintrag nach unten ---
$ui.BtnDown.Add_Click({
    [void]$ui.FileGrid.CommitEdit('Row', $true)
    $idx = $ui.FileGrid.SelectedIndex
    if ($idx -lt 0 -or $idx -ge $entries.Count - 1) { return }   # nichts markiert oder schon ganz unten

    $entries.Move($idx, $idx + 1)
    Update-Numbers
    $ui.FileGrid.SelectedIndex = $idx + 1
})

# --- Knopf "Entfernen" : markierten Eintrag aus der Liste nehmen ---
$ui.BtnRemove.Add_Click({
    [void]$ui.FileGrid.CommitEdit('Row', $true)
    $idx = $ui.FileGrid.SelectedIndex
    if ($idx -lt 0) { return }

    $name = $entries[$idx].FileName
    $entries.RemoveAt($idx)
    Update-Numbers
    Write-Log "Entfernt: $name"

    # Die nächste Zeile markieren, damit man mehrmals hintereinander entfernen kann
    if ($entries.Count -gt 0) {
        $ui.FileGrid.SelectedIndex = [Math]::Min($idx, $entries.Count - 1)
    }
})

# --- Knopf "Ausführen" : alle Einträge verarbeiten ---
$ui.BtnRun.Add_Click({
    [void]$ui.FileGrid.CommitEdit('Row', $true)
    if (@(Get-Problems).Count -gt 0) { Update-State; return }

    # Sicherheitsabfrage
    $target = $ui.TxtTarget.Text.Trim()
    if ($target) { $mode = "nach`n$target`nkopiert (Originale bleiben)" }
    else         { $mode = "im selben Ordner umbenannt" }

    $answer = [System.Windows.MessageBox]::Show(
        "$($entries.Count) Comic(s) werden $mode.`n`nFortfahren?",
        "ComicMeta", 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return }

    # Werte, die für alle Comics gleich sind, einmal auslesen
    $series    = "{0}: {1}" -f $ui.TxtUniverse.Text.Trim(), $ui.TxtSerie.Text.Trim()
    $genre     = $ui.TxtGenre.Text.Trim()
    $publisher = $ui.TxtPublisher.Text.Trim()
    $lang      = $ui.TxtLanguage.Text.Trim()
    if (-not $lang) { $lang = "en" }

    $ok = 0
    $failed = 0
    $window.IsEnabled = $false      # Fenster sperren, solange es läuft

    try {
        for ($i = 0; $i -lt $entries.Count; $i++) {
            $entry = $entries[$i]
            Write-Log ("[{0}/{1}] {2}" -f ($i + 1), $entries.Count, $entry.FileName)

            try {
                $src = $entry.FilePath
                if ($target) { $dir = $target } else { $dir = Split-Path -Parent $src }
                $dest = Join-Path $dir $entry.NewName

                # --- 1) Kopieren / Umbenennen / Umwandeln ---
                $recycle = $null
                $type = Get-ArchiveType $src

                if ($type -eq 'rar') {
                    if (Test-Path -LiteralPath $dest) { throw "Zieldatei existiert bereits: $($entry.NewName)" }
                    Convert-RarToCbz $src $dest
                    Write-Log "    RAR in CBZ umgewandelt"
                    if (-not $target) { $recycle = $src }   # Original später in den Papierkorb
                }
                elseif ($type -eq 'zip') {
                    if ($dest -ieq $src) {
                        if ($dest -cne $src) {
                            Move-Item -LiteralPath $src -Destination "$dest.tmp" -ErrorAction Stop
                            Move-Item -LiteralPath "$dest.tmp" -Destination $dest -ErrorAction Stop
                        }
                    }
                    elseif (Test-Path -LiteralPath $dest) {
                        throw "Zieldatei existiert bereits: $($entry.NewName)"
                    }
                    elseif ($target) {
                        Copy-Item -LiteralPath $src -Destination $dest -ErrorAction Stop
                    }
                    else {
                        Move-Item -LiteralPath $src -Destination $dest -ErrorAction Stop
                    }
                }
                else {
                    throw "Unbekanntes Dateiformat (weder ZIP noch RAR)."
                }
                $entry.FilePath = $dest

                # --- 2) Seiten lesen + XML bauen ---
                $pages = @(Get-ComicPages $dest)
                $xml = New-ComicInfoXml `
                    -Series      $series `
                    -Number      $entry.Number `
                    -Title       (Get-ComicTitle $entry) `
                    -Genre       $genre `
                    -Publisher   $publisher `
                    -Date        ([datetime]::ParseExact($entry.Date, 'dd.MM.yyyy', $null)) `
                    -LanguageIso $lang `
                    -Pages       $pages

                # --- 3) XML in die CBZ schreiben ---
                Write-ComicInfo $dest $xml

                # Original-CBR erst in den Papierkorb, wenn alles geklappt hat
                if ($recycle) {
                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($recycle, 'OnlyErrorDialogs', 'SendToRecycleBin')
                    Write-Log "    Original-CBR in den Papierkorb verschoben"
                }

                Write-Log "    OK: $($pages.Count) Seiten -> $($entry.NewName)"
                $ok++
            }
            catch {
                Write-Log "    FEHLER: $($_.Exception.Message)"
                $failed++
            }
        }
    }
    finally {
        $window.IsEnabled = $true
    }

    Write-Log "Fertig: $ok OK, $failed Fehler."
    Update-Names
})

# --- Knopf "..." : Zielordner wählen ---
$ui.BtnBrowseTarget.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Zielordner wählen"

    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $ui.TxtTarget.Text = $dlg.SelectedPath
        Write-Log "Zielordner: $($dlg.SelectedPath)"
    }
})

Update-State

Write-Log "ComicMeta bereit."

$null = $window.ShowDialog()
